--!strict
-- Maquina de estados pura da batalha (sem API do Roblox alem de GetService para achar os modulos).
-- Todos em campo, uma acao por unidade por rodada, ordem por velocidade, RNG semeado.
--
-- Fases: AWAITING_INPUT -> (todas as acoes recebidas) -> RESOLVING -> AWAITING_INPUT | ENDED.
-- Uma acao recusada devolve (false, codigo) e nao altera o estado.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local BattleConfig = require(ReplicatedStorage.Shared.Config.Battle)
local Skills = require(ReplicatedStorage.Shared.Config.Skills)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Stats = require(ReplicatedStorage.Shared.Modules.Stats)
local BattleTypes = require(script.Parent.BattleTypes)
local Damage = require(script.Parent.Damage)
local Rng = require(script.Parent.Rng)
local TurnOrder = require(script.Parent.TurnOrder)

type Side = BattleTypes.Side
type Unit = BattleTypes.Unit
type Action = BattleTypes.Action
type BattleEvent = BattleTypes.BattleEvent

export type Config = {
	battleId: string,
	seed: number,
	sideA: { BattleTypes.UnitInput },
	sideB: { BattleTypes.UnitInput },
}

export type Engine = {
	battleId: string,
	_rng: Rng.Rng,
	_round: number,
	_phase: BattleTypes.Phase,
	_units: { Unit },
	_byId: { [string]: Unit },
	_pending: { [string]: Action },
	_events: { BattleEvent },
	_outcome: BattleTypes.Outcome?,
}

local BattleEngine = {}
BattleEngine.__index = BattleEngine

local function otherSide(side: Side): Side
	return if side == "A" then "B" else "A"
end

local function buildSide(side: Side, inputs: { BattleTypes.UnitInput }, units: { Unit }, byId: { [string]: Unit })
	if #inputs < 1 or #inputs > BattleConfig.TeamSize then
		error(`side {side} needs between 1 and {BattleConfig.TeamSize} units`, 3)
	end
	for index, input in inputs do
		local species = Species.ById[input.speciesId]
		if species == nil then
			error(`unknown species {input.speciesId}`, 3)
		end
		if #input.skillIds == 0 then
			error(`unit {input.speciesId} has no skills`, 3)
		end
		local skillIds = {}
		for _, skillId in input.skillIds do
			local skill = Skills.ById[skillId]
			if skill == nil or skill.kind == "guard" then
				error(`invalid skill {skillId}`, 3)
			end
			table.insert(skillIds, skillId)
		end
		local stats = Stats.derive(input.speciesId, input.level, input.individual, input.mutationId)
		local unit: Unit = {
			unitId = `{side}{index}`,
			side = side,
			dinoId = input.dinoId,
			speciesId = input.speciesId,
			level = input.level,
			element = species.element,
			stats = table.freeze(stats),
			skillIds = table.freeze(skillIds),
			hp = stats.hp,
			alive = true,
			cooldowns = {},
			guarding = false,
		}
		table.insert(units, unit)
		byId[unit.unitId] = unit
	end
end

local function emit(self: Engine, event: { [string]: any })
	event.id = #self._events + 1
	if event.round == nil then
		event.round = self._round
	end
	table.insert(self._events, table.freeze(event) :: any)
end

local function phaseOf(self: Engine): BattleTypes.Phase
	return self._phase
end

function BattleEngine.new(config: Config): Engine
	local units: { Unit } = {}
	local byId: { [string]: Unit } = {}
	buildSide("A", config.sideA, units, byId)
	buildSide("B", config.sideB, units, byId)

	local self: Engine = {
		battleId = config.battleId,
		_rng = Rng.new(config.seed),
		_round = 1,
		_phase = "AWAITING_INPUT",
		_units = units,
		_byId = byId,
		_pending = {},
		_events = {},
		_outcome = nil,
	}
	setmetatable(self :: any, BattleEngine)
	emit(self, { type = "RoundStarted", round = 1 })
	return self
end

-- Consultas ----------------------------------------------------------------------------------------

function BattleEngine.getPhase(self: Engine): BattleTypes.Phase
	return self._phase
end

function BattleEngine.getRound(self: Engine): number
	return self._round
end

function BattleEngine.getEvents(self: Engine): { BattleEvent }
	return table.clone(self._events)
end

function BattleEngine.getOutcome(self: Engine): BattleTypes.Outcome?
	return self._outcome
end

function BattleEngine.getUnits(self: Engine): { Unit }
	return self._units
end

local function toView(unit: Unit, hasActed: boolean): BattleTypes.UnitView
	return {
		unitId = unit.unitId,
		side = unit.side,
		dinoId = unit.dinoId,
		speciesId = unit.speciesId,
		level = unit.level,
		element = unit.element,
		hp = unit.hp,
		maxHp = unit.stats.hp,
		alive = unit.alive,
		attack = unit.stats.attack,
		defense = unit.stats.defense,
		speed = unit.stats.speed,
		skillIds = table.clone(unit.skillIds),
		cooldowns = table.clone(unit.cooldowns),
		guarding = unit.guarding,
		hasActed = hasActed,
	}
end

-- Visao de um lado. As acoes pendentes do adversario nunca aparecem.
function BattleEngine.getView(self: Engine, side: Side): BattleTypes.BattleView
	local own, enemy = {}, {}
	for _, unit in self._units do
		if unit.side == side then
			table.insert(own, toView(unit, self._pending[unit.unitId] ~= nil))
		else
			table.insert(enemy, toView(unit, false))
		end
	end
	return { battleId = self.battleId, phase = self._phase, round = self._round, side = side, own = own, enemy = enemy }
end

local function aliveOf(self: Engine, side: Side): { Unit }
	local result = {}
	for _, unit in self._units do
		if unit.side == side and unit.alive then
			table.insert(result, unit)
		end
	end
	return result
end

function BattleEngine.isReady(self: Engine): boolean
	if self._phase ~= "AWAITING_INPUT" then
		return false
	end
	for _, unit in self._units do
		if unit.alive and self._pending[unit.unitId] == nil then
			return false
		end
	end
	return true
end

-- Validacao e envio de acoes ----------------------------------------------------------------------

local function validate(self: Engine, side: Side, action: any): (boolean, string)
	if self._phase == "ENDED" then
		return false, ErrorCodes.BATTLE_OVER
	end
	if side ~= "A" and side ~= "B" then
		return false, ErrorCodes.INVALID_PAYLOAD
	end
	if type(action) ~= "table" then
		return false, ErrorCodes.INVALID_PAYLOAD
	end
	local unitId, actionId, targetId, turnNumber = action.unitId, action.actionId, action.targetId, action.turnNumber
	if type(unitId) ~= "string" or type(actionId) ~= "string" or type(turnNumber) ~= "number" then
		return false, ErrorCodes.INVALID_PAYLOAD
	end
	if targetId ~= nil and type(targetId) ~= "string" then
		return false, ErrorCodes.INVALID_PAYLOAD
	end
	if self._phase ~= "AWAITING_INPUT" then
		return false, ErrorCodes.NOT_YOUR_TURN
	end
	if turnNumber ~= self._round then
		return false, ErrorCodes.INVALID_TURN
	end

	local unit = self._byId[unitId]
	if unit == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	if unit.side ~= side then
		return false, ErrorCodes.NOT_OWNED
	end
	if not unit.alive then
		return false, ErrorCodes.INVALID_ACTION
	end
	if self._pending[unitId] ~= nil then
		return false, ErrorCodes.NOT_YOUR_TURN
	end

	if actionId == Skills.GuardId then
		if targetId ~= nil and targetId ~= unitId then
			return false, ErrorCodes.INVALID_TARGET
		end
		return true, ErrorCodes.OK
	end

	if table.find(unit.skillIds, actionId) == nil then
		return false, ErrorCodes.INVALID_SKILL
	end
	if (unit.cooldowns[actionId] or 0) > 0 then
		return false, ErrorCodes.INVALID_SKILL
	end
	local target = if targetId ~= nil then self._byId[targetId] else nil
	if target == nil or target.side == side or not target.alive then
		return false, ErrorCodes.INVALID_TARGET
	end
	return true, ErrorCodes.OK
end

function BattleEngine.submit(self: Engine, side: Side, action: any): (boolean, string)
	local ok, code = validate(self, side, action)
	if not ok then
		return false, code
	end
	-- Copia exata: campos extras enviados pelo chamador sao descartados.
	self._pending[action.unitId] = table.freeze({
		unitId = action.unitId,
		actionId = action.actionId,
		targetId = if action.actionId == Skills.GuardId then nil else action.targetId,
		turnNumber = action.turnNumber,
	})
	return true, ErrorCodes.OK
end

-- Para prazo esgotado: completa as unidades sem acao com ataque basico (ou guard) usando a RNG do motor.
function BattleEngine.fillDefaults(self: Engine): number
	if self._phase ~= "AWAITING_INPUT" then
		return 0
	end
	local filled = 0
	for _, unit in self._units do
		if unit.alive and self._pending[unit.unitId] == nil then
			local enemies = aliveOf(self, otherSide(unit.side))
			local choice = Skills.GuardId
			for _, skillId in unit.skillIds do
				local skill = Skills.ById[skillId]
				if skill.kind == "basic" and (unit.cooldowns[skillId] or 0) <= 0 then
					choice = skillId
					break
				end
			end
			local targetId: string? = nil
			if choice ~= Skills.GuardId and #enemies > 0 then
				targetId = self._rng:choice(enemies).unitId
			elseif choice ~= Skills.GuardId then
				choice = Skills.GuardId
			end
			local ok = BattleEngine.submit(self, unit.side, {
				unitId = unit.unitId,
				actionId = choice,
				targetId = targetId,
				turnNumber = self._round,
			})
			if ok then
				filled += 1
			end
		end
	end
	return filled
end

-- Resolucao ----------------------------------------------------------------------------------------

local function sideHpRatio(self: Engine, side: Side): number
	local current, maximum = 0, 0
	for _, unit in self._units do
		if unit.side == side then
			current += unit.hp
			maximum += unit.stats.hp
		end
	end
	return current / math.max(1, maximum)
end

local function finish(self: Engine, winner: Side, reason: "Defeat" | "MaxRounds" | "Forfeit")
	self._phase = "ENDED"
	self._pending = {}
	local snapshot = {}
	for _, unit in self._units do
		table.insert(snapshot, table.freeze(table.clone(unit)))
	end
	self._outcome = table.freeze({
		battleId = self.battleId,
		winnerSide = winner,
		rounds = self._round,
		reason = reason,
		units = snapshot,
	})
	emit(self, { type = "BattleEnded", winnerSide = winner, reason = reason })
end

local function effectiveness(multiplier: number): "strong" | "weak" | "neutral"
	if multiplier > 1 then
		return "strong"
	elseif multiplier < 1 then
		return "weak"
	end
	return "neutral"
end

local function executeAttack(self: Engine, unit: Unit, action: Action)
	local skill = Skills.ById[action.actionId]
	local target = if action.targetId ~= nil then self._byId[action.targetId] else nil
	if target == nil or not target.alive then
		-- O alvo caiu antes desta acao: escolhe outro inimigo vivo.
		local candidates = aliveOf(self, otherSide(unit.side))
		if #candidates == 0 then
			return
		end
		target = self._rng:choice(candidates)
	end
	local victim: Unit = target :: Unit

	local result = Damage.compute({
		power = skill.power,
		skillElement = skill.element or unit.element,
		attack = unit.stats.attack,
		defense = victim.stats.defense,
		defenderElement = victim.element,
		guarding = victim.guarding,
	}, self._rng)

	victim.hp = math.max(0, victim.hp - result.damage)
	if skill.cooldown > 0 then
		unit.cooldowns[skill.id] = skill.cooldown + 1
	end
	emit(self, {
		type = "Attack",
		unitId = unit.unitId,
		targetId = victim.unitId,
		skillId = skill.id,
		damage = result.damage,
		effectiveness = effectiveness(result.multiplier),
		targetHp = victim.hp,
	})
	if victim.hp == 0 then
		victim.alive = false
		emit(self, { type = "Faint", unitId = victim.unitId })
	end
end

function BattleEngine.resolve(self: Engine): ({ BattleEvent }?, string)
	if self._phase == "ENDED" then
		return nil, ErrorCodes.BATTLE_OVER
	end
	if not BattleEngine.isReady(self) then
		return nil, ErrorCodes.INVALID_TURN
	end

	self._phase = "RESOLVING"
	local firstEvent = #self._events + 1

	local entries: { TurnOrder.Entry } = {}
	for _, unit in self._units do
		local action = self._pending[unit.unitId]
		if unit.alive and action ~= nil then
			table.insert(entries, {
				unitId = unit.unitId,
				speed = unit.stats.speed,
				guard = action.actionId == Skills.GuardId,
			})
		end
	end

	for _, unitId in TurnOrder.sort(entries, self._rng) do
		local unit = self._byId[unitId]
		local action = self._pending[unitId]
		if unit.alive and action ~= nil then
			if action.actionId == Skills.GuardId then
				unit.guarding = true
				emit(self, { type = "Guard", unitId = unitId })
			else
				executeAttack(self, unit, action)
				if #aliveOf(self, "A") == 0 then
					finish(self, "B", "Defeat")
					break
				elseif #aliveOf(self, "B") == 0 then
					finish(self, "A", "Defeat")
					break
				end
			end
		end
	end

	if phaseOf(self) ~= "ENDED" then
		-- Fim da rodada: a guarda expira e as recargas andam.
		for _, unit in self._units do
			unit.guarding = false
			for skillId, remaining in unit.cooldowns do
				if remaining > 1 then
					unit.cooldowns[skillId] = remaining - 1
				else
					unit.cooldowns[skillId] = nil
				end
			end
		end
		self._pending = {}
		if self._round >= BattleConfig.MaxRounds then
			local ratioA, ratioB = sideHpRatio(self, "A"), sideHpRatio(self, "B")
			finish(self, if ratioA > ratioB then "A" else "B", "MaxRounds")
		else
			self._round += 1
			self._phase = "AWAITING_INPUT"
			emit(self, { type = "RoundStarted" })
		end
	end

	local produced = {}
	for index = firstEvent, #self._events do
		table.insert(produced, self._events[index])
	end
	return produced, ErrorCodes.OK
end

-- Desistencia: o outro lado vence. Nao altera nada se a batalha ja terminou.
function BattleEngine.forfeit(self: Engine, side: Side): (boolean, string)
	if self._phase == "ENDED" then
		return false, ErrorCodes.BATTLE_OVER
	end
	if side ~= "A" and side ~= "B" then
		return false, ErrorCodes.INVALID_PAYLOAD
	end
	finish(self, otherSide(side), "Forfeit")
	return true, ErrorCodes.OK
end

return BattleEngine
