--!strict
-- Ilhas e ninhos. Dono: gameplay. Escreve em `island.nests` e no vinculo `dino.nestId` (par de via dupla,
-- mantido junto aqui). Contrato: docs/ARCHITECTURE.md secoes 6 e 7 (Etapa 3).
--   * Um slot por jogador, reservado na carga e liberado na saida. Nunca e salvo.
--   * Cada ilha e gerada por codigo em Workspace.Islands.Island_<slot> (World/IslandBuilder).
--   * Todas as acoes validam contra os dados de quem enviou: nenhum id alcanca a ilha de outro.
--   * Nenhum handler cede entre validar e alterar.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local IslandBuilder = require(script.Parent.Parent.World.IslandBuilder)
local NestView = require(script.Parent.Parent.World.NestView)
local DataService = require(script.Parent.DataService)
local Remotes = require(script.Parent.Parent.Net.Remotes)
local EconomyService = require(script.Parent.EconomyService)
local ProductionService = require(script.Parent.ProductionService)

type Entry = {
	slot: number,
	built: IslandBuilder.Built,
	connection: RBXScriptConnection?,
}

local IslandService = {}
IslandService.Name = "IslandService"

local entries: { [Player]: Entry } = {}
local slots: { [number]: Player } = {}
local islandsFolder: Instance? = nil
local modelBuilder: NestView.ModelBuilder? = nil
local nestTexts: NestView.Options? = nil
local remotes: { [string]: RemoteEvent } = {}
local waitingQueue: { Player } = {}
local WAIT_RETRY_INTERVAL = 5 -- seconds between retries for queued players
local MAX_WAIT_RETRIES = 12 -- give up after ~60s
local waitTimers: { [Player]: thread } = {}

-- Mundo -------------------------------------------------------------------------------------------------

local function getFolder(): Instance
	if islandsFolder == nil then
		local found = workspace:FindFirstChild("Islands")
		if found == nil then
			local created = Instance.new("Folder")
			created.Name = "Islands"
			created.Parent = workspace
			found = created
		end
		islandsFolder = found
	end
	return islandsFolder :: Instance
end

-- Troca a funcao que monta o modelo do dinossauro (so para teste; o padrao e DinoModelFactory.build).
function IslandService.SetModelBuilder(builder: NestView.ModelBuilder?)
	modelBuilder = builder
end

-- Textos do prompt dos ninhos (de Config/Strings), aplicados as ilhas criadas depois.
function IslandService.SetNestTexts(options: NestView.Options?)
	nestTexts = options
end

local function buildDino(speciesId: string): Model
	if modelBuilder == nil then
		modelBuilder = (require :: any)(ReplicatedStorage.Shared.Visual.DinoModelFactory).build
	end
	return (modelBuilder :: NestView.ModelBuilder)(speciesId)
end

local function refreshNest(player: Player, nestId: string)
	local entry = entries[player]
	local data = DataService.Get(player)
	if entry == nil or data == nil then
		return
	end
	local view: Model? = entry.built.nests[nestId]
	local nest: Types.NestRecord? = data.island.nests[nestId]
	if view == nil or nest == nil then
		return
	end
	NestView.setUnlocked(view, nest.unlocked)
	local dino = if nest.dinoId ~= nil then data.dinos[nest.dinoId] else nil
	NestView.setDino(view, if dino ~= nil then dino.speciesId else nil, buildDino)
end

local function placeCharacter(entry: Entry, character: Model)
	-- O personagem pode ainda estar sendo montado; espera a raiz para nao ser deixado para tras.
	local root = character:FindFirstChild("HumanoidRootPart") or character:WaitForChild("HumanoidRootPart", 5)
	if root == nil then
		return
	end
	character:PivotTo(entry.built.anchor)
end

-- Slots -------------------------------------------------------------------------------------------------

local function reserveSlot(player: Player): number?
	for slot = 1, Island.MaxIslands do
		local occupant: Player? = slots[slot]
		if occupant == nil then
			slots[slot] = player
			return slot
		end
	end
	return nil
end

function IslandService.GetSlot(player: Player): number?
	local entry = entries[player]
	return if entry then entry.slot else nil
end

function IslandService.GetIsland(player: Player): Model?
	local entry = entries[player]
	return if entry then entry.built.model else nil
end

-- Onde o personagem do jogador nasce na propria ilha.
function IslandService.GetAnchor(player: Player): CFrame?
	local entry = entries[player]
	return if entry then entry.built.anchor else nil
end

local function release(player: Player)
	local entry = entries[player]
	if entry == nil then
		return
	end
	entries[player] = nil
	slots[entry.slot] = nil
	if entry.connection then
		entry.connection:Disconnect()
	end
	entry.built.model:Destroy()
	-- Cancel any pending island-assignment timer.
	local timer = waitTimers[player]
	if timer ~= nil then
		task.cancel(timer)
		waitTimers[player] = nil
	end
end

-- Avisa so o dono para abrir o painel do ninho.
local function sendOpenNest(player: Player, nestId: string)
	local remote = remotes[RemoteNames.GameEvent]
	if remote then
		remote:FireClient(player, { kind = "openNest", payload = { nestId = nestId } })
	end
end

-- Carregamento da ilha --------------------------------------------------------------------------------

local function finishLoad(player: Player, data: Types.PlayerData, slot: number)
	local unlocked: { [string]: boolean } = {}
	for nestId, nest in data.island.nests do
		unlocked[nestId] = nest.unlocked
	end
	local options: NestView.Options = {
		actionText = if nestTexts then nestTexts.actionText else nil,
		objectText = if nestTexts then nestTexts.objectText else nil,
		onOpen = sendOpenNest,
	}
	local built = IslandBuilder.build(slot, player.UserId, unlocked, options)
	built.model.Parent = getFolder()

	local entry: Entry = { slot = slot, built = built, connection = nil }
	entries[player] = entry
	for nestId in built.nests do
		refreshNest(player, nestId)
	end

	-- Respawn e personagem que ainda nao existia nascem na ilha; o que ja existe e levado para la.
	player.RespawnLocation = built.spawn
	entry.connection = player.CharacterAdded:Connect(function(character: Model)
		placeCharacter(entry, character)
	end)
	if player.Character ~= nil then
		placeCharacter(entry, player.Character)
	end
end

local function onLoaded(player: Player, data: Types.PlayerData)
	if entries[player] ~= nil then
		return
	end
	local slot = reserveSlot(player)
	if slot == nil then
		-- No free slot: queue the player and retry periodically.
		local retries = 0
		waitTimers[player] = task.delay(WAIT_RETRY_INTERVAL, function()
			waitTimers[player] = nil
			if entries[player] ~= nil then
				return -- already assigned
			end
			local data = DataService.Get(player)
			if data == nil then
				return -- player left while waiting
			end
			local newSlot = reserveSlot(player)
			if newSlot == nil then
				retries += 1
				if retries >= MAX_WAIT_RETRIES then
					warn(`IslandService: player {player.UserId} timed out waiting for island slot`)
					return
				end
				waitTimers[player] = task.delay(WAIT_RETRY_INTERVAL, function()
					waitTimers[player] = nil
					if entries[player] == nil then
						local data = DataService.Get(player)
						if data ~= nil then
							onLoaded(player, data :: Types.PlayerData)
						end
					end
				end)
			else
				finishLoad(player, data, newSlot)
			end
		end)
		return
	end
	finishLoad(player, data, slot)
end

-- Acoes -------------------------------------------------------------------------------------------------

local function nestOf(data: Types.PlayerData, nestId: string): Types.NestRecord?
	return data.island.nests[nestId]
end

function IslandService.AssignNest(player: Player, dinoId: string, nestId: string): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	local dino = data.dinos[dinoId]
	local nest = nestOf(data, nestId)
	if dino == nil or nest == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	if not nest.unlocked then
		return false, ErrorCodes.NEST_LOCKED
	end
	if nest.dinoId ~= nil then
		return false, ErrorCodes.NEST_OCCUPIED
	end
	if dino.nestId ~= nil then
		return false, ErrorCodes.DINO_IN_NEST
	end

	nest.dinoId = dinoId
	nest.lastCollectedAt = DataService.Now()
	dino.nestId = nestId
	DataService.MarkDirty(player, "island")
	DataService.MarkDirty(player, "dinos")
	refreshNest(player, nestId)
	return true, ErrorCodes.OK
end

-- Tira o dinossauro do ninho, pagando antes o que ele acumulou.
function IslandService.UnassignNest(player: Player, nestId: string): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local nest = nestOf(data, nestId)
	if nest == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	local dinoId = nest.dinoId
	if dinoId == nil then
		return false, ErrorCodes.NEST_EMPTY, nil
	end

	local paid = ProductionService.Settle(player, nestId)
	local dino = data.dinos[dinoId]
	if dino ~= nil then
		dino.nestId = nil
	end
	nest.dinoId = nil
	nest.lastCollectedAt = DataService.Now()
	DataService.MarkDirty(player, "island")
	DataService.MarkDirty(player, "dinos")
	refreshNest(player, nestId)
	return true, ErrorCodes.OK, { coins = paid }
end

-- Abre um ninho com Coins, na ordem (o anterior precisa estar aberto). Compra salva na hora.
function IslandService.UnlockNest(player: Player, nestId: string): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	local nest = nestOf(data, nestId)
	if nest == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	if nest.unlocked then
		return false, ErrorCodes.ALREADY_OWNED
	end
	local price = Island.NestPrices[nestId]
	if price == nil then
		return false, ErrorCodes.NOT_FOR_SALE
	end
	local index = table.find(Island.NestIds, nestId) :: number
	if index > 1 then
		local previous = nestOf(data, Island.NestIds[index - 1])
		if previous == nil or not previous.unlocked then
			return false, ErrorCodes.PREREQUISITE_MISSING
		end
	end
	if data.wallet.coins < price then
		return false, ErrorCodes.INSUFFICIENT_COINS
	end
	if not EconomyService.Spend(player, "coins", price, `nest:{nestId}`) then
		return false, ErrorCodes.INSUFFICIENT_COINS
	end
	nest.unlocked = true
	nest.lastCollectedAt = DataService.Now()
	DataService.MarkDirty(player, "island")
	refreshNest(player, nestId)
	DataService.RequestSave(player)
	return true, ErrorCodes.OK
end

function IslandService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)
	ActionRouter.Register(
		Actions.AssignNest,
		Schema.object({ dinoId = Schema.id(), nestId = Schema.id() }),
		function(player, payload)
			local ok, code = IslandService.AssignNest(player, payload.dinoId, payload.nestId)
			return ok, code
		end
	)
	ActionRouter.Register(Actions.UnassignNest, Schema.object({ nestId = Schema.id() }), function(player, payload)
		return IslandService.UnassignNest(player, payload.nestId)
	end)
	ActionRouter.Register(Actions.UnlockNest, Schema.object({ nestId = Schema.id() }), function(player, payload)
		local ok, code = IslandService.UnlockNest(player, payload.nestId)
		return ok, code
	end)

	-- Textos do prompt do ninho: Strings.World.NestAction / NestObject, quando ui-ux os definir.
	local world = (Strings :: any).World
	if nestTexts == nil and type(world) == "table" then
		nestTexts = { actionText = world.NestAction, objectText = world.NestObject }
	end

	DataService.PlayerLoaded:Connect(onLoaded)
	DataService.PlayerLeaving:Connect(release)
end

function IslandService.Start()
	if Players.MaxPlayers > Island.MaxIslands then
		warn(`IslandService: Players.MaxPlayers ({Players.MaxPlayers}) exceeds Island.MaxIslands ({Island.MaxIslands})`)
	end
	getFolder()
end

return IslandService
