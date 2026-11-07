--!strict
-- Especies. Nomes e valores provisorios, todos originais. Dono: battle-system.
-- gameplay referencia speciesId; a relacao entre ovo e especie (chances) fica em Config/Eggs, de gameplay.
-- baseProduction: Coins por segundo, por raridade (docs/ARCHITECTURE.md secao 8).

local Types = require(script.Parent.Parent.Types)

export type BaseStats = { hp: number, attack: number, defense: number, speed: number }

export type Species = {
	id: string,
	name: string,
	rarity: Types.Rarity,
	element: Types.Element,
	baseStats: BaseStats,
	baseProduction: number,
	skillIds: { string }, -- { ataque basico, habilidade especial }
}

local PRODUCTION: { [Types.Rarity]: number } = { Common = 1, Rare = 4, Epic = 15, Legendary = 50 }

local function species(
	id: string,
	name: string,
	rarity: Types.Rarity,
	element: Types.Element,
	hp: number,
	attack: number,
	defense: number,
	speed: number,
	basicId: string,
	specialId: string
): Species
	return {
		id = id,
		name = name,
		rarity = rarity,
		element = element,
		baseStats = { hp = hp, attack = attack, defense = defense, speed = speed },
		baseProduction = PRODUCTION[rarity],
		skillIds = { basicId, specialId },
	}
end

local list: { Species } = {
	-- Common
	species("mossling", "Mossling", "Common", "Nature", 100, 9, 9, 10, "vine_lash", "spore_burst"),
	species("pebbletop", "Pebbletop", "Common", "Earth", 105, 9, 11, 7, "rock_bash", "pebble_barrage"),
	species("puddlesnout", "Puddlesnout", "Common", "Water", 95, 10, 8, 10, "splash_strike", "bubble_jet"),
	species("cindertail", "Cindertail", "Common", "Fire", 90, 12, 8, 9, "ember_swipe", "cinder_flick"),
	-- Rare
	species("thornback", "Thornback", "Rare", "Nature", 130, 15, 14, 13, "vine_lash", "thorn_volley"),
	species("cragjaw", "Cragjaw", "Rare", "Earth", 140, 15, 16, 11, "rock_bash", "boulder_slam"),
	species("rippleclaw", "Rippleclaw", "Rare", "Water", 125, 16, 13, 15, "splash_strike", "tidal_slash"),
	species("emberhorn", "Emberhorn", "Rare", "Fire", 120, 18, 12, 14, "ember_swipe", "horn_blaze"),
	-- Epic
	species("abyssfin", "Abyssfin", "Epic", "Water", 180, 24, 20, 22, "splash_strike", "abyss_surge"),
	species("stonecrown", "Stonecrown", "Epic", "Earth", 200, 22, 26, 17, "rock_bash", "crown_quake"),
	-- Legendary
	species("worldroot", "Worldroot", "Legendary", "Nature", 270, 36, 34, 30, "vine_lash", "ancient_bloom"),
	species("solarex", "Solarex", "Legendary", "Fire", 250, 42, 30, 36, "ember_swipe", "sun_flare"),
}

local byId: { [string]: Species } = {}
for _, entry in list do
	table.freeze(entry.baseStats)
	table.freeze(entry.skillIds)
	byId[entry.id] = table.freeze(entry)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
