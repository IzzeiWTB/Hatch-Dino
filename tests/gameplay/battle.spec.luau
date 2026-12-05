-- Regressao do fluxo de batalha pelo ActionRouter de verdade.
--
-- Cobre o contrato de docs/ARCHITECTURE.md secao 7 e docs/GDD.md secao 10:
--   * as acoes de batalha existem no router (o modulo precisa morar em Server/Services);
--   * a batalha e por turnos: a rodada espera o jogador agir com cada unidade viva;
--   * a batalha fecha, paga a recompensa e libera o jogador para outra;
--   * sem acao do jogador, o prazo do motor fecha a rodada;
--   * durante a luta, mudar o time e alimentar dino sao recusados com IN_BATTLE.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Dino = ctx.svc.DinoService
		ctx.Economy = ctx.svc.EconomyService
		ctx.Battle = ctx.svc.BattleService
		ctx.Skills = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Skills")
		return ctx
	end

	-- Dino forte: a luta precisa terminar com vitoria para a recompensa ser paga.
	-- O nivel fica abaixo de Economy.MaxLevel para o XP acumular (no maximo, o XP e descartado).
	local function strongDino(ctx, player, speciesId, level)
		local record = ctx.Dino.Create(player, speciesId)
		record.level = level or 25
		return record
	end

	local function firstAliveEnemy(view)
		for _, enemy in view.enemy do
			if enemy.alive then
				return enemy
			end
		end
		return nil
	end

	-- Skill sem recarga: o basic sempre esta livre, mas o especial pode estar em cooldown.
	local function pickSkill(unit)
		local cooldowns = unit.cooldowns or {}
		for _, skillId in unit.skillIds do
			if (cooldowns[skillId] or 0) <= 0 then
				return skillId
			end
		end
		return nil
	end

	local function startBattle(ctx, player, npcId, dinoIds)
		return ctx.request(player, ctx.Actions.StartBattle, {
			requestId = "start-battle",
			npcId = npcId,
			dinoIds = dinoIds,
		})
	end

	-- Age com a primeira unidade viva que ainda nao agiu; devolve a view nova.
	local function actOnce(ctx, player, battleRequestId, view)
		local unit = nil
		for _, candidate in view.own do
			if candidate.alive and not candidate.hasActed then
				unit = candidate
				break
			end
		end
		if unit == nil then
			return nil
		end
		local target = firstAliveEnemy(view)
		if target == nil then
			return nil
		end
		local skill = pickSkill(unit)
		if skill == nil then
			return nil
		end
		return ctx.request(player, ctx.Actions.BattleAction, {
			requestId = battleRequestId,
			unitId = unit.unitId,
			actionId = skill,
			targetId = target.unitId,
			turnNumber = view.round,
		})
	end

	T.test("batalha: StartBattle responde com a view e empurra o remote BattleStart", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = strongDino(ctx, player, "mossling")
		local result = startBattle(ctx, player, "rookie_ranger", { dino.id })
		T.ok(result ~= nil, "o ActionResult volta")
		T.eq(result.ok, true, `StartBattle nao pode falhar: {result.code}`)
		T.eq(result.code, "OK")
		T.ok(result.data ~= nil)
		T.ok(result.data.battleView ~= nil, "a view volta no ActionResult")
		T.eq(result.data.battleView.round, 1)
		T.eq(#result.data.battleView.own, 1)
		T.eq(#result.data.battleView.enemy, 2)
		T.ok(result.data.battleRequestId ~= nil, "o cliente usa esse id nas acoes do turno")

		local pushed = ctx.remote("BattleStart").fired
		T.eq(#pushed, 1)
		T.eq(pushed[1].player, player)
		T.eq(pushed[1].args[1].battleId, result.data.battleId)
		T.ok(pushed[1].args[1].view ~= nil, "o remote BattleStart leva a view")
	end)

	T.test("batalha: a rodada espera o jogador agir com todas as unidades vivas", function()
		local ctx = setup()
		local player = ctx.join(1)
		local first = strongDino(ctx, player, "mossling")
		local second = strongDino(ctx, player, "mossling")
		local start = startBattle(ctx, player, "rookie_ranger", { first.id, second.id })
		T.eq(start.ok, true)
		local battleRequestId = start.data.battleRequestId
		local view = start.data.battleView

		-- Primeira unidade: a rodada continua aberta (a segunda ainda nao agiu).
		local target = firstAliveEnemy(view)
		local one = ctx.request(player, ctx.Actions.BattleAction, {
			requestId = battleRequestId,
			unitId = view.own[1].unitId,
			actionId = pickSkill(view.own[1]),
			targetId = target.unitId,
			turnNumber = view.round,
		})
		T.eq(one.ok, true, `acao da primeira unidade: {one.code}`)
		T.eq(one.data.result, nil, "a batalha nao termina na primeira acao")
		T.eq(one.data.battleView.round, 1, "a rodada continua aberta")
		T.eq(one.data.battleView.own[1].hasActed, true)
		T.eq(one.data.battleView.own[2].hasActed, false)
		T.eq(#ctx.remote("BattleEvent").fired, 0, "nenhum evento com a rodada aberta")

		-- Segunda unidade: agora a rodada fecha e os eventos chegam no remote.
		local openView = one.data.battleView
		local target2 = firstAliveEnemy(openView)
		local two = ctx.request(player, ctx.Actions.BattleAction, {
			requestId = battleRequestId,
			unitId = openView.own[2].unitId,
			actionId = pickSkill(openView.own[2]),
			targetId = target2.unitId,
			turnNumber = openView.round,
		})
		T.eq(two.ok, true, `acao da segunda unidade: {two.code}`)
		T.eq(two.data.result, nil)
		T.eq(two.data.battleView.round, 2, "a proxima rodada comeca")
		local events = ctx.remote("BattleEvent").fired
		T.eq(#events, 1)
		T.ok(#events[1].args[1].events > 0, "a rodada resolvida gera eventos")
		T.ok(events[1].args[1].view ~= nil, "o evento leva a view para o cliente redesenhar")
		T.eq(events[1].args[1].battleId, start.data.battleId)
	end)

	T.test("batalha: a luta termina, paga a recompensa e libera o jogador", function()
		local ctx = setup()
		local player = ctx.join(1)
		local a = strongDino(ctx, player, "mossling")
		local b = strongDino(ctx, player, "pebbletop")
		local c = strongDino(ctx, player, "mossling")
		local coinsBefore = ctx.data(player).wallet.coins
		local foodBefore = ctx.data(player).wallet.food
		local start = startBattle(ctx, player, "rookie_ranger", { a.id, b.id, c.id })
		T.eq(start.ok, true)
		local battleRequestId = start.data.battleRequestId
		local view = start.data.battleView
		local result = nil
		for _ = 1, 200 do
			local res = actOnce(ctx, player, battleRequestId, view)
			if res == nil then
				break
			end
			T.eq(res.ok, true, `acao do turno: {res.code}`)
			view = res.data.battleView
			if res.data.result ~= nil then
				result = res.data.result
				break
			end
		end
		T.ok(result ~= nil, "a batalha termina")
		if result == nil then
			return
		end
		T.eq(result.winnerSide, "A")
		T.eq(result.battleId, start.data.battleId)
		T.eq(ctx.data(player).wallet.coins, coinsBefore + 60, "rookie_ranger paga 60 Coins")
		T.eq(ctx.data(player).wallet.food, foodBefore + 3, "rookie_ranger paga 3 Food")
		T.ok(ctx.data(player).dinos[a.id].xp > 0, "os dinos participantes recebem XP")

		-- Com a batalha encerrada, o jogador pode comecar outra.
		local again = startBattle(ctx, player, "rookie_ranger", { a.id })
		T.eq(again.ok, true, `segunda batalha: {again.code}`)
	end)

	T.test("batalha: a derrota registra a concessao (a validacao nao pode recusar)", function()
		local ctx = setup()
		local player = ctx.join(1)
		-- Dino fraco contra dois inimigos: o jogador perde sem derrotar ninguem.
		local dino = ctx.Dino.Create(player, "mossling")
		dino.level = 1
		local coinsBefore = ctx.data(player).wallet.coins
		local start = startBattle(ctx, player, "rookie_ranger", { dino.id })
		T.eq(start.ok, true)
		local battleRequestId = start.data.battleRequestId
		local view = start.data.battleView
		local result = nil
		for _ = 1, 200 do
			local res = actOnce(ctx, player, battleRequestId, view)
			if res == nil then
				break
			end
			T.eq(res.ok, true, `acao do turno: {res.code}`)
			view = res.data.battleView
			if res.data.result ~= nil then
				result = res.data.result
				break
			end
		end
		T.ok(result ~= nil, "a batalha termina")
		if result == nil then
			return
		end
		T.eq(result.winnerSide, "B", "o dino fraco perde")
		T.eq(ctx.data(player).wallet.coins, coinsBefore, "a derrota nao paga Coins")
		-- A concessao precisa ser aceita: com o mapa de XP zerado, a validacao recusava o
		-- grant inteiro e o jogador perdia a recompensa em silencio.
		T.eq(ctx.Economy.HasGrant(player, `battle:{result.battleId}`), true, "a concessao foi registrada")
	end)

	T.test("batalha: sem acao do jogador o prazo do motor fecha a rodada", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = strongDino(ctx, player, "mossling")
		local start = startBattle(ctx, player, "rookie_ranger", { dino.id })
		T.eq(start.ok, true)
		T.eq(#ctx.remote("BattleEvent").fired, 0, "a rodada espera o jogador")

		-- O prazo agendado dispara: o motor preenche a acao e a rodada fecha sozinha.
		ctx.runDelayed()
		local events = ctx.remote("BattleEvent").fired
		T.eq(#events, 1)
		T.ok(#events[1].args[1].events > 0, "o prazo resolve a rodada")
		T.ok(events[1].args[1].view ~= nil)
	end)

	T.test("batalha: durante a luta o time e a alimentacao ficam travados", function()
		local ctx = setup()
		local player = ctx.join(1)
		local a = strongDino(ctx, player, "mossling")
		local b = strongDino(ctx, player, "mossling")
		local start = startBattle(ctx, player, "rookie_ranger", { a.id, b.id })
		T.eq(start.ok, true)

		local team = ctx.request(player, ctx.Actions.SetTeam, { dinoIds = { b.id } })
		T.eq(team.ok, false)
		T.eq(team.code, "IN_BATTLE")

		local feed = ctx.request(player, ctx.Actions.FeedDino, { dinoId = a.id, foodId = "basic", quantity = 1 })
		T.eq(feed.ok, false)
		T.eq(feed.code, "IN_BATTLE")
	end)
end
