local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Egg = ctx.svc.EggService
		ctx.Economy = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Economy")
		return ctx
	end

	local function count(map)
		local total = 0
		for _ in map do
			total += 1
		end
		return total
	end

	local function valid(ctx, player)
		local ok, reason = ctx.PlayerData.validate(ctx.data(player))
		T.ok(ok, `invariantes: {reason}`)
	end

	T.test("loja: compra de ovo debita uma vez e entrega o ovo guardado", function()
		local ctx = setup()
		local player = ctx.join(1)
		local result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 })
		T.eq(result.code, "OK")
		T.eq(ctx.data(player).wallet.coins, 50)
		T.eq(count(ctx.data(player).eggs), 2)
		T.eq(#result.data.eggIds, 1)
		local egg = ctx.data(player).eggs[result.data.eggIds[1]]
		T.eq(egg.eggTypeId, "basic_egg")
		T.eq(egg.state, "stored")
		Support.settle()
		T.eq(ctx.stored(1).data.wallet.coins, 50, "compra pediu o save e ele foi gravado")
		T.eq(count(ctx.stored(1).data.eggs), 2)
		valid(ctx, player)
	end)

	T.test("loja: sem saldo nao entrega nada nem debita", function()
		local ctx = setup()
		local player = ctx.join(1)
		local result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "forest_egg", qty = 1 })
		T.eq(result.code, "INSUFFICIENT_COINS")
		T.eq(ctx.data(player).wallet.coins, 150)
		T.eq(count(ctx.data(player).eggs), 1)
		result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 2 })
		T.eq(result.code, "INSUFFICIENT_COINS")
		T.eq(ctx.data(player).wallet.coins, 150)
		T.eq(count(ctx.data(player).eggs), 1)
	end)

	T.test("loja: compras simultaneas nunca gastam o mesmo saldo duas vezes", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ids = {}
		for _ = 1, 3 do
			table.insert(ids, ctx.send(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 }))
		end
		Support.settle(80)
		local ok = 0
		for _, requestId in ids do
			if ctx.resultOf(requestId).ok then
				ok += 1
			else
				T.eq(ctx.resultOf(requestId).code, "INSUFFICIENT_COINS")
			end
		end
		T.eq(ok, 1, "150 Coins pagam um ovo de 100")
		T.eq(ctx.data(player).wallet.coins, 50)
		T.eq(count(ctx.data(player).eggs), 2)
	end)

	T.test("loja: requestId repetido nao compra de novo", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		ctx.remote("ActionRequest").OnServerEvent:Fire(player, "BuyItem", "same-id", { itemId = "basic_egg", qty = 1 })
		Support.settle()
		ctx.remote("ActionRequest").OnServerEvent:Fire(player, "BuyItem", "same-id", { itemId = "basic_egg", qty = 1 })
		Support.settle()
		T.eq(ctx.data(player).wallet.coins, 900)
	end)

	T.test("loja: quantidade multipla, item desconhecido e payload invalido", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 1000
		local result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 3 })
		T.eq(result.code, "OK")
		T.eq(#result.data.eggIds, 3)
		T.eq(ctx.data(player).wallet.coins, 700)
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "dragao_de_ouro", qty = 1 }).code, "NOT_FOR_SALE")
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 0 }).code, "INVALID_PAYLOAD")
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 100 }).code, "INVALID_PAYLOAD")
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1.5 }).code, "INVALID_PAYLOAD")
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = -1 }).code, "INVALID_PAYLOAD")
		T.eq(
			ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1, price = 0 }).code,
			"INVALID_PAYLOAD"
		)
		T.eq(ctx.data(player).wallet.coins, 700)
		valid(ctx, player)
	end)

	T.test("loja: ovos acima de MaxStoredEggs sao recusados sem debitar", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 100000
		for _ = 1, ctx.Economy.MaxStoredEggs - 2 do
			ctx.Egg.Create(player, "basic_egg")
		end
		T.eq(count(ctx.data(player).eggs), ctx.Economy.MaxStoredEggs - 1)
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 2 }).code, "INVENTORY_FULL")
		T.eq(ctx.data(player).wallet.coins, 100000)
		T.eq(count(ctx.data(player).eggs), ctx.Economy.MaxStoredEggs - 1)
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 }).code, "OK")
		T.eq(count(ctx.data(player).eggs), ctx.Economy.MaxStoredEggs)
		valid(ctx, player)
	end)

	T.test("loja: Food custa Coins e soma ao saldo de Food", function()
		local ctx = setup()
		local player = ctx.join(1)
		local result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic", qty = 4 })
		T.eq(result.code, "OK")
		T.eq(ctx.data(player).wallet.coins, 130)
		T.eq(ctx.data(player).wallet.food, 4)
		T.eq(ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic", qty = 99 }).code, "INSUFFICIENT_COINS")
		T.eq(ctx.data(player).wallet.food, 4)
	end)

	T.test("loja: o ovo comprado segue o fluxo ate virar dinossauro", function()
		local ctx = setup()
		local player = ctx.join(1)
		local bought = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 })
		local eggId = bought.data.eggIds[1]
		T.eq(ctx.request(player, ctx.Actions.StartIncubation, { eggId = eggId, slot = 1 }).code, "OK")
		ctx.advance(30)
		T.eq(ctx.request(player, ctx.Actions.HatchEgg, { eggId = eggId }).code, "OK")
		valid(ctx, player)
	end)
end
