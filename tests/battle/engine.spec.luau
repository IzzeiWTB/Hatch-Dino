return function(T, Harness)
	local sandbox = Harness.new()
	local BattleEngine = sandbox.require("ServerScriptService/Server/Battle/BattleEngine")
	local Controllers = sandbox.require("ServerScriptService/Server/Battle/Controllers")
	local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")
	local BattleConfig = sandbox.require("ReplicatedStorage/Shared/Config/Battle")
	local ErrorCodes = sandbox.require("ReplicatedStorage/Shared/Constants/ErrorCodes")

	local ZERO = { hp = 0, attack = 0, defense = 0, speed = 0 }

	local function unit(speciesId, level, index)
		return {
			dinoId = `dino_{speciesId}_{index or 1}`,
			speciesId = speciesId,
			level = level,
			individual = table.clone(ZERO),
			mutationId = nil,
			skillIds = table.clone(Species.ById[speciesId].skillIds),
		}
	end

	local function teamA()
		return { unit("mossling", 3, 1), unit("pebbletop", 3, 2), unit("cindertail", 3, 3) }
	end

	local function teamB()
		return { unit("puddlesnout", 3, 1), unit("thornback", 2, 2), unit("emberhorn", 2, 3) }
	end

	local function newEngine(seed, a, b)
		return BattleEngine.new({ battleId = `battle-{seed}`, seed = seed, sideA = a or teamA(), sideB = b or teamB() })
	end

	local function npcs(seed)
		return {
			A = Controllers.newNpc("A", seed + 1, "balanced"),
			B = Controllers.newNpc("B", seed + 2, "aggressive"),
		}
	end

	local function snapshot(engine)
		local views = { A = engine:getView("A"), B = engine:getView("B") }
		return { views = views, events = #engine:getEvents(), phase = engine:getPhase(), round = engine:getRound() }
	end

	local function validAction(engine, unitId, targetId)
		return {
			unitId = unitId,
			actionId = Species.ById[engine:getUnits()[1].speciesId].skillIds[1],
			targetId = targetId,
			turnNumber = engine:getRound(),
		}
	end

	-- Criacao -----------------------------------------------------------------------------------

	T.test("motor: cria 3 contra 3 com todos em campo e vivos", function()
		local engine = newEngine(1)
		T.eq(engine:getPhase(), "AWAITING_INPUT")
		T.eq(engine:getRound(), 1)
		T.eq(#engine:getUnits(), 6)
		for _, u in engine:getUnits() do
			T.ok(u.alive and u.hp == u.stats.hp)
		end
		T.eq(engine:getEvents()[1].type, "RoundStarted")
	end)

	T.test("motor: recusa times invalidos", function()
		T.throws(function()
			newEngine(1, {}, teamB())
		end)
		T.throws(function()
			local big = teamA()
			table.insert(big, unit("mossling", 1, 9))
			newEngine(1, big, teamB())
		end)
		T.throws(function()
			local ghost = unit("mossling", 1)
			ghost.speciesId = "nope"
			newEngine(1, { ghost }, teamB())
		end, "nope")
		T.throws(function()
			local bad = unit("mossling", 1)
			bad.skillIds = { "guard" }
			newEngine(1, { bad }, teamB())
		end)
		T.throws(function()
			local bad = unit("mossling", 1)
			bad.skillIds = {}
			newEngine(1, { bad }, teamB())
		end)
	end)

	T.test("motor: copia a entrada e atributos nao mudam durante a batalha", function()
		local a = teamA()
		local engine = newEngine(3, a)
		local before = {}
		for _, u in engine:getUnits() do
			before[u.unitId] = table.clone(u.stats)
		end
		a[1].level = 30
		a[1].individual.hp = 10
		table.insert(a[1].skillIds, "sun_flare")
		Controllers.runToEnd(engine, npcs(3))
		for _, u in engine:getUnits() do
			T.deepEq(u.stats, before[u.unitId], u.unitId)
			T.ok(table.isfrozen(u.stats))
		end
		T.throws(function()
			(engine:getUnits()[1].stats :: any).attack = 9999
		end)
		for _, v in engine:getView("A").own do
			T.eq(v.maxHp, before[v.unitId].hp)
		end
	end)

	-- Simulacao ---------------------------------------------------------------------------------

	T.test("motor: batalha 3v3 termina sempre com vencedor (80 seeds)", function()
		for seed = 1, 80 do
			local engine = newEngine(seed)
			local outcome = Controllers.runToEnd(engine, npcs(seed))
			T.ok(outcome.winnerSide == "A" or outcome.winnerSide == "B", `seed {seed}`)
			T.eq(engine:getPhase(), "ENDED")
			T.ok(outcome.rounds <= BattleConfig.MaxRounds)
			local aliveA, aliveB = 0, 0
			for _, u in outcome.units do
				if u.alive then
					if u.side == "A" then
						aliveA += 1
					else
						aliveB += 1
					end
				end
			end
			if outcome.reason == "Defeat" then
				T.ok(
					(outcome.winnerSide == "A" and aliveB == 0 and aliveA > 0)
						or (outcome.winnerSide == "B" and aliveA == 0 and aliveB > 0)
				)
			end
		end
	end)

	T.test("motor: batalha desigual tambem termina e o mais forte vence", function()
		local strong = { unit("solarex", 30, 1), unit("worldroot", 30, 2), unit("abyssfin", 30, 3) }
		local weak = { unit("mossling", 1, 4), unit("pebbletop", 1, 5), unit("cindertail", 1, 6) }
		local outcome = Controllers.runToEnd(newEngine(11, strong, weak), npcs(11))
		T.eq(outcome.winnerSide, "A")
	end)

	T.test("motor: mesma seed reproduz a batalha evento a evento", function()
		local first = newEngine(77)
		local second = newEngine(77)
		Controllers.runToEnd(first, npcs(77))
		Controllers.runToEnd(second, npcs(77))
		local a, b = first:getEvents(), second:getEvents()
		T.eq(#a, #b)
		for i = 1, #a do
			T.deepEq(a[i], b[i], `evento {i}`)
		end
	end)

	T.test("motor: seeds diferentes geram batalhas diferentes", function()
		local signatures = {}
		for seed = 1, 10 do
			local engine = newEngine(seed)
			Controllers.runToEnd(engine, npcs(1))
			local parts = {}
			for _, e in engine:getEvents() do
				table.insert(parts, `{e.type}:{e.unitId}:{e.damage}`)
			end
			signatures[table.concat(parts, "|")] = true
		end
		local count = 0
		for _ in signatures do
			count += 1
		end
		T.ok(count > 1)
	end)

	T.test("motor: eventos tem ids sequenciais sem falhas", function()
		local engine = newEngine(5)
		Controllers.runToEnd(engine, npcs(5))
		for i, e in engine:getEvents() do
			T.eq(e.id, i)
		end
		local events = engine:getEvents()
		T.eq(events[#events].type, "BattleEnded")
	end)

	T.test("motor: unidade derrotada nao age depois de cair", function()
		for seed = 1, 30 do
			local engine = newEngine(seed)
			Controllers.runToEnd(engine, npcs(seed))
			local fainted = {}
			for _, e in engine:getEvents() do
				if e.type == "Attack" or e.type == "Guard" then
					T.no(fainted[e.unitId :: string], `{e.unitId} agiu depois de cair (seed {seed})`)
				end
				if e.type == "Faint" then
					fainted[e.unitId :: string] = true
				end
			end
		end
	end)

	T.test("motor: no maximo uma acao por unidade por rodada", function()
		local engine = newEngine(9)
		Controllers.runToEnd(engine, npcs(9))
		local perRound = {}
		for _, e in engine:getEvents() do
			if e.type == "Attack" or e.type == "Guard" then
				local key = `{e.round}:{e.unitId}`
				T.no(perRound[key], key)
				perRound[key] = true
			end
		end
	end)

	-- Validacao ---------------------------------------------------------------------------------

	T.test("motor: acoes invalidas sao recusadas sem alterar o estado", function()
		local engine = newEngine(2)
		local before = snapshot(engine)
		local skill = Species.ById.mossling.skillIds[1]
		local special = Species.ById.mossling.skillIds[2]
		local cases = {
			{ "A", nil, ErrorCodes.INVALID_PAYLOAD },
			{ "A", "texto", ErrorCodes.INVALID_PAYLOAD },
			{ "A", { unitId = 5, actionId = skill, targetId = "B1", turnNumber = 1 }, ErrorCodes.INVALID_PAYLOAD },
			{ "A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = "1" }, ErrorCodes.INVALID_PAYLOAD },
			{ "A", { unitId = "A1", actionId = skill, targetId = 7, turnNumber = 1 }, ErrorCodes.INVALID_PAYLOAD },
			{ "Z", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 1 }, ErrorCodes.INVALID_PAYLOAD },
			{ "A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 2 }, ErrorCodes.INVALID_TURN },
			{ "A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 0 }, ErrorCodes.INVALID_TURN },
			{ "A", { unitId = "A9", actionId = skill, targetId = "B1", turnNumber = 1 }, ErrorCodes.NOT_FOUND },
			{ "A", { unitId = "B1", actionId = skill, targetId = "A1", turnNumber = 1 }, ErrorCodes.NOT_OWNED },
			{
				"A",
				{ unitId = "A1", actionId = "sun_flare", targetId = "B1", turnNumber = 1 },
				ErrorCodes.INVALID_SKILL,
			},
			{
				"A",
				{ unitId = "A1", actionId = "nao_existe", targetId = "B1", turnNumber = 1 },
				ErrorCodes.INVALID_SKILL,
			},
			{ "A", { unitId = "A1", actionId = skill, targetId = nil, turnNumber = 1 }, ErrorCodes.INVALID_TARGET },
			{ "A", { unitId = "A1", actionId = skill, targetId = "A2", turnNumber = 1 }, ErrorCodes.INVALID_TARGET },
			{ "A", { unitId = "A1", actionId = skill, targetId = "A1", turnNumber = 1 }, ErrorCodes.INVALID_TARGET },
			{ "A", { unitId = "A1", actionId = skill, targetId = "B9", turnNumber = 1 }, ErrorCodes.INVALID_TARGET },
			{ "A", { unitId = "A1", actionId = "guard", targetId = "B1", turnNumber = 1 }, ErrorCodes.INVALID_TARGET },
		}
		for index, case in cases do
			local ok, code = engine:submit(case[1], case[2])
			T.no(ok, `caso {index} deveria falhar`)
			T.eq(code, case[3], `caso {index}`)
		end
		T.deepEq(snapshot(engine), before)
		-- Sanidade: a mesma unidade ainda aceita uma acao valida.
		T.ok((engine:submit("A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 1 })))
		T.ok(special ~= nil)
	end)

	T.test("motor: segunda acao da mesma unidade na rodada e recusada", function()
		local engine = newEngine(2)
		local skill = Species.ById.mossling.skillIds[1]
		T.ok((engine:submit("A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 1 })))
		local before = snapshot(engine)
		local ok, code = engine:submit("A", { unitId = "A1", actionId = "guard", turnNumber = 1 })
		T.no(ok)
		T.eq(code, ErrorCodes.NOT_YOUR_TURN)
		T.deepEq(snapshot(engine), before)
	end)

	T.test("motor: campos extras no payload sao descartados", function()
		local engine = newEngine(2)
		local skill = Species.ById.mossling.skillIds[1]
		T.ok((engine:submit("A", { unitId = "A1", actionId = skill, targetId = "B1", turnNumber = 1, damage = 99999 })))
		engine:fillDefaults()
		engine:resolve()
		for _, e in engine:getEvents() do
			if e.type == "Attack" and e.unitId == "A1" then
				T.ok((e.damage :: number) < 200)
			end
		end
	end)

	T.test("motor: resolver sem todas as acoes e recusado", function()
		local engine = newEngine(2)
		local events, code = engine:resolve()
		T.eq(events, nil)
		T.eq(code, ErrorCodes.INVALID_TURN)
		T.eq(engine:getPhase(), "AWAITING_INPUT")
	end)

	T.test("motor: depois do fim tudo e recusado", function()
		local engine = newEngine(4)
		Controllers.runToEnd(engine, npcs(4))
		local before = snapshot(engine)
		local ok, code = engine:submit("A", { unitId = "A1", actionId = "guard", turnNumber = engine:getRound() })
		T.no(ok)
		T.eq(code, ErrorCodes.BATTLE_OVER)
		local events, resolveCode = engine:resolve()
		T.eq(events, nil)
		T.eq(resolveCode, ErrorCodes.BATTLE_OVER)
		local forfeitOk, forfeitCode = engine:forfeit("A")
		T.no(forfeitOk)
		T.eq(forfeitCode, ErrorCodes.BATTLE_OVER)
		T.eq(engine:fillDefaults(), 0)
		T.deepEq(snapshot(engine), before)
	end)

	T.test("motor: unidade derrotada nao aceita acao", function()
		local engine = newEngine(6)
		-- Joga ate cair alguem do lado A.
		local controllers = npcs(6)
		local fallen
		for _ = 1, BattleConfig.MaxRounds do
			Controllers.collect(engine, controllers)
			engine:fillDefaults()
			engine:resolve()
			for _, u in engine:getUnits() do
				if not u.alive and u.side == "A" then
					fallen = u.unitId
				end
			end
			if fallen or engine:getPhase() == "ENDED" then
				break
			end
		end
		T.ok(fallen ~= nil, "esperava alguem cair")
		if engine:getPhase() == "AWAITING_INPUT" then
			local ok, code = engine:submit("A", { unitId = fallen, actionId = "guard", turnNumber = engine:getRound() })
			T.no(ok)
			T.eq(code, ErrorCodes.INVALID_ACTION)
		end
	end)

	T.test("motor: recarga bloqueia habilidade especial por turnos", function()
		local engine = newEngine(8)
		local special = Species.ById.mossling.skillIds[2]
		T.ok((engine:submit("A", { unitId = "A1", actionId = special, targetId = "B1", turnNumber = 1 })))
		engine:fillDefaults()
		engine:resolve()
		T.eq(engine:getPhase(), "AWAITING_INPUT")
		local a1 = engine:getView("A").own[1]
		T.ok(a1.alive, "A1 deveria sobreviver a rodada 1")
		T.ok(a1.cooldowns[special] ~= nil)
		-- Rodadas 2 e 3: especial em recarga (cooldown 2). Rodada 4: liberada.
		for round = 2, 4 do
			local ok, code =
				engine:submit("A", { unitId = "A1", actionId = special, targetId = "B1", turnNumber = round })
			if round < 4 then
				T.no(ok, `rodada {round}`)
				T.eq(code, ErrorCodes.INVALID_SKILL)
				T.ok((engine:submit("A", { unitId = "A1", actionId = "guard", turnNumber = round })))
				engine:fillDefaults()
				engine:resolve()
			else
				T.ok(ok, "recarga deveria ter terminado")
			end
		end
	end)

	T.test("motor: guarda reduz o dano recebido na mesma seed", function()
		local function damageAgainstA1(guard)
			local engine = BattleEngine.new({
				battleId = "g",
				seed = 21,
				sideA = { unit("pebbletop", 5, 1) },
				sideB = { unit("emberhorn", 5, 2) },
			})
			engine:submit("A", {
				unitId = "A1",
				actionId = if guard then "guard" else "rock_bash",
				targetId = if guard then nil else "B1",
				turnNumber = 1,
			})
			engine:submit("B", { unitId = "B1", actionId = "ember_swipe", targetId = "A1", turnNumber = 1 })
			engine:resolve()
			for _, e in engine:getEvents() do
				if e.type == "Attack" and e.unitId == "B1" then
					return e.damage :: number
				end
			end
			return -1
		end
		local guarded, open = damageAgainstA1(true), damageAgainstA1(false)
		T.ok(guarded > 0 and guarded < open, `{guarded} < {open}`)
	end)

	T.test("motor: guarda expira ao fim da rodada", function()
		local engine = newEngine(12)
		for _, u in engine:getUnits() do
			engine:submit(u.side, { unitId = u.unitId, actionId = "guard", turnNumber = 1 })
		end
		engine:resolve()
		for _, v in engine:getView("A").own do
			T.no(v.guarding)
		end
	end)

	T.test("motor: prazo esgotado completa acoes padrao e a batalha continua", function()
		local engine = newEngine(13)
		T.eq(engine:fillDefaults(), 6)
		T.ok(engine:isReady())
		local events, code = engine:resolve()
		T.ok(events ~= nil)
		T.eq(code, ErrorCodes.OK)
		T.eq(engine:fillDefaults() >= 0, true)
	end)

	T.test("motor: desistencia encerra e o outro lado vence", function()
		local engine = newEngine(14)
		local ok = engine:forfeit("A")
		T.ok(ok)
		local outcome = engine:getOutcome()
		T.eq(outcome.winnerSide, "B")
		T.eq(outcome.reason, "Forfeit")
		T.eq(engine:getPhase(), "ENDED")
	end)

	T.test("motor: limite de rodadas encerra com vencedor", function()
		local passive = function(side)
			return {
				side = side,
				decide = function(_self, view, u)
					return { unitId = u.unitId, actionId = "guard", turnNumber = view.round }
				end,
			}
		end
		local engine = newEngine(15)
		local outcome = Controllers.runToEnd(engine, { A = passive("A"), B = passive("B") })
		T.eq(outcome.reason, "MaxRounds")
		T.eq(outcome.rounds, BattleConfig.MaxRounds)
		T.ok(outcome.winnerSide == "A" or outcome.winnerSide == "B")
	end)

	T.test("motor: visao nao vaza acoes pendentes do adversario", function()
		local engine = newEngine(16)
		engine:submit("B", { unitId = "B1", actionId = "guard", turnNumber = 1 })
		for _, v in engine:getView("A").enemy do
			T.no(v.hasActed)
		end
		T.ok(engine:getView("B").own[1].hasActed)
		for key in engine:getView("A") do
			T.no(
				string.find(tostring(key), "pending")
					or string.find(tostring(key), "seed")
					or string.find(tostring(key), "rng")
			)
		end
	end)

	-- Controladores -----------------------------------------------------------------------------

	T.test("controladores: humano e NPC usam a mesma interface", function()
		local human = Controllers.newHuman("A")
		local npc = Controllers.newNpc("B", 1, "balanced")
		T.eq(type(human.decide), "function")
		T.eq(type(npc.decide), "function")
		local engine = newEngine(17)
		local view = engine:getView("A")
		T.eq(human:decide(view, view.own[1]), nil)
		human:setIntent({ unitId = "A1", actionId = "guard", turnNumber = 1 })
		local intent = human:decide(view, view.own[1])
		T.eq(intent.actionId, "guard")
		T.eq(human:decide(view, view.own[1]), nil, "intencao e consumida")
	end)

	T.test("controladores: humano com intencao joga contra NPC e a acao e respeitada", function()
		local engine = newEngine(18)
		local human = Controllers.newHuman("A")
		human:setIntent({ unitId = "A1", actionId = "guard", targetId = nil, turnNumber = 1 })
		local controllers = { A = human, B = Controllers.newNpc("B", 5, "balanced") }
		Controllers.collect(engine, controllers)
		engine:fillDefaults()
		engine:resolve()
		local guarded = false
		for _, e in engine:getEvents() do
			if e.type == "Guard" and e.unitId == "A1" then
				guarded = true
			end
		end
		T.ok(guarded)
	end)

	T.test("controladores: NPC sempre gera acao aceita pelo motor (40 seeds)", function()
		for seed = 1, 40 do
			local engine = newEngine(seed)
			local controllers = npcs(seed)
			while engine:getPhase() ~= "ENDED" do
				local alive = 0
				for _, u in engine:getUnits() do
					if u.alive then
						alive += 1
					end
				end
				T.eq(Controllers.collect(engine, controllers), alive, `seed {seed} rodada {engine:getRound()}`)
				T.ok(engine:isReady())
				engine:resolve()
			end
		end
	end)
end
