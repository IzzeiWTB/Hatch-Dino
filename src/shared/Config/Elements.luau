--!strict
-- Elementos e relacoes de vantagem. Todos os valores sao provisorios (GDD secao 9).
-- Para adicionar um elemento: inclua em Types.Element, em Order e, se houver vantagem, em Advantage.

local Types = require(script.Parent.Parent.Types)

export type ElementsConfig = {
	Order: { Types.Element },
	-- Advantage[a] = d significa que "a" e forte contra "d" (e "d" e fraco contra "a").
	Advantage: { [Types.Element]: Types.Element },
	StrongMultiplier: number,
	WeakMultiplier: number,
	-- Multiplicador aplicado ao dano recebido por um elemento defensivo (ex.: Earth).
	DefenseMultiplier: { [Types.Element]: number },
}

local config: ElementsConfig = {
	Order = { "Fire", "Water", "Nature", "Earth" },
	Advantage = {
		Water = "Fire",
		Fire = "Nature",
		Nature = "Water",
	},
	StrongMultiplier = 1.5,
	WeakMultiplier = 0.75,
	DefenseMultiplier = {
		Earth = 0.9,
	},
}

return config
