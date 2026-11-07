local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function fakePlayer(id)
		return { UserId = id, Name = `P{id}` }
	end

	local function newRouter()
		local sandbox = Harness.new()
		local ActionRouter = sandbox.require("ServerScriptService/Server/Net/ActionRouter")
		local Remotes = sandbox.require("ServerScriptService/Server/Net/Remotes")
		local Schema = sandbox.require("ReplicatedStorage/Shared/Modules/Schema")
		local remotes = Remotes.Setup(sandbox.replicatedStorage)
		local router = ActionRouter.new({
			remotes = remotes,
			isLoaded = function()
				return true
			end,
			rateLimiter = {
				Allow = function()
					return true
				end,
				Clear = function() end,
			},
			warn = function() end,
		})
		return router, Schema
	end

	T.test("idle: sem acao em andamento o jogador esta ocioso", function()
		local router = newRouter()
		local player = fakePlayer(1)
		T.eq(router:IsIdle(player), true)
		T.eq(router:WaitIdle(player), true)
	end)

	T.test("idle: com handler cedendo o jogador nao esta ocioso ate terminar", function()
		local router, Schema = newRouter()
		local gate = { open = false }
		router:Register("BuyItem", Schema.object({}), function()
			while not gate.open do
				task.wait()
			end
			return true
		end)
		local player = fakePlayer(1)
		task.spawn(function()
			router:Handle(player, "BuyItem", "r-1", {})
		end)
		task.wait()
		T.eq(router:IsIdle(player), false)
		T.eq(router:IsIdle(fakePlayer(2)), true, "outro jogador nao e afetado")

		local waited = nil
		task.spawn(function()
			waited = router:WaitIdle(player)
		end)
		task.wait()
		T.eq(waited, nil, "ainda esperando")
		gate.open = true
		task.wait()
		task.wait()
		T.eq(waited, true)
		T.eq(router:IsIdle(player), true)
	end)

	T.test("idle: WaitIdle respeita o timeout", function()
		local router, Schema = newRouter()
		router:Register("BuyItem", Schema.object({}), function()
			task.wait(1)
			return true
		end)
		local player = fakePlayer(1)
		task.spawn(function()
			router:Handle(player, "BuyItem", "r-1", {})
		end)
		task.wait()
		T.eq(router:WaitIdle(player, 0.05), false)
	end)

	T.test("idle: continua achando a acao em andamento depois de PlayerRemoving", function()
		local router, Schema = newRouter()
		local gate = { open = false }
		router:Register("BuyItem", Schema.object({}), function()
			while not gate.open do
				task.wait()
			end
			return true
		end)
		local player = fakePlayer(1)
		task.spawn(function()
			router:Handle(player, "BuyItem", "r-1", {})
		end)
		task.wait()
		router:PlayerRemoving(player)
		T.eq(router:IsIdle(player), false)
		task.spawn(function()
			task.wait()
			gate.open = true
		end)
		T.eq(router:WaitIdle(player, 5), true)
		T.eq(router:IsIdle(player), true)
	end)

	-- Handler que cede e usa a referencia de `data` guardada antes: a mudanca nao pode se perder.
	local function installSlowHandler(ctx)
		local Schema = ctx.sandbox.require("ReplicatedStorage/Shared/Modules/Schema")
		local router = ctx.ActionRouter.Default()
		router._registered[ctx.Actions.BuyItem] = nil
		router:Register(ctx.Actions.BuyItem, Schema.object({}), function(player)
			local data = ctx.DataService.Get(player)
			for _ = 1, 5 do
				task.wait()
			end
			data.wallet.coins += 500
			return true
		end)
	end

	T.test("idle: o save final da saida espera a acao em andamento", function()
		local ctx = Support.new(Harness)
		installSlowHandler(ctx)
		local player = ctx.join(1)
		local before = ctx.data(player).wallet.coins
		ctx.send(player, ctx.Actions.BuyItem, {})
		task.wait()
		ctx.leaveNoWait(player)
		Support.settle()
		T.eq(ctx.stored(1).data.wallet.coins, before + 500, "a mudanca feita depois do yield foi salva")
		T.eq(ctx.stored(1).session, nil, "lock liberado")
	end)

	T.test("idle: BindToClose tambem espera a acao em andamento", function()
		local ctx = Support.new(Harness)
		installSlowHandler(ctx)
		local player = ctx.join(1)
		local before = ctx.data(player).wallet.coins
		ctx.send(player, ctx.Actions.BuyItem, {})
		task.wait()
		ctx.DataService.SaveAllAndRelease()
		T.eq(ctx.stored(1).data.wallet.coins, before + 500)
	end)
end
