--!strict
-- Calculo de dano. Servidor apenas: o cliente nunca ve a variacao nem a semente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local BattleConfig = require(ReplicatedStorage.Shared.Config.Battle)
local ElementChart = require(ReplicatedStorage.Shared.Modules.ElementChart)
local Rng = require(script.Parent.Rng)

export type DamageInput = {
	power: number,
	skillElement: Types.Element,
	attack: number,
	defense: number,
	defenderElement: Types.Element,
	guarding: boolean,
}

export type DamageResult = {
	damage: number,
	multiplier: number, -- apenas elemento (forte 1,5; fraco 0,75; Earth 0,9)
}

local Damage = {}

local function base(input: DamageInput): (number, number)
	local multiplier = ElementChart.multiplier(input.skillElement, input.defenderElement)
	local raw = input.power * (input.attack / math.max(1, input.defense)) * BattleConfig.Damage.Scale * multiplier
	if input.guarding then
		raw *= BattleConfig.Damage.GuardMultiplier
	end
	return raw, multiplier
end

-- Dano real, com variacao sorteada pela RNG do motor.
function Damage.compute(input: DamageInput, rng: Rng.Rng): DamageResult
	local raw, multiplier = base(input)
	raw *= rng:nextRange(BattleConfig.Damage.VarianceMin, BattleConfig.Damage.VarianceMax)
	return { damage = math.max(BattleConfig.Damage.MinDamage, math.floor(raw + 0.5)), multiplier = multiplier }
end

-- Dano esperado, sem sorteio. Usado pela IA para comparar opcoes.
function Damage.expected(input: DamageInput): number
	local raw = base(input)
	return math.max(BattleConfig.Damage.MinDamage, math.floor(raw + 0.5))
end

return Damage
