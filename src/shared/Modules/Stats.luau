--!strict
-- Formula unica de atributos do jogo inteiro (interface, ninhos e batalha).
-- Entradas salvas: level, individual, mutationId. Atributos finais nunca sao salvos.

local Types = require(script.Parent.Parent.Types)
local Species = require(script.Parent.Parent.Config.Species)
local Economy = require(script.Parent.Parent.Config.Economy)
local StatFormula = require(script.Parent.Parent.Config.StatFormula)

local Stats = {}

local function sanitize(value: number, minimum: number, maximum: number): number
	if value ~= value then
		return minimum
	end
	return math.clamp(math.floor(value), minimum, maximum)
end

local function scale(base: number, individual: number, level: number, growth: number, mutation: number): number
	local withIndividual = base * (1 + StatFormula.IndividualPercentPerPoint * individual)
	local atLevel = withIndividual * (1 + growth * (level - 1))
	return math.max(1, math.floor(atLevel * mutation + 0.5))
end

function Stats.derive(
	speciesId: string,
	level: number,
	individual: Types.Individual?,
	mutationId: string?
): Types.DerivedStats
	local species = Species.ById[speciesId]
	if species == nil then
		error(`unknown species {speciesId}`, 2)
	end

	local safeLevel = sanitize(level, 1, Economy.MaxLevel)
	local points = individual or { hp = 0, attack = 0, defense = 0, speed = 0 }
	local max = StatFormula.IndividualMax
	local mutation = if mutationId ~= nil then StatFormula.Mutations[mutationId] else nil
	local growth = StatFormula.GrowthPerLevel

	return {
		hp = scale(
			species.baseStats.hp,
			sanitize(points.hp, 0, max),
			safeLevel,
			growth.hp,
			mutation and mutation.hp or 1
		),
		attack = scale(
			species.baseStats.attack,
			sanitize(points.attack, 0, max),
			safeLevel,
			growth.attack,
			mutation and mutation.attack or 1
		),
		defense = scale(
			species.baseStats.defense,
			sanitize(points.defense, 0, max),
			safeLevel,
			growth.defense,
			mutation and mutation.defense or 1
		),
		speed = scale(
			species.baseStats.speed,
			sanitize(points.speed, 0, max),
			safeLevel,
			growth.speed,
			mutation and mutation.speed or 1
		),
	}
end

return Stats
