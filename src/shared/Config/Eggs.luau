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
			-- Common 80% (8000 bp)
			{ speciesId = "mossling", chanceBp = 1500 },
			{ speciesId = "pebbletop", chanceBp = 1500 },
			{ speciesId = "puddlesnout", chanceBp = 1500 },
			{ speciesId = "cindertail", chanceBp = 1500 },
			{ speciesId = "briarwhisk", chanceBp = 600 },
			{ speciesId = "flintpaw", chanceBp = 600 },
			{ speciesId = "sparkfin", chanceBp = 400 },
			{ speciesId = "emberkit", chanceBp = 400 },
			-- Rare 18% (1800 bp)
			{ speciesId = "thornback", chanceBp = 300 },
			{ speciesId = "cragjaw", chanceBp = 300 },
			{ speciesId = "rippleclaw", chanceBp = 300 },
			{ speciesId = "emberhorn", chanceBp = 300 },
			{ speciesId = "vinecrest", chanceBp = 150 },
			{ speciesId = "ironbeak", chanceBp = 150 },
			{ speciesId = "frostbite", chanceBp = 150 },
			{ speciesId = "flarewing", chanceBp = 150 },
			-- Epic 1.5% (150 bp)
			{ speciesId = "abyssfin", chanceBp = 50 },
			{ speciesId = "stonecrown", chanceBp = 50 },
			{ speciesId = "stormscale", chanceBp = 10 },
			{ speciesId = "lavarock", chanceBp = 10 },
			{ speciesId = "barkwarden", chanceBp = 10 },
			-- Legendary 0.5% (50 bp)
			{ speciesId = "worldroot", chanceBp = 35 },
			{ speciesId = "solarex", chanceBp = 35 },
		},
	},
	{
		id = "forest_egg",
		price = 1500,
		incubationSeconds = 300,
		drops = {
			{ speciesId = "mossling", chanceBp = 700 },
			{ speciesId = "pebbletop", chanceBp = 700 },
			{ speciesId = "puddlesnout", chanceBp = 700 },
			{ speciesId = "cindertail", chanceBp = 700 },
			{ speciesId = "briarwhisk", chanceBp = 650 },
			{ speciesId = "flintpaw", chanceBp = 650 },
			{ speciesId = "thornback", chanceBp = 600 },
			{ speciesId = "cragjaw", chanceBp = 600 },
			{ speciesId = "rippleclaw", chanceBp = 600 },
			{ speciesId = "emberhorn", chanceBp = 600 },
			{ speciesId = "vinecrest", chanceBp = 450 },
			{ speciesId = "ironbeak", chanceBp = 450 },
			{ speciesId = "frostbite", chanceBp = 450 },
			{ speciesId = "flarewing", chanceBp = 450 },
			{ speciesId = "abyssfin", chanceBp = 400 },
			{ speciesId = "stonecrown", chanceBp = 400 },
			{ speciesId = "stormscale", chanceBp = 175 },
			{ speciesId = "lavarock", chanceBp = 175 },
			{ speciesId = "barkwarden", chanceBp = 175 },
			{ speciesId = "worldroot", chanceBp = 75 },
			{ speciesId = "solarex", chanceBp = 75 },
			{ speciesId = "tidebringer", chanceBp = 75 },
			{ speciesId = "titanstone", chanceBp = 75 },
			{ speciesId = "auroravine", chanceBp = 75 },
		},
	},
	{
		id = "volcano_egg",
		price = 12000,
		incubationSeconds = 1800,
		drops = {
			{ speciesId = "mossling", chanceBp = 350 },
			{ speciesId = "pebbletop", chanceBp = 350 },
			{ speciesId = "puddlesnout", chanceBp = 350 },
			{ speciesId = "cindertail", chanceBp = 350 },
			{ speciesId = "briarwhisk", chanceBp = 300 },
			{ speciesId = "flintpaw", chanceBp = 300 },
			{ speciesId = "thornback", chanceBp = 450 },
			{ speciesId = "cragjaw", chanceBp = 450 },
			{ speciesId = "rippleclaw", chanceBp = 450 },
			{ speciesId = "emberhorn", chanceBp = 450 },
			{ speciesId = "vinecrest", chanceBp = 250 },
			{ speciesId = "ironbeak", chanceBp = 250 },
			{ speciesId = "frostbite", chanceBp = 250 },
			{ speciesId = "flarewing", chanceBp = 250 },
			{ speciesId = "abyssfin", chanceBp = 800 },
			{ speciesId = "stonecrown", chanceBp = 800 },
			{ speciesId = "stormscale", chanceBp = 600 },
			{ speciesId = "lavarock", chanceBp = 600 },
			{ speciesId = "barkwarden", chanceBp = 600 },
			{ speciesId = "worldroot", chanceBp = 375 },
			{ speciesId = "solarex", chanceBp = 375 },
			{ speciesId = "tidebringer", chanceBp = 375 },
			{ speciesId = "titanstone", chanceBp = 375 },
			{ speciesId = "auroravine", chanceBp = 300 },
		},
	},
	{
		id = "crystal_egg",
		price = 50000,
		incubationSeconds = 3600,
		drops = {
			{ speciesId = "abyssfin", chanceBp = 500 },
			{ speciesId = "stonecrown", chanceBp = 500 },
			{ speciesId = "stormscale", chanceBp = 500 },
			{ speciesId = "lavarock", chanceBp = 500 },
			{ speciesId = "barkwarden", chanceBp = 500 },
			{ speciesId = "worldroot", chanceBp = 1500 },
			{ speciesId = "solarex", chanceBp = 1500 },
			{ speciesId = "tidebringer", chanceBp = 1500 },
			{ speciesId = "titanstone", chanceBp = 1500 },
			{ speciesId = "auroravine", chanceBp = 1500 },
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
