--!strict
-- Limites de frequencia por acao (provisorios). Balde de fichas: `burst` chamadas de uma vez e
-- `perSecond` de reposicao. Acoes sem regra propria usam `default`. `Global` vale para tudo junto.
-- Dono: gameplay.

local Actions = require(game:GetService("ReplicatedStorage").Shared.Constants.Actions)

return table.freeze({
	Global = { burst = 40, perSecond = 20 },
	Default = { burst = 10, perSecond = 5 },
	Rules = {
		-- Serializa o estado inteiro: bem mais restrito.
		[Actions.RequestSnapshot] = { burst = 2, perSecond = 0.2 },
		[Actions.UpdateSettings] = { burst = 5, perSecond = 1 },
		[Actions.CollectAll] = { burst = 3, perSecond = 1 },
	},
	-- Quantos requestIds recentes cada jogador mantem para recusar repeticoes.
	RecentRequestIds = 128,
	RequestIdMaxLength = 36,
})
