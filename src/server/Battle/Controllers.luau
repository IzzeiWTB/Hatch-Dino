--!strict
-- Controladores: humano e NPC compartilham a mesma interface, o que prepara o PvP.
-- O motor nao sabe quem esta no controle; so recebe acoes por BattleEngine.submit.

local BattleEngine = require(script.Parent.BattleEngine)
local BattleTypes = require(script.Parent.BattleTypes)
local NpcAI = require(script.Parent.NpcAI)
local Rng = require(script.Parent.Rng)

export type Controller = {
	side: BattleTypes.Side,
	-- Devolve a acao da unidade ou nil se ainda nao decidiu (humano que nao respondeu).
	decide: (self: Controller, view: BattleTypes.BattleView, unit: BattleTypes.UnitView) -> BattleTypes.Action?,
}

export type ControllerSet = { A: Controller?, B: Controller? }

export type HumanController = {
	side: BattleTypes.Side,
	decide: (self: HumanController, view: BattleTypes.BattleView, unit: BattleTypes.UnitView) -> BattleTypes.Action?,
	setIntent: (self: HumanController, action: BattleTypes.Action) -> (),
}

local Controllers = {}

function Controllers.newNpc(side: BattleTypes.Side, seed: number, profileName: string): Controller
	local rng = Rng.new(seed)
	return {
		side = side,
		decide = function(_self: Controller, view: BattleTypes.BattleView, unit: BattleTypes.UnitView)
			return NpcAI.choose(view, unit.unitId, rng, profileName)
		end,
	}
end

-- A intencao ja foi validada pelo BattleService; o motor valida de novo ao receber.
function Controllers.newHuman(side: BattleTypes.Side): HumanController
	local intents: { [string]: BattleTypes.Action } = {}
	return {
		side = side,
		setIntent = function(_self: HumanController, action: BattleTypes.Action)
			intents[action.unitId] = action
		end,
		decide = function(_self: HumanController, _view: BattleTypes.BattleView, unit: BattleTypes.UnitView)
			local intent = intents[unit.unitId]
			intents[unit.unitId] = nil
			return intent
		end,
	}
end

-- Pede ao controlador de cada lado a acao das unidades que ainda nao agiram. Devolve quantas foram aceitas.
local function collectSide(engine: BattleEngine.Engine, side: BattleTypes.Side, controller: Controller?): number
	local accepted = 0
	if controller == nil then
		return accepted
	end
	local view = BattleEngine.getView(engine, side)
	for _, unit in view.own do
		if unit.alive and not unit.hasActed then
			local action = controller:decide(view, unit)
			if action ~= nil then
				local ok = BattleEngine.submit(engine, side, action)
				if ok then
					accepted += 1
				end
			end
		end
	end
	return accepted
end

function Controllers.collect(engine: BattleEngine.Engine, controllers: ControllerSet): number
	return collectSide(engine, "A", controllers.A) + collectSide(engine, "B", controllers.B)
end

-- Roda a batalha ate o fim (simulacao e testes). Quem nao responde recebe a acao padrao do motor.
function Controllers.runToEnd(engine: BattleEngine.Engine, controllers: ControllerSet): BattleTypes.Outcome
	while BattleEngine.getPhase(engine) ~= "ENDED" do
		Controllers.collect(engine, controllers)
		BattleEngine.fillDefaults(engine)
		BattleEngine.resolve(engine)
	end
	return BattleEngine.getOutcome(engine) :: BattleTypes.Outcome
end

return Controllers
