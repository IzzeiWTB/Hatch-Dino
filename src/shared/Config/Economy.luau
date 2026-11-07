--!strict
-- Economia. Todos os valores sao provisorios (docs/ARCHITECTURE.md secao 8). Dono: gameplay.

local Economy = {
	Starting = { coins = 150, gems = 0, food = 0 },

	-- Teto de saldo por moeda. Mantem os numeros dentro de inteiros exatos de ponto flutuante.
	MaxWallet = 1e12,

	MaxLevel = 30,

	-- Volumes por jogador (protegem o limite de 4 MB por chave; acima disso: INVENTORY_FULL).
	MaxDinos = 500,
	MaxStoredEggs = 50,
	-- Bonus de producao por nivel acima do 1 (0,04 = +4%).
	LevelProductionBonus = 0.04,

	-- XP para subir do nivel n: Base + Step (n-1) + Curve (n-1)(n-2)/2. Gera 20, 35, 55, 80.
	Xp = { Base = 20, Step = 15, Curve = 5 },

	-- Acumulo por ninho enquanto o jogador esta online, em segundos de producao.
	NestAccumulationSeconds = 3600,
	-- Producao offline: fracao da taxa e teto de tempo, em segundos.
	OfflineRate = 0.5,
	OfflineCapSeconds = 8 * 3600,

	-- Intervalo minimo entre escritas pedidas por DataService.RequestSave, por jogador (segundos).
	SaveRequestInterval = 15,

	-- Quantos grantIds recentes ficam salvos para impedir credito duplo.
	GrantHistoryLimit = 256,
	GrantIdMaxLength = 100,

	-- Limites de frequencia por jogador: balde de fichas (burst de uma vez, perSecond de reposicao).
	RateLimits = {
		Default = { burst = 16, perSecond = 8 },
		Rules = {
			BattleAction = { burst = 8, perSecond = 4 },
			RequestSnapshot = { burst = 1, perSecond = 0.2 },
			UpdateSettings = { burst = 5, perSecond = 1 },
			CollectAll = { burst = 3, perSecond = 1 },
		},
		-- Todas as acoes somadas.
		Global = { burst = 40, perSecond = 20 },
		-- requestIds recentes lembrados por jogador.
		RecentRequestIds = 64,
	},
}

return table.freeze(Economy)
