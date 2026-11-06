--!strict
-- Decisao dos NPCs. Funcao deterministica dada a RNG propria do controlador.
-- Pesos privados: nunca replicar para o cliente.
-- Sempre devolve uma acao legal para a visao recebida.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Skills = require(ReplicatedStorage.Shared.Config.Skills)
local BattleTypes = require(script.Parent.BattleTypes)
local Damage = require(script.Parent.Damage)
local Rng = require(script.Parent.Rng)

export type Profile = {
	damageWeight: number,
	killBonus: number, -- soma ao escolher um golpe que derrota o alvo
	guardWeight: number, -- quanto a defesa vale quando o HP esta baixo
	noise: number, -- ruido aleatorio somado a cada opcao
}

local PROFILES: { [string]: Profile } = {
	aggressive = { damageWeight = 1.2, killBonus = 40, guardWeight = 0.2, noise = 3 },
	balanced = { damageWeight = 1, killBonus = 30, guardWeight = 0.8, noise = 4 },
	cautious = { damageWeight = 0.9, killBonus = 25, guardWeight = 1.6, noise = 4 },
}

local DEFAULT_PROFILE = "balanced"
local GUARD_BASELINE = 18

local NpcAI = {}

function NpcAI.hasProfile(name: string): boolean
	return PROFILES[name] ~= nil
end

function NpcAI.choose(
	view: BattleTypes.BattleView,
	unitId: string,
	rng: Rng.Rng,
	profileName: string
): BattleTypes.Action
	local profile = PROFILES[profileName] or PROFILES[DEFAULT_PROFILE]

	local me: BattleTypes.UnitView? = nil
	for _, unit in view.own do
		if unit.unitId == unitId then
			me = unit
		end
	end
	local guardAction: BattleTypes.Action = {
		unitId = unitId,
		actionId = Skills.GuardId,
		targetId = nil,
		turnNumber = view.round,
	}
	if me == nil or not me.alive then
		return guardAction
	end

	local bestScore = -math.huge
	local best: BattleTypes.Action = guardAction

	-- A defesa so compensa com HP baixo.
	local missing = 1 - me.hp / math.max(1, me.maxHp)
	bestScore = profile.guardWeight * missing * GUARD_BASELINE + rng:next() * profile.noise

	for _, skillId in me.skillIds do
		local skill = Skills.ById[skillId]
		if skill ~= nil and skill.kind ~= "guard" and (me.cooldowns[skillId] or 0) <= 0 then
			for _, enemy in view.enemy do
				if enemy.alive then
					local expected = Damage.expected({
						power = skill.power,
						skillElement = skill.element or me.element,
						attack = me.attack,
						defense = enemy.defense,
						defenderElement = enemy.element,
						guarding = false,
					})
					local score = expected * profile.damageWeight + rng:next() * profile.noise
					if expected >= enemy.hp then
						score += profile.killBonus
					end
					if score > bestScore then
						bestScore = score
						best = { unitId = unitId, actionId = skillId, targetId = enemy.unitId, turnNumber = view.round }
					end
				end
			end
		end
	end
	return best
end

return NpcAI
