--!strict
-- Orchestrador de batalhas (docs/ARCHITECTURE.md secao 7). Dono: gameplay.
--
-- Responsabilidades:
--   * Cria o motor com semente unica.
--   * Gerencia controladores humano + NPC.
--   * Recebe acoes do jogador via ActionRouter e encaminha ao motor.
--   * Roda o loop ate o fim e devolve recompensas.
--   * Nao altera economia nem XP; quem concede e o gameplay (EconomyService.Grant).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ActionRouter = require(ReplicatedStorage.Server.Net.ActionRouter)
local BattleEngine = require(script.Parent.BattleEngine)
local BattleTypes = require(script.Parent.BattleTypes)
local Controllers = require(script.Parent.Controllers)
local DataService = require(script.Parent.Services.DataService)
local EconomyService = require(script.Parent.Services.EconomyService)
local DinoService = require(script.Parent.Services.DinoService)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Npcs = require(ReplicatedStorage.Shared.Config.Npcs)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Remotes = require(ReplicatedStorage.Server.Net.Remotes)
local Rewards = require(script.Parent.Rewards)
local Stats = require(ReplicatedStorage.Shared.Modules.Stats)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)

export type BattleService = {
	Start: (self: BattleService, player: Player, npcId: string) -> (boolean, string, Types.BattleResult?),
}

export type Deps = {
	remotes: { [string]: any },
	clock: (() -> number)?,
}

local BattleService = {}
BattleService.__index = BattleService

-- Mapas de batalha ativa por jogador.
local active: { [number]: {
	engine: BattleEngine.Engine,
	controllers: Controllers.ControllerSet,
	playerSide: BattleTypes.Side,
	requestId: string,
	battleId: string,
	npcId: string,
} } = {}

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
		local species = (require(ReplicatedStorage.Shared.Config.Species) :: any).ById[dino.speciesId]
		if species == nil then
			continue
		end
		local mutation = species.mutations[dino.mutationId] or species.mutations.balanced
		local derived = Stats.derive(dino.speciesId, dino.level, dino.individual, dino.mutationId)
		local skillIds: { string } = {}
		for _, skill in species.skills do
			if skill.kind ~= "guard" then
				table.insert(skillIds, skill.id)
			end
		end
		-- Pick first BattleConfig.TeamSize skills
		skillIds = table.create(#skillIds)
		for i, skillId in species.skills do
			if skill.kind ~= "guard" then
				table.insert(skillIds, skillId)
			end
			if #skillIds >= BattleConfig.TeamSize then
				break
			end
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
	-- Trim to TeamSize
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
		table.insert(inputs, {
			dinoId = nil,
			speciesId = member.speciesId,
			level = member.level,
			individual = member.individual,
			mutationId = member.mutationId,
			skillIds = member.skillIds,
		})
	end
	return inputs
end

function BattleService.Start(self: BattleService, player: Player, npcId: string): (boolean, string, Types.BattleResult?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end

	if active[player.UserId] ~= nil then
		return false, ErrorCodes.INVALID_ACTION, nil
	end

	-- Assemble teams from the player's current team and the NPC definition.
	local teamA = buildUnitInputs(player, data.team)
	if #teamA < 1 then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	local teamB = npcTeam(npcId)

	local requestId = Schema.id()()
	local battleId = Schema.id()()
	local seed = (data._battleSeed or os.time()) + player.UserId

	local engine = BattleEngine.new({
		battleId = battleId,
		seed = seed,
		sideA = teamA,
		sideB = teamB,
	})

	local humanCtrl = Controllers.newHuman("A")
	local npcCtrl = Controllers.newNpc("B", seed + 1, npcId)
	local controllers: Controllers.ControllerSet = { A = humanCtrl, B = npcCtrl }

	active[player.UserId] = {
		engine = engine,
		controllers = controllers,
		playerSide = "A",
		requestId = requestId,
		battleId = battleId,
		npcId = npcId,
	}

	-- Push battle view to the client.
	local view = BattleEngine.getView(engine, "A")
	local remote = remotes[RemoteNames.BattleStart]
	if remote then
		remote:FireClient(player, { requestId = requestId, battleId = battleId, view = view })
	end

	return true, ErrorCodes.OK, nil
end

function BattleService.Submit(player: Player, requestId: string, action: any): (boolean, string)
	local state = active[player.UserId]
	if state == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	if state.requestId ~= requestId then
		return false, ErrorCodes.DUPLICATE_REQUEST
	end

	local engine = state.engine
	if BattleEngine.getPhase(engine) ~= "AWAITING_INPUT" then
		return false, ErrorCodes.NOT_YOUR_TURN
	end

	local ok, code = BattleEngine.submit(engine, "A", action)
	if not ok then
		return false, code
	end

	-- Check if all sides have submitted.
	local humanCtrl = state.controllers.A :: any
	local npcCtrl = state.controllers.B :: any
	Controllers.collect(engine, state.controllers)
	BattleEngine.fillDefaults(engine)

	if BattleEngine.isReady(engine) then
		local events, resolveOk = BattleEngine.resolve(engine)
		if resolveOk then
			-- Push events to client.
			local remote = remotes[RemoteNames.BattleEvent]
			if remote and events then
				remote:FireClient(player, { battleId = state.battleId, events = events })
			end
			-- Continue resolving until ended (no human wait points in NPC battles).
			while BattleEngine.getPhase(engine) ~= "ENDED" do
				Controllers.collect(engine, state.controllers)
				BattleEngine.fillDefaults(engine)
				local moreEvents, _ = BattleEngine.resolve(engine)
				if remote and moreEvents then
					remote:FireClient(player, { battleId = state.battleId, events = moreEvents })
				end
			end
			-- Award rewards.
			local outcome = BattleEngine.getOutcome(engine) :: BattleTypes.Outcome
			local npc = Npcs.ById[state.npcId]
			local result = Rewards.compute(outcome, "A", npc)
			active[player.UserId] = nil
			return true, ErrorCodes.OK, result
		end
	end

	return true, ErrorCodes.OK, nil
end

function BattleService.Forfeit(player: Player, requestId: string): (boolean, string)
	local state = active[player.UserId]
	if state == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	if state.requestId ~= requestId then
		return false, ErrorCodes.DUPLICATE_REQUEST
	end
	local ok, code = BattleEngine.forfeit(state.engine, "A")
	if ok then
		active[player.UserId] = nil
		-- Push forfeit event.
		local remote = remotes[RemoteNames.BattleEvent]
		if remote then
			remote:FireClient(player, { battleId = state.battleId, events = BattleEngine.getEvents(state.engine) })
		end
	end
	return ok, code
end

-- Cleanup on disconnect.
function BattleService.PlayerRemoving(player: Player)
	active[player.UserId] = nil
end

-- Bootstrap -----------------------------------------------------------------------

function BattleService.Init()
	ActionRouter.Register(
		Actions.BattleAction,
		Schema.object({
			requestId = Schema.id(),
			unitId = Schema.id(),
			actionId = Schema.string(),
			targetId = Schema.optional(Schema.id()),
			turnNumber = Schema.number(),
		}),
		function(player: Player, payload: any)
			local ok, code, result = BattleService.Submit(player, payload.requestId, payload)
			return ok, code, result
		end
	)
	ActionRouter.Register(Actions.BattleForfeit, Schema.object({ requestId = Schema.id() }), function(player, payload)
		return BattleService.Forfeit(player, payload.requestId)
	end)

	Players.PlayerRemoving:Connect(function(player)
		BattleService.PlayerRemoving(player)
	end)
end

return BattleService
