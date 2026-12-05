return function(T, Harness)
	local sandbox = Harness.new()
	local NpcAI = sandbox.require("ServerScriptService/Server/Battle/NpcAI")
	local Rng = sandbox.require("ServerScriptService/Server/Battle/Rng")
	local Rewards = sandbox.require("ServerScriptService/Server/Battle/Rewards")
	local Controllers = sandbox.require("ServerScriptService/Server/Battle/Controllers")
	local BattleEngine = sandbox.require("ServerScriptService/Server/Battle/BattleEngine")
	local Npcs = sandbox.require("ReplicatedStorage/Shared/Config/Npcs")
	local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")
	local Skills = sandbox.require("ReplicatedStorage/Shared/Config/Skills")
	local Economy = sandbox.require("ReplicatedStorage/Shared/Config/Economy")
	local BattleConfig = sandbox.require("ReplicatedStorage/Shared/Config/Battle")

	local ZERO = { hp = 0, attack = 0, defense = 0, speed = 0 }

	local function unit(speciesId, level, dinoId)
		return {
			dinoId = dinoId,
			speciesId = speciesId,
			level = level,
			individual = table.clone(ZERO),
			mutationId = nil,
			skillIds = table.clone(Species.ById[speciesId].skillIds),
		}
	end

	local function npcTeam(npc)
		local team = {}
		for _, member in npc.team do
			table.insert(team, unit(member.speciesId, member.level, nil))
		end
		return team
	end

	T.test("npcs: configuracao valida", function()
		T.ok(#Npcs.List >= 3)
		for _, npc in Npcs.List do
			T.eq(Npcs.ById[npc.id], npc)
			T.ok(NpcAI.hasProfile(npc.aiProfile), npc.id)
			T.ok(#npc.team >= 1 and #npc.team <= BattleConfig.TeamSize, npc.id)
			T.ok(npc.rewards.coins > 0 and npc.rewards.food >= 0)
			for _, member in npc.team do
				T.ok(Species.ById[member.speciesId] ~= nil, member.speciesId)
				T.ok(member.level >= 1 and member.level <= Economy.MaxLevel)
			end
		end
	end)

	T.test("ia: prefere alvo com vantagem de elemento", function()
		local engine = BattleEngine.new({
			battleId = "ai",
			seed = 1,
			sideA = { unit("puddlesnout", 5, nil) }, -- Water
			sideB = { unit("cindertail", 5, nil), unit("mossling", 5, nil) }, -- Fire e Nature
		})
		local fire = engine:getView("A").enemy[1]
		T.eq(fire.element, "Fire")
		for seed = 1, 20 do
			local action = NpcAI.choose(engine:getView("A"), "A1", Rng.new(seed), "aggressive")
			T.eq(action.targetId, fire.unitId, `seed {seed}`)
		end
	end)

	T.test("ia: prefere finalizar quando pode derrotar", function()
		local engine = BattleEngine.new({
			battleId = "ai2",
			seed = 1,
			sideA = { unit("solarex", 30, nil) },
			sideB = { unit("mossling", 1, nil) },
		})
		local action = NpcAI.choose(engine:getView("A"), "A1", Rng.new(3), "cautious")
		T.ok(action.actionId ~= Skills.GuardId)
		T.eq(action.targetId, "B1")
	end)

	T.test("ia: defende quando o HP esta muito baixo e o perfil e cauteloso", function()
		local engine = BattleEngine.new({
			battleId = "ai3",
			seed = 1,
			sideA = { unit("mossling", 1, nil) },
			sideB = { unit("pebbletop", 30, nil) },
		})
		-- Derruba o HP de A1 quase a zero.
		engine:getUnits()[1].hp = 1
		local guards = 0
		for seed = 1, 20 do
			local action = NpcAI.choose(engine:getView("A"), "A1", Rng.new(seed), "cautious")
			if action.actionId == Skills.GuardId then
				guards += 1
			end
		end
		T.ok(guards > 0, "deveria defender ao menos algumas vezes")
	end)

	T.test("ia: nunca escolhe habilidade em recarga e e deterministica", function()
		local engine = BattleEngine.new({
			battleId = "ai4",
			seed = 1,
			sideA = { unit("emberhorn", 5, nil) },
			sideB = { unit("cragjaw", 5, nil) },
		})
		engine:getUnits()[1].cooldowns[Species.ById.emberhorn.skillIds[2]] = 2
		for seed = 1, 30 do
			local first = NpcAI.choose(engine:getView("A"), "A1", Rng.new(seed), "aggressive")
			local second = NpcAI.choose(engine:getView("A"), "A1", Rng.new(seed), "aggressive")
			T.deepEq(first, second)
			T.ok(first.actionId ~= Species.ById.emberhorn.skillIds[2])
		end
	end)

	T.test("ia: perfil desconhecido usa o padrao e ainda e legal", function()
		local engine = BattleEngine.new({
			battleId = "ai5",
			seed = 1,
			sideA = { unit("mossling", 2, nil) },
			sideB = { unit("pebbletop", 2, nil) },
		})
		local action = NpcAI.choose(engine:getView("A"), "A1", Rng.new(1), "inexistente")
		T.ok((engine:submit("A", action)))
	end)

	T.test("npcs: cada NPC configurado pode ser simulado ate o fim", function()
		for _, npc in Npcs.List do
			local engine = BattleEngine.new({
				battleId = npc.id,
				seed = 99,
				sideA = { unit("thornback", 8, "d1"), unit("rippleclaw", 8, "d2"), unit("cragjaw", 8, "d3") },
				sideB = npcTeam(npc),
			})
			local outcome = Controllers.runToEnd(engine, {
				A = Controllers.newNpc("A", 1, "balanced"),
				B = Controllers.newNpc("B", 2, npc.aiProfile),
			})
			T.ok(outcome.winnerSide == "A" or outcome.winnerSide == "B", npc.id)
		end
	end)

	-- Recompensas ---------------------------------------------------------------------------------

	local function fight(playerTeam, npc, seed)
		local engine = BattleEngine.new({ battleId = `b{seed}`, seed = seed, sideA = playerTeam, sideB = npcTeam(npc) })
		return Controllers.runToEnd(engine, {
			A = Controllers.newNpc("A", seed, "balanced"),
			B = Controllers.newNpc("B", seed + 1, npc.aiProfile),
		})
	end

	local function strongTeam()
		return { unit("solarex", 30, "d1"), unit("worldroot", 30, "d2"), unit("abyssfin", 30, "d3") }
	end

	local function weakTeam()
		return { unit("mossling", 1, "d1"), unit("pebbletop", 1, "d2") }
	end

	T.test("recompensas: vitoria concede Coins, Food e XP aos participantes", function()
		local npc = Npcs.ById.cave_keeper
		local outcome = fight(strongTeam(), npc, 3)
		T.eq(outcome.winnerSide, "A")
		local result = Rewards.compute(outcome, "A", npc)
		T.eq(result.winnerSide, "A")
		T.eq(result.battleId, outcome.battleId)
		T.eq(result.rewards.coins, npc.rewards.coins)
		T.eq(result.rewards.food, npc.rewards.food)
		T.deepEq(result.participantDinoIds, { "d1", "d2", "d3" })
		T.eq(#result.defeatedEnemies, #npc.team)
		T.ok(result.rewards.dinoXp.d1 > 0)
		T.eq(result.rewards.dinoXp.d1, result.rewards.dinoXp.d3)
	end)

	T.test("recompensas: derrota nao da Coins nem Food e reduz o XP", function()
		local npc = Npcs.ById.volcano_warden
		local outcome = fight(weakTeam(), npc, 4)
		T.eq(outcome.winnerSide, "B")
		local result = Rewards.compute(outcome, "A", npc)
		T.eq(result.rewards.coins, 0)
		T.eq(result.rewards.food, 0)
		for _, xp in result.rewards.dinoXp do
			T.ok(xp >= 0)
		end
	end)

	T.test("recompensas: XP respeita o teto e vem de inimigos derrotados", function()
		local npc = Npcs.ById.volcano_warden
		local outcome = fight(strongTeam(), npc, 5)
		local result = Rewards.compute(outcome, "A", npc)
		local expected = 0
		for _, enemy in result.defeatedEnemies do
			expected += BattleConfig.Rewards.XpPerEnemyLevel * enemy.level
		end
		expected = math.min(expected, BattleConfig.Rewards.MaxXpPerDino)
		T.eq(result.rewards.dinoXp.d1, expected)
		T.ok(result.rewards.dinoXp.d1 <= BattleConfig.Rewards.MaxXpPerDino)
	end)

	T.test("recompensas: desistencia nao paga e nao inclui inimigos nao derrotados", function()
		local npc = Npcs.ById.rookie_ranger
		local engine = BattleEngine.new({ battleId = "f", seed = 1, sideA = strongTeam(), sideB = npcTeam(npc) })
		engine:forfeit("A")
		local result = Rewards.compute(engine:getOutcome(), "A", npc)
		T.eq(result.winnerSide, "B")
		T.eq(result.rewards.coins, 0)
		T.eq(#result.defeatedEnemies, 0)
		-- Sem inimigo derrotado nao ha XP: a entrada some do mapa em vez de valer 0
		-- (um XP 0 era recusado na validacao da concessao e derrubava o grant inteiro).
		T.eq(result.rewards.dinoXp.d1, nil)
	end)

	T.test("recompensas: derrota sem inimigo derrotado nao gera XP 0", function()
		local npc = Npcs.ById.volcano_warden
		local outcome = fight(weakTeam(), npc, 8)
		T.eq(outcome.winnerSide, "B")
		local result = Rewards.compute(outcome, "A", npc)
		T.eq(result.rewards.coins, 0)
		T.eq(result.rewards.food, 0)
		-- Nenhum valor 0 no mapa de XP: a concessao valida tudo ou nada.
		for dinoId, xp in result.rewards.dinoXp do
			T.ok(xp > 0, `XP de {dinoId} tem de ser positivo`)
		end
	end)

	T.test("recompensas: sem NPC (treino/PvP) so ha XP e grantId e estavel por batalha", function()
		local npc = Npcs.ById.rookie_ranger
		local outcome = fight(strongTeam(), npc, 6)
		local result = Rewards.compute(outcome, "A", nil)
		T.eq(result.rewards.coins, 0)
		T.eq(result.rewards.food, 0)
		T.eq(Rewards.grantId("x"), Rewards.grantId("x"))
		T.ok(Rewards.grantId("x") ~= Rewards.grantId("y"))
	end)

	T.test("recompensas: so o lado do jogador participa e o calculo e deterministico", function()
		local npc = Npcs.ById.rookie_ranger
		local outcome = fight(strongTeam(), npc, 7)
		local asB = Rewards.compute(outcome, "B", npc)
		T.deepEq(asB.participantDinoIds, {})
		local one, two = Rewards.compute(outcome, "A", npc), Rewards.compute(outcome, "A", npc)
		T.deepEq(one, two)
	end)
end
