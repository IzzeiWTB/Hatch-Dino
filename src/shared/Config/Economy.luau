--!strict
-- Economia. Todos os valores sao provisorios (docs/ARCHITECTURE.md secao 8). Dono: gameplay.

local Economy = {
	Starting = { coins = 150, gems = 0, food = 0 },

	-- Teto de saldo por moeda. Mantem os numeros dentro de inteiros exatos de ponto flutuante.
	MaxWallet = 1e12,

	MaxLevel = 30,
	-- Bonus de producao por nivel acima do 1 (0,04 = +4%).
	LevelProductionBonus = 0.04,

	-- Coins por segundo na raridade base.
	ProductionByRarity = { Common = 1, Rare = 4, Epic = 15, Legendary = 50 },

	-- XP para subir do nivel n: Base + Step (n-1) + Curve (n-1)(n-2)/2. Gera 20, 35, 55, 80.
	Xp = { Base = 20, Step = 15, Curve = 5 },

	-- Acumulo por ninho enquanto o jogador esta online, em segundos de producao.
	NestAccumulationSeconds = 3600,
	-- Producao offline: fracao da taxa e teto de tempo, em segundos.
	OfflineRate = 0.5,
	OfflineCapSeconds = 8 * 3600,

	-- Quantos grantIds recentes ficam salvos para impedir credito duplo.
	GrantHistoryLimit = 256,
	GrantIdMaxLength = 100,
}

return table.freeze(Economy)
