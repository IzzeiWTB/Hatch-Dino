--!strict
-- Ovos e chances de obtencao. Valores provisorios. Dono: gameplay.
-- As chances sao inteiros em pontos-base (1/100 de 1%): cada ovo soma exatamente 10000 (= 100%).
-- A exibicao ao jogador usa estes mesmos valores; so o sorteio acontece no servidor.

export type Drop = { speciesId: string, rarity: string, chanceBp: number }
export type EggType = {
	id: string,
	price: number,
	incubationSeconds: number,
	drops: { Drop },
}

local TOTAL_BP = 10000

local eggs: { EggType } = {
	{
		id = "basic_egg",
		price = 100,
		incubationSeconds = 30,
		drops = {
			{ speciesId = "mossling", rarity = "Common", chanceBp = 2000 },
			{ speciesId = "pebbletop", rarity = "Common", chanceBp = 2000 },
			{ speciesId = "puddlesnout", rarity = "Common", chanceBp = 2000 },
			{ speciesId = "cindertail", rarity = "Common", chanceBp = 2000 },
			{ speciesId = "thornback", rarity = "Rare", chanceBp = 450 },
			{ speciesId = "cragjaw", rarity = "Rare", chanceBp = 450 },
			{ speciesId = "rippleclaw", rarity = "Rare", chanceBp = 450 },
			{ speciesId = "emberhorn", rarity = "Rare", chanceBp = 450 },
			{ speciesId = "abyssfin", rarity = "Epic", chanceBp = 100 },
			{ speciesId = "stonecrown", rarity = "Epic", chanceBp = 100 },
		},
	},
	{
		id = "forest_egg",
		price = 1500,
		incubationSeconds = 300,
		drops = {
			{ speciesId = "mossling", rarity = "Common", chanceBp = 1375 },
			{ speciesId = "pebbletop", rarity = "Common", chanceBp = 1375 },
			{ speciesId = "puddlesnout", rarity = "Common", chanceBp = 1375 },
			{ speciesId = "cindertail", rarity = "Common", chanceBp = 1375 },
			{ speciesId = "thornback", rarity = "Rare", chanceBp = 875 },
			{ speciesId = "cragjaw", rarity = "Rare", chanceBp = 875 },
			{ speciesId = "rippleclaw", rarity = "Rare", chanceBp = 875 },
			{ speciesId = "emberhorn", rarity = "Rare", chanceBp = 875 },
			{ speciesId = "abyssfin", rarity = "Epic", chanceBp = 450 },
			{ speciesId = "stonecrown", rarity = "Epic", chanceBp = 450 },
			{ speciesId = "worldroot", rarity = "Legendary", chanceBp = 100 },
		},
	},
	{
		id = "volcano_egg",
		price = 12000,
		incubationSeconds = 1800,
		drops = {
			{ speciesId = "mossling", rarity = "Common", chanceBp = 750 },
			{ speciesId = "pebbletop", rarity = "Common", chanceBp = 750 },
			{ speciesId = "puddlesnout", rarity = "Common", chanceBp = 750 },
			{ speciesId = "cindertail", rarity = "Common", chanceBp = 750 },
			{ speciesId = "thornback", rarity = "Rare", chanceBp = 1125 },
			{ speciesId = "cragjaw", rarity = "Rare", chanceBp = 1125 },
			{ speciesId = "rippleclaw", rarity = "Rare", chanceBp = 1125 },
			{ speciesId = "emberhorn", rarity = "Rare", chanceBp = 1125 },
			{ speciesId = "abyssfin", rarity = "Epic", chanceBp = 1000 },
			{ speciesId = "stonecrown", rarity = "Epic", chanceBp = 1000 },
			{ speciesId = "worldroot", rarity = "Legendary", chanceBp = 250 },
			{ speciesId = "solarex", rarity = "Legendary", chanceBp = 250 },
		},
	},
}

local byId: { [string]: EggType } = {}
for _, egg in eggs do
	byId[egg.id] = egg
end

return table.freeze({
	TotalBp = TOTAL_BP,
	List = eggs,
	ById = byId,
	-- Ovo dado ao jogador no tutorial.
	TutorialEggId = "basic_egg",
	-- Maximo de ovos guardados fora da incubadora.
	MaxStoredEggs = 50,
})
