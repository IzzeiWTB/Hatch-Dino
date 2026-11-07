--!strict
-- SOMENTE DESENVOLVIMENTO. Servidor falso para ver a interface sem o backend real.
-- Nunca entra em default.project.json: so existe em dev.project.json.
--
-- Cria ReplicatedStorage.Remotes e responde ao mesmo contrato do servidor real
-- (ActionRequest -> ActionResult, StateSnapshot, StatePatch). Acoes de teste usadas pelo DevPanel:
--   BuyItem{itemId="food_pack"}      compra por 50 Coins, recebe 10 Food (sucesso)
--   BuyItem{itemId="too_expensive"}  INSUFFICIENT_COINS (erro com aviso na tela)
--   BuyItem{itemId="slow"}           nunca responde (testa o timeout de 10 s do cliente)
--   CollectAll                       +500 Coins
--   CollectNest{nestId="jackpot"}    +1.234.567.890 Coins (testa formatacao de numero grande)
--   StartIncubation{eggId="new"}     cria um ovo que fica pronto em 15 s (selo no botao Hatch)
--   HatchEgg{eggId}                  abre um ovo pronto, ou EGG_NOT_READY
--   UpdateSettings{simulateGap=true} perde um patch de proposito (testa o pedido de novo snapshot)
--   ForfeitBattle                    NOT_IN_BATTLE (outro erro)
-- Acoes da Etapa 3 (ids reais de Config): BuyItem de ovo, StartIncubation, HatchEgg (devolve { dinoId, speciesId }),
-- AssignNest, UnassignNest, UnlockNest, CollectNest. O primeiro snapshot de cada sessao tambem dispara um
-- GameEvent offlineReward de exemplo.
-- A cada 5 s o servidor falso soma 10 Coins por patch, para ver o HUD mudar sozinho.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Actions = require(Shared.Constants.Actions)
local ErrorCodes = require(Shared.Constants.ErrorCodes)
local RemoteNames = require(Shared.Constants.RemoteNames)
local Types = require(Shared.Types)
local Eggs = require(Shared.Config.Eggs)
local Island = require(Shared.Config.Island)
local Production = require(Shared.Modules.Production)

type PublicState = Types.PublicState

local folder = Instance.new("Folder")
folder.Name = RemoteNames.Folder
folder.Parent = ReplicatedStorage

local function newRemote(name: string): RemoteEvent
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = folder
	return remote
end

local actionRequest = newRemote(RemoteNames.ActionRequest)
local actionResult = newRemote(RemoteNames.ActionResult)
local stateSnapshot = newRemote(RemoteNames.StateSnapshot)
local statePatch = newRemote(RemoteNames.StatePatch)
local gameEvent = newRemote(RemoteNames.GameEvent)
newRemote(RemoteNames.BattleEvent)

type Session = { version: number, state: PublicState, eggCounter: number, offlineShown: boolean? }
local sessions: { [Player]: Session } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function initialState(): PublicState
	local t = now()
	return {
		wallet = { coins = 1250, gems = 15, food = 30 },
		dinos = {
			d1 = {
				id = "d1",
				speciesId = "mossling",
				level = 3,
				xp = 20,
				individual = { hp = 5, attack = 4, defense = 3, speed = 6 },
				skillIds = {},
				obtainedAt = t - 3600,
			},
		},
		eggs = {
			e1 = {
				id = "e1",
				eggTypeId = "basic_egg",
				state = "incubating",
				incubatorSlot = 1,
				startedAt = t - 40,
				hatchAt = t - 10,
			},
			e2 = { id = "e2", eggTypeId = "forest_egg", state = "stored" },
		},
		team = {},
		island = {
			tier = 1,
			expansions = {},
			decorations = {},
			nests = {
				nest_1 = { unlocked = true, lastCollectedAt = t },
				nest_2 = { unlocked = true, lastCollectedAt = t },
				nest_3 = { unlocked = false, lastCollectedAt = t },
			},
			incubatorSlots = 2,
		},
		upgrades = {},
		cosmetics = { owned = {}, equipped = {} },
		tutorial = { step = 0, completed = false, rewarded = {} },
		stats = {
			lifetimeCoins = 0,
			eggsHatched = 0,
			battlesPlayed = 0,
			battlesWon = 0,
			battleScore = 0,
			seasonBest = {},
		},
		settings = { musicVolume = 0.5, sfxVolume = 0.5, fastHatch = false },
	}
end

local function sendSnapshot(player: Player)
	local session = sessions[player]
	if session then
		stateSnapshot:FireClient(player, { version = session.version, serverNow = now(), state = session.state })
	end
end

-- Aplica uma mudanca no estado e a envia. `lose` simula um patch perdido na rede.
local function sendPatch(player: Player, patch: { [string]: any }, lose: boolean?)
	local session = sessions[player]
	if not session then
		return
	end
	session.version += 1
	for key, value in patch do
		(session.state :: any)[key] = value
	end
	if not lose then
		statePatch:FireClient(player, { version = session.version, serverNow = now(), patch = patch })
	end
end

local function addCoins(player: Player, amount: number)
	local session = sessions[player]
	if session then
		local wallet = table.clone(session.state.wallet)
		wallet.coins += amount
		sendPatch(player, { wallet = wallet })
	end
end

local function reply(player: Player, requestId: string, ok: boolean, code: string, data: { [string]: any }?)
	actionResult:FireClient(player, { requestId = requestId, ok = ok, code = code, data = data })
end

type Handler = (player: Player, session: Session, payload: { [string]: any }) -> (string?, { [string]: any }?)
local handlers: { [string]: Handler } = {}

-- Cada handler devolve um codigo de erro, nil para sucesso, ou "SILENT" para nao responder.
handlers[Actions.RequestSnapshot] = function(player, session)
	sendSnapshot(player)
	if not session.offlineShown then
		session.offlineShown = true
		task.delay(1, function()
			gameEvent:FireClient(player, { kind = "offlineReward", payload = { coins = 1234, seconds = 5400 } })
		end)
	end
	return nil
end

handlers[Actions.CollectAll] = function(player)
	addCoins(player, 500)
	return nil
end

handlers[Actions.CollectNest] = function(player, session, payload)
	if payload.nestId == "jackpot" then
		addCoins(player, 1234567890)
		return nil
	end
	local nestId = payload.nestId
	local nest = if type(nestId) == "string" then session.state.island.nests[nestId] else nil
	local dino = if nest and nest.dinoId then session.state.dinos[nest.dinoId] else nil
	if nest == nil or dino == nil then
		return ErrorCodes.NOTHING_TO_COLLECT
	end
	local rate = Production.rate(dino.speciesId, dino.level, session.state.upgrades.production or 0)
	local amount = Production.pending(rate, nest.lastCollectedAt, now())
	if amount < 1 then
		return ErrorCodes.NOTHING_TO_COLLECT
	end
	local island = table.clone(session.state.island)
	island.nests = table.clone(island.nests)
	island.nests[nestId :: string] = { dinoId = nest.dinoId, unlocked = true, lastCollectedAt = now() }
	sendPatch(player, { island = island })
	addCoins(player, amount)
	return nil
end

handlers[Actions.BuyItem] = function(player, session, payload)
	if payload.itemId == "slow" then
		return "SILENT"
	elseif payload.itemId == "too_expensive" then
		return ErrorCodes.INSUFFICIENT_COINS
	elseif payload.itemId == "food_pack" then
		if session.state.wallet.coins < 50 then
			return ErrorCodes.INSUFFICIENT_COINS
		end
		local wallet = table.clone(session.state.wallet)
		wallet.coins -= 50
		wallet.food += 10
		sendPatch(player, { wallet = wallet })
		return nil
	end
	local egg = if type(payload.itemId) == "string" then Eggs.ById[payload.itemId] else nil
	if egg then
		local qty = if type(payload.qty) == "number" then payload.qty else 1
		if session.state.wallet.coins < egg.price * qty then
			return ErrorCodes.INSUFFICIENT_COINS
		end
		local wallet = table.clone(session.state.wallet)
		wallet.coins -= egg.price * qty
		local eggs = table.clone(session.state.eggs)
		for _ = 1, qty do
			session.eggCounter += 1
			local id = `b{session.eggCounter}`
			eggs[id] = { id = id, eggTypeId = egg.id, state = "stored" }
		end
		sendPatch(player, { wallet = wallet, eggs = eggs })
		return nil
	end
	return ErrorCodes.NOT_FOR_SALE
end

handlers[Actions.StartIncubation] = function(player, session, payload)
	local eggs = table.clone(session.state.eggs)
	local eggId = payload.eggId
	local existing = if type(eggId) == "string" then eggs[eggId] else nil
	if existing then
		local def = Eggs.ById[existing.eggTypeId]
		eggs[existing.id] = {
			id = existing.id,
			eggTypeId = existing.eggTypeId,
			state = "incubating",
			incubatorSlot = payload.slot,
			startedAt = now(),
			hatchAt = now() + (if def then def.incubationSeconds else 15),
		}
	else
		-- Botao "New egg (15s)" do painel de testes.
		session.eggCounter += 1
		local id = `n{session.eggCounter}`
		eggs[id] = {
			id = id,
			eggTypeId = "basic_egg",
			state = "incubating",
			incubatorSlot = 1,
			startedAt = now(),
			hatchAt = now() + 15,
		}
	end
	sendPatch(player, { eggs = eggs })
	return nil
end

handlers[Actions.HatchEgg] = function(player, session, payload)
	local eggId = payload.eggId
	local egg = if type(eggId) == "string" then session.state.eggs[eggId] else nil
	if egg == nil then
		return ErrorCodes.NOT_FOUND
	end
	if egg.hatchAt == nil or egg.hatchAt > now() then
		return ErrorCodes.EGG_NOT_READY
	end
	-- So para a interface: o sorteio de verdade e do servidor real (EggService).
	local def = Eggs.ById[egg.eggTypeId]
	local drops = if def then def.drops else Eggs.List[1].drops
	local speciesId = drops[math.random(1, #drops)].speciesId
	session.eggCounter += 1
	local dinoId = `dev{session.eggCounter}`
	local eggs = table.clone(session.state.eggs)
	eggs[egg.id] = nil
	local dinos = table.clone(session.state.dinos)
	dinos[dinoId] = {
		id = dinoId,
		speciesId = speciesId,
		level = 1,
		xp = 0,
		individual = { hp = 3, attack = 3, defense = 3, speed = 3 },
		skillIds = {},
		obtainedAt = now(),
	}
	sendPatch(player, { eggs = eggs, dinos = dinos })
	return nil, { dinoId = dinoId, speciesId = speciesId }
end

handlers[Actions.AssignNest] = function(player, session, payload)
	local dinoId, nestId = payload.dinoId, payload.nestId
	local dino = if type(dinoId) == "string" then session.state.dinos[dinoId] else nil
	local nest = if type(nestId) == "string" then session.state.island.nests[nestId] else nil
	if dino == nil or nest == nil then
		return ErrorCodes.NOT_FOUND
	elseif not nest.unlocked then
		return ErrorCodes.NEST_LOCKED
	elseif nest.dinoId ~= nil then
		return ErrorCodes.NEST_OCCUPIED
	elseif dino.nestId ~= nil then
		return ErrorCodes.DINO_IN_NEST
	end
	local dinos = table.clone(session.state.dinos)
	local updated = table.clone(dino)
	updated.nestId = nestId :: string
	dinos[dino.id] = updated
	local island = table.clone(session.state.island)
	island.nests = table.clone(island.nests)
	island.nests[nestId :: string] = { dinoId = dino.id, unlocked = true, lastCollectedAt = now() }
	sendPatch(player, { dinos = dinos, island = island })
	return nil
end

handlers[Actions.UnassignNest] = function(player, session, payload)
	local nestId = payload.nestId
	local nest = if type(nestId) == "string" then session.state.island.nests[nestId] else nil
	if nest == nil or nest.dinoId == nil then
		return ErrorCodes.NEST_EMPTY
	end
	local dinos = table.clone(session.state.dinos)
	local dino = dinos[nest.dinoId]
	if dino then
		local updated = table.clone(dino)
		updated.nestId = nil
		dinos[dino.id] = updated
	end
	local island = table.clone(session.state.island)
	island.nests = table.clone(island.nests)
	island.nests[nestId :: string] = { unlocked = true, lastCollectedAt = now() }
	sendPatch(player, { dinos = dinos, island = island })
	return nil
end

handlers[Actions.UnlockNest] = function(player, session, payload)
	local nestId = payload.nestId
	local price = if type(nestId) == "string" then Island.NestPrices[nestId] else nil
	local nest = if type(nestId) == "string" then session.state.island.nests[nestId] else nil
	if price == nil or nest == nil then
		return ErrorCodes.NOT_FOUND
	elseif nest.unlocked then
		return ErrorCodes.ALREADY_OWNED
	elseif session.state.wallet.coins < price then
		return ErrorCodes.INSUFFICIENT_COINS
	end
	local wallet = table.clone(session.state.wallet)
	wallet.coins -= price
	local island = table.clone(session.state.island)
	island.nests = table.clone(island.nests)
	island.nests[nestId :: string] = { unlocked = true, lastCollectedAt = now() }
	sendPatch(player, { wallet = wallet, island = island })
	return nil
end

handlers[Actions.UpdateSettings] = function(player, _, payload)
	if payload.simulateGap == true then
		sendPatch(player, { settings = { musicVolume = 0.5, sfxVolume = 0.5, fastHatch = false } }, true)
		addCoins(player, 1) -- este patch chega com a versao +2: o cliente deve detectar o salto
	end
	return nil
end

handlers[Actions.ForfeitBattle] = function()
	return ErrorCodes.NOT_IN_BATTLE
end

actionRequest.OnServerEvent:Connect(function(player: Player, action: unknown, requestId: unknown, payload: unknown)
	local session = sessions[player]
	if session == nil or type(action) ~= "string" or type(requestId) ~= "string" then
		return
	end
	local handler = handlers[action]
	if handler == nil then
		reply(player, requestId, false, ErrorCodes.INVALID_ACTION)
		return
	end
	local body: { [string]: any } = if type(payload) == "table" then payload :: any else {}
	local code, data = handler(player, session, body)
	if code == "SILENT" then
		return
	end
	reply(player, requestId, code == nil, code or ErrorCodes.OK, data)
end)

local function onPlayerAdded(player: Player)
	sessions[player] = { version = 1, state = initialState(), eggCounter = 0 }
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerRemoving:Connect(function(player)
	sessions[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(5)
		for player in sessions do
			addCoins(player, 10)
		end
	end
end)
