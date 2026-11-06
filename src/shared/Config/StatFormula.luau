--!strict
-- Parametros da formula unica de atributos (Modules/Stats). Valores provisorios.

export type Mutation = { hp: number, attack: number, defense: number, speed: number }

local config = {
	-- Mesmo valor de Config/Economy.MaxLevel (gameplay). Stats limita o nivel por seguranca.
	MaxLevel = 30,
	-- Cada ponto individual soma esta fracao ao atributo-base.
	IndividualMax = 10,
	IndividualPercentPerPoint = 0.02,
	-- Crescimento por nivel acima do 1, em fracao do valor de nivel 1.
	GrowthPerLevel = { hp = 0.1, attack = 0.06, defense = 0.06, speed = 0.04 },
	-- Mutacoes reservadas: id -> multiplicadores. Nenhuma no MVP.
	Mutations = {} :: { [string]: Mutation },
}

return config
