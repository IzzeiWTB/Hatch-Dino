--!strict
-- Ovos e chances de obtencao. Valores provisorios. Dono: gameplay.
-- As chances sao inteiros em pontos-base (1/100 de 1%): cada ovo soma exatamente 10000 (= 100%).
-- A exibicao ao jogador usa estes mesmos valores; so o sorteio acontece no servidor.

export type Drop = { speciesId: string, chanceBp: number }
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
			{ speciesId = "mossling", chanceBp = 2000 },
			{ speciesId = "pebbletop", chanceBp = 2000 },
			{ speciesId = "puddlesnout", chanceBp = 2000 },
			{ speciesId = "cindertail", chanceBp = 2000 },
			{ speciesId = "thornback", chanceBp = 450 },
			{ speciesId = "cragjaw", chanceBp = 450 },
			{ speciesId = "rippleclaw", chanceBp = 450 },
			{ speciesId = "emberhorn", chanceBp = 450 },
			{ speciesId = "abyssfin", chanceBp = 100 },
			{ speciesId = "stonecrown", chanceBp = 100 },
		},
	},
	{
		id = "forest_egg",
		price = 1500,
		incubationSeconds = 300,
		drops = {
			{ speciesId = "mossling", chanceBp = 1375 },
			{ speciesId = "pebbletop", chanceBp = 1375 },
			{ speciesId = "puddlesnout", chanceBp = 1375 },
			{ speciesId = "cindertail", chanceBp = 1375 },
			{ speciesId = "thornback", chanceBp = 875 },
			{ speciesId = "cragjaw", chanceBp = 875 },
			{ speciesId = "rippleclaw", chanceBp = 875 },
			{ speciesId = "emberhorn", chanceBp = 875 },
			{ speciesId = "abyssfin", chanceBp = 450 },
			{ speciesId = "stonecrown", chanceBp = 450 },
			{ speciesId = "worldroot", chanceBp = 100 },
		},
	},
	{
		id = "volcano_egg",
		price = 12000,
		incubationSeconds = 1800,
		drops = {
			{ speciesId = "mossling", chanceBp = 750 },
			{ speciesId = "pebbletop", chanceBp = 750 },
			{ speciesId = "puddlesnout", chanceBp = 750 },
			{ speciesId = "cindertail", chanceBp = 750 },
			{ speciesId = "thornback", chanceBp = 1125 },
			{ speciesId = "cragjaw", chanceBp = 1125 },
			{ speciesId = "rippleclaw", chanceBp = 1125 },
			{ speciesId = "emberhorn", chanceBp = 1125 },
			{ speciesId = "abyssfin", chanceBp = 1000 },
			{ speciesId = "stonecrown", chanceBp = 1000 },
			{ speciesId = "worldroot", chanceBp = 250 },
			{ speciesId = "solarex", chanceBp = 250 },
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
})
