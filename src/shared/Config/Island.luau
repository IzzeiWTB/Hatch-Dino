--!strict
-- Ilha, ninhos e incubadoras. Valores provisorios. Dono: gameplay.

local NEST_COUNT = 6
local STARTING_UNLOCKED = 2

local nestIds: { string } = {}
for index = 1, NEST_COUNT do
	nestIds[index] = `nest_{index}`
end

-- Preco para abrir cada ninho; os dois primeiros ja nascem abertos.
local nestPrices: { [string]: number } = {
	nest_3 = 500,
	nest_4 = 2000,
	nest_5 = 8000,
	nest_6 = 30000,
}

-- Ilhas no mundo: uma por jogador, em grade fora do Baseplate (512x512 em x e z de -256 a 256).
-- `MaxIslands` precisa cobrir Players.MaxPlayers (conferido em teste e no Start do IslandService).
local layout = table.freeze({
	Columns = 10,
	-- Distancia entre centros de ilhas vizinhas e lado do terreno, em studs.
	Spacing = 200,
	Size = 120,
	-- Centro da primeira ilha (coluna 1, linha 1). Linhas crescem em +z, colunas em +x.
	OriginX = 500,
	OriginZ = -900,
})

return table.freeze({
	MaxIslands = 100,
	Layout = layout,
	NestCount = NEST_COUNT,
	NestIds = nestIds,
	StartingUnlockedNests = STARTING_UNLOCKED,
	NestPrices = nestPrices,
	StartingIncubatorSlots = 1,
	MaxIncubatorSlots = 3,
	StartingTier = 1,
	-- Expansoes de terreno (preco em Coins).
	Expansions = {
		expansion_1 = { id = "expansion_1", price = 5000 },
		expansion_2 = { id = "expansion_2", price = 25000 },
	},
})
