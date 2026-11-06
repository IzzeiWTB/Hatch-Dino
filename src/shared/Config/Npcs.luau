--!strict
-- NPCs de batalha. Nomes, equipes e recompensas sao provisorios.
-- aiProfile referencia um perfil de src/server/Battle/NpcAI (os pesos da IA nao sao publicos).

local Types = require(script.Parent.Parent.Types)

export type NpcUnit = { speciesId: string, level: number, individual: Types.Individual? }

export type Npc = {
	id: string,
	name: string,
	aiProfile: string,
	team: { NpcUnit },
	rewards: { coins: number, food: number },
}

local list: { Npc } = {
	{
		id = "rookie_ranger",
		name = "Rookie Ranger Pip",
		aiProfile = "balanced",
		team = {
			{ speciesId = "mossling", level = 1 },
			{ speciesId = "pebbletop", level = 1 },
		},
		rewards = { coins = 60, food = 3 },
	},
	{
		id = "cave_keeper",
		name = "Cave Keeper Orla",
		aiProfile = "cautious",
		team = {
			{ speciesId = "puddlesnout", level = 4 },
			{ speciesId = "cragjaw", level = 5 },
			{ speciesId = "cindertail", level = 4 },
		},
		rewards = { coins = 250, food = 8 },
	},
	{
		id = "volcano_warden",
		name = "Volcano Warden Brask",
		aiProfile = "aggressive",
		team = {
			{ speciesId = "emberhorn", level = 9 },
			{ speciesId = "stonecrown", level = 10 },
			{ speciesId = "solarex", level = 10 },
		},
		rewards = { coins = 1200, food = 25 },
	},
}

local byId: { [string]: Npc } = {}
for _, npc in list do
	byId[npc.id] = npc
end

return table.freeze({
	List = list,
	ById = byId,
})
