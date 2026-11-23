--!strict
-- Testes do FoodService: alimentacao com validador de Food, batalha bloqueia, max nivel bloqueia e insuficiencia.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Food = ctx.sandbox.require("ServerScriptService/Server/Services/FoodService")
		ctx.Economy = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Economy")
		ctx.Actions = ctx.sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
		ctx.Xp = ctx.sandbox.require("ReplicatedStorage/Shared/Modules/Xp")
		return ctx
	end

	local function createDino(ctx, player)
		local data = ctx.DataService.Get(player)
		for id in data.dinos do
			return data.dinos[id]
		end
		return nil
	end

	local function hatchEgg(ctx, player)
		local result = ctx.request(player, ctx.Actions.BuyItem, { itemId = "basic_egg", qty = 1 })
		T.eq(result.code, "OK")
		local eggId = result.data.eggIds[1]
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = eggId, slot = 1 })
		ctx.advance(30)
		ctx.request(player, ctx.Actions.HatchEgg, { eggId = eggId })
		return createDino(ctx, player)
	end

	T.test("food: alimentar uma vez consome 1 Food e soma XP", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)

		ctx.data(player).wallet.food = 10
		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 1 })
		T.eq(result.code, "OK")
		T.eq(result.data.fed, 1)
		-- food basic da 10 XP; precisa de 20 para nivel 1, entao nao sobe nivel
		T.eq(result.data.level, dino.level)
		T.eq(result.data.levelsGained, 0)
		T.eq(ctx.data(player).wallet.food, 9)
	end)

	T.test("food: sem Food suficiente recusa sem consumir", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)

		ctx.data(player).wallet.food = 0
		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 1 })
		T.eq(result.code, "INSUFFICIENT_FOOD")
		T.eq(ctx.data(player).wallet.food, 0)
	end)

	T.test("food: dino no max nivel recusa", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)
		dino.level = ctx.Economy.MaxLevel
		dino.xp = 0
		ctx.data(player).wallet.food = 10

		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 1 })
		T.eq(result.code, "MAX_LEVEL")
		T.eq(ctx.data(player).wallet.food, 10)
	end)

	T.test("food: batalha bloqueia alimentacao", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)
		ctx.data(player).wallet.food = 10

		-- Configura o gate de batalha para sempre retornar true
		ctx.Food.SetBattleGate(function()
			return true
		end)

		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 1 })
		T.eq(result.code, "IN_BATTLE")
		T.eq(ctx.data(player).wallet.food, 10)
	end)

	T.test("food: quantidade multipla consome Food proporcional", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)

		ctx.data(player).wallet.food = 5
		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 3 })
		T.eq(result.code, "OK")
		T.eq(result.data.fed, 3)
		T.eq(ctx.data(player).wallet.food, 2)
	end)

	T.test("food: para de consumir ao atingir max nivel", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dino = hatchEgg(ctx, player)
		local maxLevel = ctx.Economy.MaxLevel

		-- Coloca o dino no penultimo nivel com pouco XP para precisar de apenas 1 unidade
		dino.level = maxLevel - 1
		dino.xp = ctx.Xp.forLevel(dino.level) - 5 -- falta 5 XP
		ctx.data(player).wallet.food = 100

		local result = ctx.request(player, ctx.Actions.FeedDino, { dinoId = dino.id, foodId = "basic", quantity = 10 })
		T.eq(result.code, "OK")
		-- 1 unidade (10 XP) e suficiente para o nivel 30
		T.eq(result.data.fed, 1)
		T.eq(result.data.level, maxLevel)
		T.eq(ctx.data(player).wallet.food, 99)
	end)
end
