local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function valid(ctx, player, label)
		local ok, reason = ctx.PlayerData.validate(ctx.data(player))
		T.ok(ok, `invariantes depois de {label}: {reason}`)
	end

	T.test("fluxo: ilha, incubar, chocar, ninho, Coins, coletar, sair, voltar e recompensa offline", function()
		local ctx = Support.new(Harness)
		local player = ctx.join(1)
		T.ok(ctx.svc.IslandService.GetIsland(player) ~= nil, "recebe a ilha")
		local eggId = next(ctx.data(player).eggs)

		T.eq(ctx.request(player, ctx.Actions.StartIncubation, { eggId = eggId, slot = 1 }).code, "OK")
		valid(ctx, player, "incubar")
		ctx.advance(30)
		local hatched = ctx.request(player, ctx.Actions.HatchEgg, { eggId = eggId })
		T.eq(hatched.code, "OK")
		valid(ctx, player, "chocar")
		local dinoId = hatched.data.dinoId
		T.ok(ctx.data(player).dinos[dinoId] ~= nil, "no inventario")

		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" }).code, "OK")
		valid(ctx, player, "colocar no ninho")
		local rate = ctx.svc.ProductionService.RateFor(player, "nest_1")
		T.ok(rate >= 1)
		ctx.advance(120)
		local collected = ctx.request(player, ctx.Actions.CollectNest, { nestId = "nest_1" })
		T.eq(collected.code, "OK")
		T.eq(collected.data.coins, math.floor(rate * 120))
		valid(ctx, player, "coletar")
		local coinsBefore = ctx.data(player).wallet.coins
		ctx.advance(600)

		ctx.leave(player)
		ctx.advance(2000)
		local back = ctx.join(1)
		T.eq(ctx.data(back).dinos[dinoId].nestId, "nest_1", "tudo como deixou")
		T.eq(ctx.data(back).stats.eggsHatched, 1)
		T.eq(ctx.data(back).wallet.coins, coinsBefore + math.floor(rate * 600) + math.floor(rate * 0.5 * 2000))
		ctx.snapshot(back)
		local events = ctx.events(back, "offlineReward")
		T.eq(#events, 1)
		T.eq(events[1].payload.seconds, 2000)
		valid(ctx, back, "voltar")
	end)

	T.test("fluxo: sequencia aleatoria de acoes mantem as invariantes da secao 6", function()
		local ctx = Support.new(Harness)
		local g = ctx.sandbox.environment
		local random = g.Random.new(99)
		local alice, bob = ctx.join(1), ctx.join(2)
		local players = { alice, bob }
		ctx.data(alice).wallet.coins = 1e6
		ctx.data(bob).wallet.coins = 1e6
		local actions = {
			function(_player)
				return ctx.Actions.BuyItem, { itemId = "basic_egg", qty = random:NextInteger(1, 3) }
			end,
			function(player)
				local ids = {}
				for id in ctx.data(player).eggs do
					table.insert(ids, id)
				end
				table.sort(ids)
				local id = ids[random:NextInteger(1, math.max(1, #ids))] or "none"
				return ctx.Actions.StartIncubation, { eggId = id, slot = random:NextInteger(1, 2) }
			end,
			function(player)
				local ids = {}
				for id in ctx.data(player).eggs do
					table.insert(ids, id)
				end
				table.sort(ids)
				local id = ids[random:NextInteger(1, math.max(1, #ids))] or "none"
				return ctx.Actions.HatchEgg, { eggId = id }
			end,
			function(player)
				local ids = {}
				for id in ctx.data(player).dinos do
					table.insert(ids, id)
				end
				table.sort(ids)
				local id = ids[random:NextInteger(1, math.max(1, #ids))] or "none"
				return ctx.Actions.AssignNest, { dinoId = id, nestId = `nest_{random:NextInteger(1, 6)}` }
			end,
			function(_player)
				return ctx.Actions.UnassignNest, { nestId = `nest_{random:NextInteger(1, 6)}` }
			end,
			function(_player)
				return ctx.Actions.UnlockNest, { nestId = `nest_{random:NextInteger(1, 6)}` }
			end,
			function(_player)
				return ctx.Actions.CollectNest, { nestId = `nest_{random:NextInteger(1, 6)}` }
			end,
			function(_player)
				return ctx.Actions.CollectAll, {}
			end,
			function(player)
				local ids = {}
				for id in ctx.data(player).dinos do
					table.insert(ids, id)
				end
				table.sort(ids)
				local team = {}
				for _ = 1, random:NextInteger(0, 3) do
					table.insert(team, ids[random:NextInteger(1, math.max(1, #ids))] or "none")
				end
				return ctx.Actions.SetTeam, { dinoIds = team }
			end,
		}
		for step = 1, 300 do
			local player = players[random:NextInteger(1, 2)]
			local action, payload = actions[random:NextInteger(1, #actions)](player)
			local result = ctx.request(player, action, payload)
			T.ok(result ~= nil, "sem resposta")
			T.ok(result.code ~= "INTERNAL_ERROR", `erro interno em {action} no passo {step}`)
			if step % 7 == 0 then
				ctx.advance(random:NextInteger(1, 90))
			end
			valid(ctx, alice, `passo {step} ({action})`)
			valid(ctx, bob, `passo {step} ({action})`)
		end
		-- Nenhum dinossauro esta em dois ninhos.
		for _, player in players do
			local seen = {}
			for _, nest in ctx.data(player).island.nests do
				if nest.dinoId then
					T.no(seen[nest.dinoId], "dinossauro em dois ninhos")
					seen[nest.dinoId] = true
				end
			end
		end
	end)
end
