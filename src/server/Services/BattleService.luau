--!strict
-- Orchestrador de batalhas (docs/ARCHITECTURE.md secao 7). Dono: gameplay.
--
-- Responsabilidades:
--   * Cria o motor com semente unica.
--   * Gerencia controladores humano + NPC.
--   * Recebe acoes do jogador via ActionRouter e encaminha ao motor.
--   * Fecha a rodada quando os dois lados agiram e devolve recompensas.
--   * Nao altera economia nem XP; quem concede e o gameplay (EconomyService.Grant).
--
-- A batalha e por turnos (docs/GDD.md secao 10): o jogador escolhe a acao de cada unidade
-- viva do seu time e a IA responde na hora. A rodada so fecha quando toda unidade viva
-- ja tem acao. Se o jogador demorar, o motor preenche as unidades sem acao com o ataque
-- basico depois de BattleConfig.TurnTimeoutSeconds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local BattleConfig = require(ReplicatedStorage.Shared.Config.Battle)
local BattleEngine = require(script.Parent.Parent.Battle.BattleEngine)
local BattleTypes = require(script.Parent.Parent.Battle.BattleTypes)
local Controllers = require(script.Parent.Parent.Battle.Controllers)
local DataService = require(script.Parent.DataService)
local DinoService = require(script.Parent.DinoService)
local EconomyService = require(script.Parent.EconomyService)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local FoodService = require(script.Parent.FoodService)
local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Npcs = require(ReplicatedStorage.Shared.Config.Npcs)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Remotes = require(script.Parent.Parent.Net.Remotes)
local Rewards = require(script.Parent.Parent.Battle.Rewards)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Types = require(ReplicatedStorage.Shared.Types)

export type BattleService = {
	Start: (player: Player, npcId: string, dinoIds: { string }?) -> (boolean, string, { [string]: any }?),
}

type TimerConfig = {
	-- Agenda a execucao do timeout de turno. Os testes sobrescrevem para controlar o tempo.
	delay: (seconds: number, callback: () -> ()) -> (),
}

type ActiveBattle = {
	engine: BattleEngine.Engine,
	controllers: Controllers.ControllerSet,
	playerSide: BattleTypes.Side,
	requestId: string,
	battleId: string,
	npcId: string,
	player: Player,
	-- Sobe a cada agendamento: o callback antigo fica invalido.
	timeoutToken: number,
}

local config: TimerConfig = {
	delay = function(seconds: number, callback: () -> ())
		task.delay(seconds, callback)
	end,
}

local BattleService = {}
BattleService.__index = BattleService
BattleService.Name = "BattleService"

-- Sinal disparado quando uma batalha termina (qualquer resultado).
-- (player, result)
BattleService.Ended = Signal.new()

-- Mapas de batalha ativa por jogador.
local active: { [number]: ActiveBattle } = {}

-- RemoteEvents usados para avisar o cliente (Remotes.Setup e idempotente).
local remotes: { [string]: RemoteEvent } = {}

-- Contador de batalhas: mantem a semente unica mesmo dentro do mesmo segundo.
local battleCounter = 0

-- Troca partes do relogio do servico (usado pelos testes).
function BattleService.Configure(overrides: { [string]: any })
	for name, value in overrides do
		(config :: any)[name] = value
	end
end

local function buildUnitInputs(player: Player, dinoIds: { string }): { BattleTypes.UnitInput }
	local data = DataService.Get(player)
	if data == nil then
		error("player data not loaded", 3)
	end
	local inputs: { BattleTypes.UnitInput } = {}
	for _, dinoId in dinoIds do
		local dino = data.dinos[dinoId]
		if dino == nil then
			continue
		end
		local species = Species.ById[dino.speciesId]
		if species == nil then
			continue
		end
		-- As skills ficam no proprio dinossauro; a engine rejeita skill de guarda.
		local skillIds: { string } = {}
		for _, skillId in dino.skillIds do
			table.insert(skillIds, skillId)
		end
		table.insert(inputs, {
			dinoId = dinoId,
			speciesId = dino.speciesId,
			level = dino.level,
			individual = dino.individual,
			mutationId = dino.mutationId,
			skillIds = skillIds,
		})
	end
	-- Limita o time ao tamanho configurado.
	while #inputs > BattleConfig.TeamSize do
		table.remove(inputs)
	end
	return inputs
end

local function npcTeam(npcId: string): { BattleTypes.UnitInput }
	local npc = Npcs.ById[npcId]
	if npc == nil then
		error(`unknown npc "{npcId}"`, 3)
	end
	local inputs: { BattleTypes.UnitInput } = {}
	for _, member in npc.team do
		local species = Species.ById[member.speciesId]
		if species == nil then
			continue
		end
		table.insert(inputs, {
			dinoId = nil,
			speciesId = member.speciesId,
			level = member.level,
			individual = member.individual or { hp = 0, attack = 0, defense = 0, speed = 0 },
			mutationId = nil,
			skillIds = table.clone(species.skillIds),
		})
	end
	return inputs
end

-- Manda a view (e os eventos da rodada, quando houver) para o cliente.
-- Empurra os eventos da rodada para o cliente. O resultado vem junto quando a batalha acabou:
-- a rodada pode ser fechada pelo timeout de turno, e nesse caso nao existe resposta de acao
-- para o cliente receber -- sem o resultado no push, o desfecho nunca chega na tela.
local function pushEvents(state: ActiveBattle, events: { BattleTypes.BattleEvent }?, result: Types.BattleResult?)
	local remote = remotes[RemoteNames.BattleEvent]
	if not remote then
		return
	end
	local payload: { [string]: any } = {
		battleId = state.battleId,
		events = events or {},
		view = BattleEngine.getView(state.engine, state.playerSide),
	}
	if result ~= nil then
		payload.result = result
	end
	remote:FireClient(state.player, payload)
end

-- Fecha a rodada quando todas as unidades vivas ja agiram. Quando a batalha acaba, concede
-- as recompensas e dispara o sinal Ended.
local function resolveRound(state: ActiveBattle): (boolean, string, { [string]: any }?)
	local engine = state.engine
	local data: { [string]: any } = {}
	if not BattleEngine.isReady(engine) then
		-- Ainda falta o jogador agir com alguma unidade: a view volta sem eventos.
		data.battleView = BattleEngine.getView(engine, state.playerSide)
		return true, ErrorCodes.OK, data
	end

	local events, code = BattleEngine.resolve(engine)
	if events == nil then
		return false, code, nil
	end

	-- Resultado primeiro: quando a batalha acaba, concede as recompensas e monta o desfecho
	-- antes do push, para o cliente receber os dois juntos.
	local result: Types.BattleResult? = nil
	if BattleEngine.getPhase(engine) == "ENDED" then
		local outcome = BattleEngine.getOutcome(engine) :: BattleTypes.Outcome
		local npc = Npcs.ById[state.npcId]
		local finished = Rewards.compute(outcome, state.playerSide, npc)
		result = finished
		active[state.player.UserId] = nil
		-- Concede as recompensas: o grantId e unico por batalha, entao nao duplica.
		local grantId = Rewards.grantId(state.battleId)
		local granted = EconomyService.Grant(state.player, grantId, {
			coins = finished.rewards.coins,
			food = finished.rewards.food,
			dinoXp = finished.rewards.dinoXp,
		})
		-- Concessao recusada: o jogador perderia a recompensa em silencio. Ja concedida
		-- (mesmo grantId) e o unico caso aceitavel.
		if not granted and not EconomyService.HasGrant(state.player, grantId) then
			warn(`BattleService: concessao de recompensa recusada na batalha {state.battleId}`)
		end
		BattleService.Ended:Fire(state.player, finished)
		data.result = finished
	end

	pushEvents(state, events, result)

	data.battleView = BattleEngine.getView(engine, state.playerSide)
	return true, ErrorCodes.OK, data
end

-- A IA joga o lado dela assim que o jogador age.
local function collectNpc(state: ActiveBattle)
	Controllers.collect(state.engine, { A = nil, B = state.controllers.B })
end

-- Fecha a rodada sem propagar o resultado: usado pelo timeout, que nao tem cliente para responder.
local function closeRound(state: ActiveBattle)
	resolveRound(state)
end

-- Agenda o prazo da rodada: se o jogador nao agir em tempo, o motor preenche as unidades
-- sem acao com o ataque basico e a rodada fecha sozinha.
local function scheduleTimeout(state: ActiveBattle)
	state.timeoutToken += 1
	local token = state.timeoutToken
	config.delay(BattleConfig.TurnTimeoutSeconds, function()
		if active[state.player.UserId] ~= state or state.timeoutToken ~= token then
			return
		end
		if BattleEngine.getPhase(state.engine) ~= "AWAITING_INPUT" then
			return
		end
		BattleEngine.fillDefaults(state.engine)
		collectNpc(state)
		closeRound(state)
		if active[state.player.UserId] == state then
			scheduleTimeout(state)
		end
	end)
end

function BattleService.Start(player: Player, npcId: string, dinoIds: { string }?): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end

	if active[player.UserId] ~= nil then
		return false, ErrorCodes.INVALID_ACTION, nil
	end

	local npc = Npcs.ById[npcId]
	if npc == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end

	-- Time do jogador: o time escolhido na tela quando ela vem, senao o time dos ninhos.
	local chosen: { string } = data.team
	if dinoIds ~= nil and #dinoIds > 0 then
		chosen = dinoIds
	end
	local teamA = buildUnitInputs(player, chosen)
	if #teamA < 1 then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	local teamB = npcTeam(npcId)

	local requestId = Guid.new()
	local battleId = Guid.new()
	-- Semente unica por batalha: o contador evita duas batalhas iguais no mesmo segundo.
	battleCounter += 1
	local seed = os.time() + player.UserId + battleCounter * 7919

	local engine = BattleEngine.new({
		battleId = battleId,
		seed = seed,
		sideA = teamA,
		sideB = teamB,
	})

	local humanCtrl = Controllers.newHuman("A")
	local npcCtrl = Controllers.newNpc("B", seed + 1, npcId)
	local controllers: Controllers.ControllerSet = { A = humanCtrl, B = npcCtrl }

	local state: ActiveBattle = {
		engine = engine,
		controllers = controllers,
		playerSide = "A",
		requestId = requestId,
		battleId = battleId,
		npcId = npcId,
		player = player,
		timeoutToken = 0,
	}
	active[player.UserId] = state

	-- Push battle view to the client.
	local view = BattleEngine.getView(engine, "A")
	local remote = remotes[RemoteNames.BattleStart]
	if remote then
		remote:FireClient(player, { requestId = requestId, battleId = battleId, view = view })
	end

	-- O ActionResult tambem leva a view e o requestId da batalha: o cliente renderiza
	-- mesmo se o remote chegar depois, e usa o requestId da batalha nas acoes seguintes.
	scheduleTimeout(state)
	return true, ErrorCodes.OK, { battleView = view, battleRequestId = requestId, battleId = battleId }
end

function BattleService.Submit(player: Player, requestId: string, action: any): (boolean, string, { [string]: any }?)
	local state = active[player.UserId]
	if state == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	if state.requestId ~= requestId then
		return false, ErrorCodes.DUPLICATE_REQUEST, nil
	end

	local engine = state.engine
	if BattleEngine.getPhase(engine) ~= "AWAITING_INPUT" then
		return false, ErrorCodes.NOT_YOUR_TURN, nil
	end

	-- O motor valida a acao (turno, skill, alvo e recarga) antes de aceitar.
	local ok, code = BattleEngine.submit(engine, state.playerSide, action)
	if not ok then
		return false, code, nil
	end

	-- A IA responde na hora; o jogador responde unidade por unidade.
	collectNpc(state)
	scheduleTimeout(state)
	return resolveRound(state)
end

function BattleService.Forfeit(player: Player, requestId: string): (boolean, string)
	local state = active[player.UserId]
	if state == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	if state.requestId ~= requestId then
		return false, ErrorCodes.DUPLICATE_REQUEST
	end
	local ok, code = BattleEngine.forfeit(state.engine, state.playerSide)
	if ok then
		active[player.UserId] = nil
		-- Push forfeit event.
		pushEvents(state, BattleEngine.getEvents(state.engine))
	end
	return ok, code
end

-- Cleanup on disconnect.
function BattleService.PlayerRemoving(player: Player)
	active[player.UserId] = nil
end

-- Bootstrap -----------------------------------------------------------------------

function BattleService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)

	ActionRouter.Register(
		Actions.StartBattle,
		Schema.object({
			requestId = Schema.id(),
			npcId = Schema.string(),
			-- Time escolhido na tela; vazio ou ausente = usa o time dos ninhos.
			dinoIds = Schema.optional(Schema.array(Schema.id(), BattleConfig.TeamSize)),
		}),
		function(player: Player, payload: any)
			local ok, code, result = BattleService.Start(player, payload.npcId, payload.dinoIds)
			return ok, code, result
		end
	)

	ActionRouter.Register(
		Actions.BattleAction,
		Schema.object({
			requestId = Schema.id(),
			unitId = Schema.id(),
			actionId = Schema.string(),
			targetId = Schema.optional(Schema.id()),
			turnNumber = Schema.number(1, 1000),
		}),
		function(player: Player, payload: any)
			local ok, code, data = BattleService.Submit(player, payload.requestId, payload)
			return ok, code, data
		end
	)
	ActionRouter.Register(Actions.ForfeitBattle, Schema.object({ requestId = Schema.id() }), function(player, payload)
		return BattleService.Forfeit(player, payload.requestId)
	end)

	-- Durante a batalha o time do jogador e o alimentacao ficam travados
	-- (docs/ARCHITECTURE.md secao 6: mudanca de atributo em batalha e recusada).
	DinoService.SetBattleGate(function(player: Player)
		return active[player.UserId] ~= nil
	end)
	FoodService.SetBattleGate(function(player: Player)
		return active[player.UserId] ~= nil
	end)

	Players.PlayerRemoving:Connect(function(player)
		BattleService.PlayerRemoving(player)
	end)
end

return BattleService
