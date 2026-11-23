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
	modelTint: number?, -- hue shift opcional para variar visualmente (0-100, seed)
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
	specialId: string,
	modelTint: number?
): Species
	return {
		id = id,
		name = name,
		rarity = rarity,
		element = element,
		baseStats = { hp = hp, attack = attack, defense = defense, speed = speed },
		baseProduction = PRODUCTION[rarity],
		skillIds = { basicId, specialId },
		modelTint = modelTint,
	}
end

local list: { Species } = {
	-- ===== COMMON (8 especies) =====
	species("mossling", "Mossling", "Common", "Nature", 100, 9, 9, 10, "vine_lash", "spore_burst", 15),
	species("pebbletop", "Pebbletop", "Common", "Earth", 105, 9, 11, 7, "rock_bash", "pebble_barrage", 42),
	species("puddlesnout", "Puddlesnout", "Common", "Water", 95, 10, 8, 10, "splash_strike", "bubble_jet", 67),
	species("cindertail", "Cindertail", "Common", "Fire", 90, 12, 8, 9, "ember_swipe", "cinder_flick", 83),
	species("briarwhisk", "Briarwhisk", "Common", "Nature", 98, 11, 8, 11, "vine_lash", "leaf_dance", 29),
	species("flintpaw", "Flintpaw", "Common", "Earth", 108, 8, 12, 6, "rock_bash", "dust_cloud", 55),
	species("sparkfin", "Sparkfin", "Common", "Water", 92, 11, 9, 12, "splash_strike", "spark_jet", 71),
	species("emberkit", "Emberkit", "Common", "Fire", 88, 13, 7, 10, "ember_swipe", "ember_kick", 90),
	-- ===== RARE (8 especies) =====
	species("thornback", "Thornback", "Rare", "Nature", 130, 15, 14, 13, "vine_lash", "thorn_volley", 10),
	species("cragjaw", "Cragjaw", "Rare", "Earth", 140, 15, 16, 11, "rock_bash", "boulder_slam", 35),
	species("rippleclaw", "Rippleclaw", "Rare", "Water", 125, 16, 13, 15, "splash_strike", "tidal_slash", 58),
	species("emberhorn", "Emberhorn", "Rare", "Fire", 120, 18, 12, 14, "ember_swipe", "horn_blaze", 75),
	species("vinecrest", "Vinecrest", "Rare", "Nature", 135, 14, 15, 14, "vine_lash", "vine_whip", 22),
	species("ironbeak", "Ironbeak", "Rare", "Earth", 145, 16, 17, 10, "rock_bash", "iron_slam", 48),
	species("frostbite", "Frostbite", "Rare", "Water", 128, 17, 14, 16, "splash_strike", "frost_bite", 62),
	species("flarewing", "Flarewing", "Rare", "Fire", 122, 19, 11, 15, "ember_swipe", "flare_dive", 80),
	-- ===== EPIC (5 especies) =====
	species("abyssfin", "Abyssfin", "Epic", "Water", 180, 24, 20, 22, "splash_strike", "abyss_surge", 40),
	species("stonecrown", "Stonecrown", "Epic", "Earth", 200, 22, 26, 17, "rock_bash", "crown_quake", 15),
	species("stormscale", "Stormscale", "Epic", "Water", 175, 25, 19, 24, "splash_strike", "storm_surge", 55),
	species("lavarock", "Lavarock", "Epic", "Fire", 190, 28, 21, 19, "ember_swipe", "lava_burst", 70),
	species("barkwarden", "Barkwarden", "Epic", "Nature", 210, 20, 28, 16, "vine_lash", "bark_shield", 30),
	-- ===== LEGENDARY (5 especies) =====
	species("worldroot", "Worldroot", "Legendary", "Nature", 270, 36, 34, 30, "vine_lash", "ancient_bloom", 5),
	species("solarex", "Solarex", "Legendary", "Fire", 250, 42, 30, 36, "ember_swipe", "sun_flare", 88),
	species("tidebringer", "Tidebringer", "Legendary", "Water", 260, 38, 32, 34, "splash_strike", "tide_breaker", 45),
	species("titanstone", "Titanstone", "Legendary", "Earth", 290, 34, 40, 25, "rock_bash", "titan_fall", 25),
	species("auroravine", "Auroravine", "Legendary", "Nature", 255, 35, 33, 35, "vine_lash", "aurora_bloom", 60),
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
