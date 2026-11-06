--!strict
-- Parametros de batalha. Todos os valores sao provisorios.
-- Dano, ordem de turnos e recompensas leem daqui; nada e embutido nos modulos do motor.

return table.freeze({
	TeamSize = 3,
	-- Seguranca contra batalhas sem fim: ao passar disso, vence quem tem mais HP restante.
	MaxRounds = 40,
	-- Prazo para o jogador escolher as acoes de uma rodada (usado pelo BattleService).
	TurnTimeoutSeconds = 30,

	Damage = table.freeze({
		-- dano = poder * (ataque / defesa) * Scale * elemento * guarda * variacao
		Scale = 0.45,
		MinDamage = 1,
		VarianceMin = 0.9,
		VarianceMax = 1.1,
		-- Multiplicador de dano recebido enquanto a unidade esta defendendo.
		GuardMultiplier = 0.5,
	}),

	Rewards = table.freeze({
		-- XP por inimigo derrotado = XpPerEnemyLevel * nivel do inimigo.
		XpPerEnemyLevel = 10,
		-- Teto de XP concedido a cada dinossauro em uma batalha.
		MaxXpPerDino = 400,
		-- Na derrota nao ha Coins nem Food; o XP e reduzido a esta fracao.
		LossXpFraction = 0.25,
	}),
})
