--!strict
-- Recompensas do DinoDex, descricoes e categorias.
-- Modulo puro: nao referencia servicos nem tipos do motor.

local Species = require(script.Parent.Parent.Config.Species)

export type DexRewardDef = {
	id: string,
	kind: string,
	amount: number,
	title: string,
	description: string,
	requirement: string,
}

export type DexRewardCategory = {
	id: string,
	title: string,
	icon: string?,
	rewards: { DexRewardDef },
}

local Config = {}

-- Recompensas por primeira descoberta de cada especie.
local FIRST: { DexRewardDef } = {}
for _, species in Species.List do
	local id = `first_{species.id}`
	local amount: number
	if species.rarity == "Legendary" then
		amount = 200
	elseif species.rarity == "Epic" then
		amount = 100
	elseif species.rarity == "Rare" then
		amount = 50
	else
		amount = 25
	end
	table.insert(FIRST, {
		id = id,
		kind = "coins",
		amount = amount,
		title = species.name,
		description = `Discover {species.name}`,
		requirement = id,
	})
end

-- Recompensas por primeira descoberta de cada raridade.
local RARITY_FIRST: { DexRewardDef } = {
	{
		id = "first_Common",
		kind = "gems",
		amount = 5,
		title = "First Common",
		description = "Discover your first Common species",
		requirement = "first_Common",
	},
	{
		id = "first_Rare",
		kind = "gems",
		amount = 15,
		title = "First Rare",
		description = "Discover your first Rare species",
		requirement = "first_Rare",
	},
	{
		id = "first_Epic",
		kind = "gems",
		amount = 50,
		title = "First Epic",
		description = "Discover your first Epic species",
		requirement = "first_Epic",
	},
	{
		id = "first_Legendary",
		kind = "gems",
		amount = 200,
		title = "First Legendary",
		description = "Discover your first Legendary species",
		requirement = "first_Legendary",
	},
}

-- Recompensas por completar uma raridade (todas as especies da raridade descobertas).
local RARITY_COMPLETE: { DexRewardDef } = {
	{
		id = "rarity_common_complete",
		kind = "gems",
		amount = 20,
		title = "Common Master",
		description = "Discover all 8 Common species",
		requirement = "rarity_common_complete",
	},
	{
		id = "rarity_rare_complete",
		kind = "gems",
		amount = 60,
		title = "Rare Master",
		description = "Discover all 8 Rare species",
		requirement = "rarity_rare_complete",
	},
	{
		id = "rarity_epic_complete",
		kind = "gems",
		amount = 150,
		title = "Epic Master",
		description = "Discover all 5 Epic species",
		requirement = "rarity_epic_complete",
	},
	{
		id = "rarity_legendary_complete",
		kind = "gems",
		amount = 500,
		title = "Legendary Master",
		description = "Discover all 5 Legendary species",
		requirement = "rarity_legendary_complete",
	},
}

-- Recompensas por completar um elemento (todas as especies do elemento descobertas).
local ELEMENT_COMPLETE: { DexRewardDef } = {
	{
		id = "element_fire_complete",
		kind = "coins",
		amount = 500,
		title = "Fire Master",
		description = "Discover all Fire species",
		requirement = "element_fire_complete",
	},
	{
		id = "element_water_complete",
		kind = "coins",
		amount = 500,
		title = "Water Master",
		description = "Discover all Water species",
		requirement = "element_water_complete",
	},
	{
		id = "element_nature_complete",
		kind = "coins",
		amount = 500,
		title = "Nature Master",
		description = "Discover all Nature species",
		requirement = "element_nature_complete",
	},
	{
		id = "element_earth_complete",
		kind = "coins",
		amount = 500,
		title = "Earth Master",
		description = "Discover all Earth species",
		requirement = "element_earth_complete",
	},
}

-- Recompensa final por completar o DinoDex.
local DEX_COMPLETE: { DexRewardDef } = {
	{
		id = "dex_complete",
		kind = "gems",
		amount = 1000,
		title = "DinoDex Master",
		description = "Discover all 26 species",
		requirement = "dex_complete",
	},
}

-- Todos os requisitos validos (para lookup rapido).
local REQUIREMENTS: { [string]: DexRewardDef } = {}
for _, reward in { FIRST, RARITY_FIRST, RARITY_COMPLETE, ELEMENT_COMPLETE, DEX_COMPLETE } do
	for _, def in reward do
		REQUIREMENTS[def.requirement] = def
	end
end

Config.Rewards = table.freeze({
	first = table.freeze(FIRST),
	rarity_first = table.freeze(RARITY_FIRST),
	rarity_complete = table.freeze(RARITY_COMPLETE),
	element_complete = table.freeze(ELEMENT_COMPLETE),
	dex_complete = table.freeze(DEX_COMPLETE),
})

Config.RequirementById = table.freeze(REQUIREMENTS)

Config.Categories = table.freeze({
	{ id = "first", title = "First Discovery", icon = "Star", rewards = Config.Rewards.first },
	{ id = "rarity_first", title = "Rarity Milestones", icon = "Gem", rewards = Config.Rewards.rarity_first },
	{ id = "rarity_complete", title = "Rarity Mastery", icon = "Trophy", rewards = Config.Rewards.rarity_complete },
	{ id = "element_complete", title = "Element Mastery", icon = "Flame", rewards = Config.Rewards.element_complete },
	{ id = "dex_complete", title = "Grand Master", icon = "Crown", rewards = Config.Rewards.dex_complete },
})

function Config.ById(requirement: string): DexRewardDef?
	return REQUIREMENTS[requirement]
end

function Config.AllRewards(): { DexRewardDef }
	local all: { DexRewardDef } = {}
	local rewardMap = Config.Rewards
	for _, key in { "first", "rarity_first", "rarity_complete", "element_complete", "dex_complete" } do
		local category = rewardMap[key]
		for _, reward in category do
			table.insert(all, reward)
		end
	end
	return all
end

function Config.TotalCount(): number
	local count = 0
	local rewardMap = Config.Rewards
	for _, key in { "first", "rarity_first", "rarity_complete", "element_complete", "dex_complete" } do
		count += #rewardMap[key]
	end
	return count
end

return Config
