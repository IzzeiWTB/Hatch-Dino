--!strict
-- Producao de Coins dos ninhos: coleta e recompensa offline. Dono: gameplay.
-- Nada e somado por tick: acumulo = Production.rate x min(agora - lastCollectedAt, teto).
-- A coleta credita por Grant e avanca lastCollectedAt na mesma passada, sem yield; repetir a coleta
-- encontra o acumulo zerado. O relogio do servidor e DataService.Now().
-- Contrato: docs/ARCHITECTURE.md secao 7 (Etapa 3) e secao 8.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Production = require(ReplicatedStorage.Shared.Modules.Production)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local Remotes = require(script.Parent.Parent.Net.Remotes)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local ProductionService = {}
ProductionService.Name = "ProductionService"

local remotes: { [string]: RemoteEvent } = {}
-- Recompensa offline esperando o primeiro snapshot: o cliente so escuta eventos depois de iniciar.
local pendingReward: { [Player]: { coins: number, seconds: number } } = {}

local function productionLevel(data: Types.PlayerData): number
	return data.upgrades.production or 0
end

local function rateOf(data: Types.PlayerData, nest: Types.NestRecord): number
	if nest.dinoId == nil then
		return 0
	end
	local dino = data.dinos[nest.dinoId]
	if dino == nil then
		return 0
	end
	return Production.rate(dino.speciesId, dino.level, productionLevel(data))
end

-- Coins por segundo do ninho (0 se vazio ou inexistente).
function ProductionService.RateFor(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	return rateOf(data, nest)
end

-- Coins acumulados e ainda nao coletados no ninho.
function ProductionService.Pending(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	return Production.pending(rateOf(data, nest), nest.lastCollectedAt, DataService.Now())
end

-- Paga o acumulo do ninho e reinicia a contagem. Devolve os Coins pagos (0 se nada a pagar).
-- Sem yield: credito e lastCollectedAt entram juntos no mesmo registro.
function ProductionService.Settle(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	local now = DataService.Now()
	local amount = Production.pending(rateOf(data, nest), nest.lastCollectedAt, now)
	if amount < 1 then
		return 0
	end
	local grantId = `collect:{nestId}:{nest.lastCollectedAt}:{now}`
	if not EconomyService.Grant(player, grantId, { coins = amount }) then
		return 0
	end
	nest.lastCollectedAt = now
	DataService.MarkDirty(player, "island")
	return amount
end

function ProductionService.Collect(player: Player, nestId: string): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local nest = data.island.nests[nestId]
	if nest == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	if not nest.unlocked then
		return false, ErrorCodes.NEST_LOCKED, nil
	end
	if nest.dinoId == nil then
		return false, ErrorCodes.NEST_EMPTY, nil
	end
	local paid = ProductionService.Settle(player, nestId)
	if paid < 1 then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	return true, ErrorCodes.OK, { coins = paid }
end

function ProductionService.CollectAll(player: Player): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local now = DataService.Now()
	local total = 0
	local due: { string } = {}
	for _, nestId in Island.NestIds do
		local nest = data.island.nests[nestId]
		if nest ~= nil and nest.unlocked then
			local amount = Production.pending(rateOf(data, nest), nest.lastCollectedAt, now)
			if amount >= 1 then
				total += amount
				table.insert(due, nestId)
			end
		end
	end
	if total < 1 then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	-- Uma concessao so para tudo; o id inclui o horario e o primeiro ninho pago.
	local grantId = `collectall:{now}:{due[1]}:{data.island.nests[due[1]].lastCollectedAt}`
	if not EconomyService.Grant(player, grantId, { coins = total }) then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	for _, nestId in due do
		data.island.nests[nestId].lastCollectedAt = now
	end
	DataService.MarkDirty(player, "island")
	return true, ErrorCodes.OK, { coins = total }
end

-- Recompensa pelo tempo fora. `lastSeenAt` e o meta.lastSeenAt lido na carga. Devolve a recompensa
-- (coins, seconds) ou nil. Relogio para tras rende 0 e nunca deixa lastCollectedAt no futuro.
function ProductionService.ApplyOffline(player: Player, lastSeenAt: number): { coins: number, seconds: number }?
	local data = DataService.Get(player)
	if data == nil then
		return nil
	end
	local now = DataService.Now()
	if now <= lastSeenAt then
		for _, nest in data.island.nests do
			nest.lastCollectedAt = math.min(nest.lastCollectedAt, now)
		end
		return nil
	end

	local total = 0
	for _, nest in data.island.nests do
		if nest.unlocked and nest.dinoId ~= nil then
			total += Production.offline(rateOf(data, nest), lastSeenAt, now)
		end
		-- O periodo fora ja foi contado: a contagem online recomeca agora.
		if nest.dinoId ~= nil or nest.lastCollectedAt > now then
			nest.lastCollectedAt = now
		end
	end
	DataService.MarkDirty(player, "island")
	if total < 1 then
		return nil
	end
	if not EconomyService.Grant(player, `offline:{lastSeenAt}`, { coins = total }) then
		return nil
	end
	return { coins = total, seconds = math.clamp(now - lastSeenAt, 0, Economy.OfflineCapSeconds) }
end

local function sendPendingReward(player: Player)
	local reward = pendingReward[player]
	if reward == nil then
		return
	end
	pendingReward[player] = nil
	local remote = remotes[RemoteNames.GameEvent]
	if remote then
		remote:FireClient(
			player,
			{ kind = "offlineReward", payload = { coins = reward.coins, seconds = reward.seconds } }
		)
	end
end

function ProductionService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)

	ActionRouter.Register(Actions.CollectNest, Schema.object({ nestId = Schema.id() }), function(player, payload)
		return ProductionService.Collect(player, payload.nestId)
	end)
	ActionRouter.Register(Actions.CollectAll, Schema.object({}), function(player)
		return ProductionService.CollectAll(player)
	end)

	DataService.PlayerLoaded:Connect(function(player: Player, _data: any, info: any)
		if info.isNew then
			return
		end
		local reward = ProductionService.ApplyOffline(player, info.previousSeenAt)
		if reward ~= nil then
			pendingReward[player] = reward
		end
	end)
	-- O evento so sai depois do primeiro snapshot: o cliente ja tem estado e ouvintes prontos.
	DataService.SnapshotSent:Connect(sendPendingReward)
	DataService.PlayerLeaving:Connect(function(player: Player)
		pendingReward[player] = nil
	end)
end

return ProductionService
