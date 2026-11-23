--!strict
-- Parametros da formula unica de atributos (Modules/Stats). Valores provisorios.

export type Mutation = { hp: number, attack: number, defense: number, speed: number }

local config = {
	-- Cada ponto individual soma esta fracao ao atributo-base.
	IndividualMax = 10,
	IndividualPercentPerPoint = 0.02,
	-- Crescimento por nivel acima do 1, em fracao do valor de nivel 1.
	GrowthPerLevel = { hp = 0.1, attack = 0.06, defense = 0.06, speed = 0.04 },
	-- Mutacoes: id -> multiplicadores aplicados aos atributos base + individuais.
	Mutations = {
		balanced = { hp = 1.15, attack = 1.15, defense = 1.15, speed = 1.15 },
		strong_hp = { hp = 1.35, attack = 1.0, defense = 1.1, speed = 1.0 },
		strong_atk = { hp = 1.0, attack = 1.35, defense = 1.0, speed = 1.1 },
		strong_def = { hp = 1.1, attack = 1.0, defense = 1.35, speed = 1.0 },
		strong_spd = { hp = 1.0, attack = 1.1, defense = 1.0, speed = 1.35 },
		elite = { hp = 1.25, attack = 1.25, defense = 1.25, speed = 1.25 },
		ancient = { hp = 1.5, attack = 1.3, defense = 1.3, speed = 1.2 },
		swift = { hp = 1.0, attack = 1.15, defense = 1.0, speed = 1.5 },
	},
}

return config
