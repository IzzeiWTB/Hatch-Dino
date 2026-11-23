--!strict
-- Habilidades. Valores provisorios. Os ids sao referenciados por Species.skillIds e DinoRecord.skillIds.
-- "basic" e "special" causam dano; "guard" e a acao defensiva universal (nao entra em skillIds).

local Types = require(script.Parent.Parent.Types)

export type SkillKind = "basic" | "special" | "guard"

export type Skill = {
	id: string,
	name: string,
	kind: SkillKind,
	element: Types.Element?, -- nil: usa o elemento de quem ataca
	power: number,
	cooldown: number, -- turnos do proprio dinossauro ate poder repetir
	target: "enemy" | "self",
}

local list: { Skill } = {
	-- Ataques basicos (um por elemento)
	{
		id = "ember_swipe",
		name = "Ember Swipe",
		kind = "basic",
		element = "Fire",
		power = 40,
		cooldown = 0,
		target = "enemy",
	},
	{
		id = "splash_strike",
		name = "Splash Strike",
		kind = "basic",
		element = "Water",
		power = 40,
		cooldown = 0,
		target = "enemy",
	},
	{
		id = "vine_lash",
		name = "Vine Lash",
		kind = "basic",
		element = "Nature",
		power = 40,
		cooldown = 0,
		target = "enemy",
	},
	{
		id = "rock_bash",
		name = "Rock Bash",
		kind = "basic",
		element = "Earth",
		power = 40,
		cooldown = 0,
		target = "enemy",
	},

	-- Especiais por especie
	{
		id = "spore_burst",
		name = "Spore Burst",
		kind = "special",
		element = "Nature",
		power = 65,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "pebble_barrage",
		name = "Pebble Barrage",
		kind = "special",
		element = "Earth",
		power = 65,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "bubble_jet",
		name = "Bubble Jet",
		kind = "special",
		element = "Water",
		power = 65,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "cinder_flick",
		name = "Cinder Flick",
		kind = "special",
		element = "Fire",
		power = 65,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "thorn_volley",
		name = "Thorn Volley",
		kind = "special",
		element = "Nature",
		power = 85,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "boulder_slam",
		name = "Boulder Slam",
		kind = "special",
		element = "Earth",
		power = 85,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "tidal_slash",
		name = "Tidal Slash",
		kind = "special",
		element = "Water",
		power = 85,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "horn_blaze",
		name = "Horn Blaze",
		kind = "special",
		element = "Fire",
		power = 85,
		cooldown = 2,
		target = "enemy",
	},
	{
		id = "abyss_surge",
		name = "Abyss Surge",
		kind = "special",
		element = "Water",
		power = 105,
		cooldown = 3,
		target = "enemy",
	},
	{
		id = "crown_quake",
		name = "Crown Quake",
		kind = "special",
		element = "Earth",
		power = 105,
		cooldown = 3,
		target = "enemy",
	},
	{
		id = "ancient_bloom",
		name = "Ancient Bloom",
		kind = "special",
		element = "Nature",
		power = 130,
		cooldown = 3,
		target = "enemy",
	},
	{
		id = "sun_flare",
		name = "Sun Flare",
		kind = "special",
		element = "Fire",
		power = 130,
		cooldown = 3,
		target = "enemy",
	},

	-- Especiais adicionais por especie
	{ id = "leaf_dance", name = "Leaf Dance", kind = "special", element = "Nature", power = 70, cooldown = 2, target = "enemy" },
	{ id = "dust_cloud", name = "Dust Cloud", kind = "special", element = "Earth", power = 68, cooldown = 2, target = "enemy" },
	{ id = "spark_jet", name = "Spark Jet", kind = "special", element = "Water", power = 72, cooldown = 2, target = "enemy" },
	{ id = "ember_kick", name = "Ember Kick", kind = "special", element = "Fire", power = 70, cooldown = 2, target = "enemy" },
	{ id = "vine_whip", name = "Vine Whip", kind = "special", element = "Nature", power = 90, cooldown = 2, target = "enemy" },
	{ id = "iron_slam", name = "Iron Slam", kind = "special", element = "Earth", power = 92, cooldown = 2, target = "enemy" },
	{ id = "frost_bite", name = "Frost Bite", kind = "special", element = "Water", power = 88, cooldown = 2, target = "enemy" },
	{ id = "flare_dive", name = "Flare Dive", kind = "special", element = "Fire", power = 90, cooldown = 2, target = "enemy" },
	{ id = "storm_surge", name = "Storm Surge", kind = "special", element = "Water", power = 108, cooldown = 3, target = "enemy" },
	{ id = "lava_burst", name = "Lava Burst", kind = "special", element = "Fire", power = 110, cooldown = 3, target = "enemy" },
	{ id = "bark_shield", name = "Bark Shield", kind = "special", element = "Nature", power = 105, cooldown = 3, target = "enemy" },
	{ id = "tide_breaker", name = "Tide Breaker", kind = "special", element = "Water", power = 135, cooldown = 3, target = "enemy" },
	{ id = "titan_fall", name = "Titan Fall", kind = "special", element = "Earth", power = 140, cooldown = 3, target = "enemy" },
	{ id = "aurora_bloom", name = "Aurora Bloom", kind = "special", element = "Nature", power = 138, cooldown = 3, target = "enemy" },

	-- Defesa universal
	{ id = "guard", name = "Guard", kind = "guard", element = nil, power = 0, cooldown = 0, target = "self" },
}

local byId: { [string]: Skill } = {}
for _, skill in list do
	byId[skill.id] = table.freeze(skill)
end

return table.freeze({
	GuardId = "guard",
	List = table.freeze(list),
	ById = table.freeze(byId),
})
