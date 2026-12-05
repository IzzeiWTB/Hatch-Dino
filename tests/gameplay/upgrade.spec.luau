--!strict
-- Testes do UpgradeService: compra de niveis, validacao de saldo, max nivel e troca de taxa de producao.

local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.UpgradeService = ctx.sandbox.require("ServerScriptService/Server/Services/UpgradeService")
		ctx.Economy = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Economy")
		ctx.Upgrades = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Upgrades")
		ctx.Actions = ctx.sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
		ctx.Island = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Island")
		return ctx
	end

	T.test("upgrade: compra producao nivel 1 aumenta taxa", function()
		local ctx = setup()
		local player = ctx.join(1)

		-- Garante saldo suficiente
		ctx.data(player).wallet.coins = 500

		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "production" })
		T.eq(result.code, "OK")
		T.eq(result.data.upgradeId, "production")
		T.eq(result.data.newLevel, 1)
		T.eq(ctx.data(player).upgrades.production, 1)
	end)

	T.test("upgrade: saldo insuficiente recusa", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 0

		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "production" })
		T.eq(result.code, "INSUFFICIENT_COINS")
		T.eq(ctx.data(player).upgrades.production, nil)
	end)

	T.test("upgrade: id inexistente recusa", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 9999

		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "nonexistent" })
		T.eq(result.code, "NOT_FOUND")
	end)

	T.test("upgrade: no max nivel recusa", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 99999
		-- Level max
		local def = ctx.Upgrades.ById.production
		local maxLevel = def.maxLevel
		ctx.data(player).upgrades.production = maxLevel

		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "production" })
		T.eq(result.code, "UPGRADE_MAXED")
	end)

	T.test("upgrade: niveis sobem ate o maximo", function()
		local ctx = setup()
		local player = ctx.join(1)
		local def = ctx.Upgrades.ById.production
		local maxLevel = def.maxLevel

		-- Compra todos os niveis
		for level = 1, maxLevel do
			local cost = ctx.Upgrades.costForNext("production", level - 1)
			T.ok(cost ~= nil and cost > 0, "custo do proximo nivel e positivo")
			ctx.data(player).wallet.coins = 1e9
			local before = ctx.data(player).wallet.coins
			local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "production" })
			T.eq(result.code, "OK")
			T.eq(result.data.newLevel, level)
			T.eq(ctx.data(player).upgrades.production, level)
			T.eq(before - ctx.data(player).wallet.coins, cost, "o preco foi descontado uma vez")
		end

		-- Tenta comprar alem do max
		ctx.data(player).wallet.coins = math.huge
		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "production" })
		T.eq(result.code, "UPGRADE_MAXED")
	end)

	T.test("upgrade: compra incubador aumenta vagas", function()
		local ctx = setup()
		local player = ctx.join(1)

		ctx.data(player).wallet.coins = 9999
		ctx.data(player).island.incubatorSlots = ctx.Island.StartingIncubatorSlots

		local result = ctx.request(player, ctx.Actions.BuyUpgrade, { upgradeId = "incubator" })
		T.eq(result.code, "OK")
		T.eq(result.data.newLevel, 1)
		T.eq(ctx.data(player).upgrades.incubator, 1)
		T.eq(ctx.data(player).island.incubatorSlots, ctx.Island.StartingIncubatorSlots + 1)
	end)
end
