local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup(options)
		local backend = Harness.newDataStoreBackend()
		local ctx = Support.new(Harness, { backend = backend, overrides = options })
		ctx.backend = backend
		ctx.Economy = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Economy")
		return ctx
	end

	local function buy(ctx, player)
		return ctx.send(player, ctx.Actions.BuyItem, { itemId = "basic", qty = 1 })
	end

	T.test("save: o intervalo vem de Config/Economy", function()
		local ctx = setup()
		T.eq(ctx.Economy.SaveRequestInterval, 15)
	end)

	T.test("save: 20 compras geram no maximo 2 escritas e a ultima e gravada", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		Support.settle()
		local writes = ctx.backend.writes
		for _ = 1, 20 do
			buy(ctx, player)
		end
		Support.settle(80)
		ctx.advance(15)
		ctx.runDelayed()
		T.ok(ctx.backend.writes - writes <= 2, `escritas: {ctx.backend.writes - writes}`)
		T.eq(ctx.data(player).wallet.coins, 1000 - 20 * 5)
		T.eq(ctx.stored(1).data.wallet.coins, 1000 - 20 * 5, "o ultimo pedido foi gravado")
		T.eq(ctx.stored(1).data.wallet.food, 20)
	end)

	T.test("save: primeiro pedido grava na hora, o seguinte espera o fim do intervalo", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		ctx.DataService.RequestSave(player)
		Support.settle()
		local writes = ctx.backend.writes
		ctx.DataService.RequestSave(player)
		ctx.DataService.RequestSave(player)
		Support.settle()
		T.eq(ctx.backend.writes, writes, "dentro do intervalo nao escreve")
		T.eq(#ctx.delayed >= 1, true, "ficou agendado")
		local longest = 0
		for _, entry in ctx.delayed do
			longest = math.max(longest, entry.seconds)
		end
		T.eq(longest, 15)
		ctx.advance(15)
		ctx.runDelayed()
		T.eq(ctx.backend.writes, writes + 1, "um unico save agrupado")
		-- Passado o intervalo, um novo pedido grava na hora.
		ctx.advance(20)
		ctx.DataService.RequestSave(player)
		Support.settle()
		T.eq(ctx.backend.writes, writes + 2)
	end)

	T.test("save: a resposta nao espera o DataStore, mesmo instavel", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		ctx.backend.failures.UpdateAsync = 1000
		local requestId = buy(ctx, player)
		local ticks = 0
		while ctx.resultOf(requestId) == nil and ticks < 50 do
			task.wait()
			ticks += 1
		end
		T.ok(ctx.resultOf(requestId) ~= nil, "respondeu")
		T.ok(ticks <= 2, `demorou {ticks} ticks`)
		T.eq(ctx.resultOf(requestId).code, "OK")
		ctx.backend.failures.UpdateAsync = 0
	end)

	T.test("save: RequestSave nunca cede", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.backend.failures.UpdateAsync = 1000
		local finished = false
		task.spawn(function()
			ctx.DataService.RequestSave(player)
			finished = true
		end)
		T.eq(finished, true, "voltou antes de qualquer espera")
		ctx.backend.failures.UpdateAsync = 0
		Support.settle()
	end)

	T.test("save: nada roda depois da saida e sair antes do intervalo grava pelo save final", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		ctx.DataService.RequestSave(player)
		Support.settle()
		buy(ctx, player)
		buy(ctx, player)
		Support.settle()
		ctx.leave(player)
		T.eq(ctx.stored(1).data.wallet.coins, 990, "o save final pegou as compras")
		T.eq(ctx.stored(1).session, nil)
		local writes = ctx.backend.writes
		ctx.advance(30)
		ctx.runDelayed()
		T.eq(ctx.backend.writes, writes, "o save agendado nao rodou depois da saida")
		T.eq(ctx.stored(1).session, nil, "nem refez o lock")
		ctx.DataService.RequestSave(player)
		Support.settle()
		T.eq(ctx.backend.writes, writes, "pedido de quem ja saiu e ignorado")
	end)

	T.test("save: o save agendado nao atrapalha o BindToClose", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		ctx.DataService.RequestSave(player)
		Support.settle()
		buy(ctx, player)
		Support.settle()
		ctx.DataService.SaveAllAndRelease()
		T.eq(ctx.stored(1).data.wallet.coins, 995)
		T.eq(ctx.stored(1).session, nil)
		local writes = ctx.backend.writes
		ctx.advance(30)
		ctx.runDelayed()
		T.eq(ctx.backend.writes, writes)
	end)

	T.test("save: eclosao e compra de ninho usam RequestSave (sem escrita por acao)", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 100000
		Support.settle()
		local writes = ctx.backend.writes
		for _ = 1, 4 do
			ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 })
		end
		ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_3" })
		ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_4" })
		Support.settle()
		T.ok(ctx.backend.writes - writes <= 1, `escritas: {ctx.backend.writes - writes}`)
		ctx.advance(15)
		ctx.runDelayed()
		T.eq(ctx.stored(1).data.island.nests.nest_4.unlocked, true)
	end)
end
