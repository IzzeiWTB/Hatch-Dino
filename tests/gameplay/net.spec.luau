return function(T, Harness)
	local function setup(options)
		local sandbox = Harness.new()
		local ActionRouter = sandbox.require("ServerScriptService/Server/Net/ActionRouter")
		local Remotes = sandbox.require("ServerScriptService/Server/Net/Remotes")
		local Schema = sandbox.require("ReplicatedStorage/Shared/Modules/Schema")
		local ErrorCodes = sandbox.require("ReplicatedStorage/Shared/Constants/ErrorCodes")
		local Actions = sandbox.require("ReplicatedStorage/Shared/Constants/Actions")

		local clock = { now = 0 }
		local warnings = {}
		local loaded = true
		local remotes = Remotes.Setup(sandbox.replicatedStorage)
		local router = ActionRouter.new({
			remotes = remotes,
			isLoaded = function()
				return loaded
			end,
			clock = function()
				return clock.now
			end,
			warn = function(message)
				table.insert(warnings, message)
			end,
		})
		return {
			sandbox = sandbox,
			router = router,
			remotes = remotes,
			Schema = Schema,
			ErrorCodes = ErrorCodes,
			Actions = Actions,
			clock = clock,
			warnings = warnings,
			setLoaded = function(value)
				loaded = value
			end,
			results = function()
				return remotes.ActionResult.fired
			end,
		}
	end

	local function registerBuy(ctx, calls)
		ctx.router:Register(
			ctx.Actions.BuyItem,
			ctx.Schema.object({ itemId = ctx.Schema.id(), qty = ctx.Schema.integer(1, 99) }),
			function(player, payload)
				table.insert(calls, { player = player, payload = payload })
				return true, ctx.ErrorCodes.OK, { bought = payload.qty }
			end
		)
	end

	T.test("remotes: cria a pasta e os eventos uma unica vez", function()
		local sandbox = Harness.new()
		local Remotes = sandbox.require("ServerScriptService/Server/Net/Remotes")
		local first = Remotes.Setup(sandbox.replicatedStorage)
		local second = Remotes.Setup(sandbox.replicatedStorage)
		for _, name in { "ActionRequest", "ActionResult", "StateSnapshot", "StatePatch", "GameEvent", "BattleEvent" } do
			T.ok(first[name] ~= nil, name)
			T.eq(first[name], second[name])
			T.eq(first[name].ClassName, "RemoteEvent")
		end
		T.ok(sandbox.replicatedStorage:FindFirstChild("Remotes") ~= nil)
	end)

	T.test("router: acao valida executa e responde so ao remetente", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local alice, bob = ctx.sandbox.addPlayer(1), ctx.sandbox.addPlayer(2)
		T.eq(ctx.router:Handle(alice, "BuyItem", "req-1", { itemId = "basic_egg", qty = 2 }), "OK")
		T.eq(#calls, 1)
		T.eq(calls[1].player, alice)
		local fired = ctx.results()
		T.eq(#fired, 1)
		T.eq(fired[1].player, alice)
		T.deepEq(fired[1].args[1], { requestId = "req-1", ok = true, code = "OK", data = { bought = 2 } })
		T.eq(bob.UserId, 2)
	end)

	T.test("router: recusa acao desconhecida ou fora do tipo", function()
		local ctx = setup()
		local player = ctx.sandbox.addPlayer(1)
		T.eq(ctx.router:Handle(player, "GiveMeCoins", "r1", {}), "INVALID_ACTION")
		T.eq(ctx.router:Handle(player, 42, "r2", {}), "INVALID_ACTION")
		T.eq(ctx.router:Handle(player, nil, "r3", {}), "INVALID_ACTION")
		T.eq(ctx.results()[1].args[1].code, "INVALID_ACTION")
	end)

	T.test("router: recusa schema invalido, campo extra e tipos errados", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local bad = {
			{ itemId = "basic_egg" },
			{ itemId = "basic_egg", qty = 1, coins = 9999 },
			{ itemId = "basic_egg", qty = 1.5 },
			{ itemId = "basic_egg", qty = 0 },
			{ itemId = "basic_egg", qty = 100 },
			{ itemId = "basic_egg", qty = 0 / 0 },
			{ itemId = "basic_egg", qty = math.huge },
			{ itemId = 5, qty = 1 },
			{ itemId = "com espaco", qty = 1 },
			"texto",
			42,
			{ 1, 2, 3 },
		}
		for index, payload in bad do
			ctx.clock.now += 10 -- evita que o limite de frequencia mascare o teste
			T.eq(ctx.router:Handle(player, "BuyItem", `bad-{index}`, payload), "INVALID_PAYLOAD", `caso {index}`)
		end
		T.eq(ctx.router:Handle(player, "BuyItem", "bad-nil", nil), "INVALID_PAYLOAD")
		T.eq(#calls, 0, "o handler nunca roda com payload invalido")
	end)

	T.test("router: recusa requestId repetido sem executar de novo", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local payload = { itemId = "basic_egg", qty = 1 }
		T.eq(ctx.router:Handle(player, "BuyItem", "same-id", payload), "OK")
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "BuyItem", "same-id", payload), "DUPLICATE_REQUEST")
		T.eq(#calls, 1)
	end)

	T.test("router: o mesmo requestId vale para jogadores diferentes", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local a, b = ctx.sandbox.addPlayer(1), ctx.sandbox.addPlayer(2)
		local payload = { itemId = "basic_egg", qty = 1 }
		T.eq(ctx.router:Handle(a, "BuyItem", "id-1", payload), "OK")
		T.eq(ctx.router:Handle(b, "BuyItem", "id-1", payload), "OK")
	end)

	T.test("router: requestId fora do formato e ignorado sem resposta", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local payload = { itemId = "basic_egg", qty = 1 }
		for index, requestId in { "", string.rep("a", 37), "has space", 12, true, {} } do
			ctx.clock.now += 10
			T.eq(ctx.router:Handle(player, "BuyItem", requestId, payload), "INVALID_PAYLOAD", `caso {index}`)
		end
		T.eq(#calls, 0)
		T.eq(#ctx.results(), 0)
		T.eq(ctx.router:Handle(player, "BuyItem", string.rep("a", 36), payload), "OK")
	end)

	T.test("router: a janela de requestIds recentes descarta os mais antigos", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local payload = { itemId = "basic_egg", qty = 1 }
		for index = 1, 129 do
			ctx.clock.now += 10
			ctx.router:Handle(player, "BuyItem", `id-{index}`, payload)
		end
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "BuyItem", "id-129", payload), "DUPLICATE_REQUEST")
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "BuyItem", "id-1", payload), "OK", "o mais antigo saiu da janela")
	end)

	T.test("router: limite de frequencia por acao e recuperacao com o tempo", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local payload = { itemId = "basic_egg", qty = 1 }
		local accepted, limited = 0, 0
		for index = 1, 25 do
			local code = ctx.router:Handle(player, "BuyItem", `burst-{index}`, payload)
			if code == "OK" then
				accepted += 1
			elseif code == "RATE_LIMITED" then
				limited += 1
			end
		end
		T.eq(accepted, 10, "burst padrao")
		T.eq(limited, 15)
		T.eq(#calls, 10)
		ctx.clock.now += 1
		T.eq(ctx.router:Handle(player, "BuyItem", "later-1", payload), "OK")
	end)

	T.test("router: limite global conta todas as acoes juntas", function()
		local ctx = setup()
		local player = ctx.sandbox.addPlayer(1)
		local limited = 0
		for index = 1, 60 do
			if ctx.router:Handle(player, "Nope", `g-{index}`, {}) == "RATE_LIMITED" then
				limited += 1
			end
		end
		T.eq(limited, 20, "40 de burst global, o resto e limitado")
	end)

	T.test("router: o limite de uma acao nao afeta outra nem outro jogador", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		ctx.router:Register("UpdateSettings", ctx.Schema.object({}), function()
			return true
		end)
		local a, b = ctx.sandbox.addPlayer(1), ctx.sandbox.addPlayer(2)
		local payload = { itemId = "basic_egg", qty = 1 }
		for index = 1, 12 do
			ctx.router:Handle(a, "BuyItem", `a-{index}`, payload)
		end
		T.eq(ctx.router:Handle(a, "BuyItem", "a-more", payload), "RATE_LIMITED")
		T.eq(ctx.router:Handle(a, "UpdateSettings", "a-settings", {}), "OK")
		T.eq(ctx.router:Handle(b, "BuyItem", "b-1", payload), "OK")
	end)

	T.test("router: erro no handler vira INTERNAL_ERROR sem vazar a mensagem", function()
		local ctx = setup()
		ctx.router:Register("CollectAll", ctx.Schema.object({}), function()
			error("segredo: caminho interno C:/server/db")
		end)
		local player = ctx.sandbox.addPlayer(1)
		T.eq(ctx.router:Handle(player, "CollectAll", "boom-1", {}), "INTERNAL_ERROR")
		local result = ctx.results()[1].args[1]
		T.deepEq(result, { requestId = "boom-1", ok = false, code = "INTERNAL_ERROR" })
		T.eq(#ctx.warnings, 1)
		T.ok(string.find(ctx.warnings[1], "segredo", 1, true) ~= nil, "a mensagem real fica no log do servidor")
		-- O proximo pedido do mesmo jogador continua funcionando (a fila nao travou).
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "CollectAll", "boom-2", {}), "INTERNAL_ERROR")
	end)

	T.test("router: resultado invalido do handler tambem vira INTERNAL_ERROR", function()
		local ctx = setup()
		local returned
		ctx.router:Register("CollectAll", ctx.Schema.object({}), function()
			return table.unpack(returned)
		end)
		local player = ctx.sandbox.addPlayer(1)
		local cases = {
			{ true, "NOT_A_REAL_CODE" },
			{ "yes", "OK" },
			{ true, 5 },
			{ false },
			{ true, "OK", "not a table" },
		}
		for index, case in cases do
			returned = case
			ctx.clock.now += 10
			T.eq(ctx.router:Handle(player, "CollectAll", `inv-{index}`, {}), "INTERNAL_ERROR", `caso {index}`)
		end
		returned = { true }
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "CollectAll", "inv-ok", {}), "OK", "ok sem codigo vira OK")
	end)

	T.test("router: handler que devolve falha com codigo de regra chega ao cliente", function()
		local ctx = setup()
		ctx.router:Register("CollectAll", ctx.Schema.object({}), function()
			return false, ctx.ErrorCodes.NOTHING_TO_COLLECT
		end)
		local player = ctx.sandbox.addPlayer(1)
		T.eq(ctx.router:Handle(player, "CollectAll", "x1", {}), "NOTHING_TO_COLLECT")
		T.eq(ctx.results()[1].args[1].ok, false)
	end)

	T.test("router: dados nao carregados respondem NOT_LOADED sem executar", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		ctx.setLoaded(false)
		T.eq(ctx.router:Handle(player, "BuyItem", "nl-1", { itemId = "basic_egg", qty = 1 }), "NOT_LOADED")
		T.eq(#calls, 0)
	end)

	T.test("router: acoes do mesmo jogador rodam em fila, uma por vez", function()
		local ctx = setup()
		local order = {}
		local parked
		ctx.router:Register("CollectAll", ctx.Schema.object({}), function()
			table.insert(order, "collect:start")
			parked = coroutine.running()
			coroutine.yield()
			table.insert(order, "collect:end")
			return true
		end)
		ctx.router:Register("UpdateSettings", ctx.Schema.object({}), function()
			table.insert(order, "settings")
			return true
		end)
		local player = ctx.sandbox.addPlayer(1)
		coroutine.wrap(function()
			ctx.router:Handle(player, "CollectAll", "q-1", {})
		end)()
		T.eq(ctx.router:Handle(player, "UpdateSettings", "q-2", {}), "QUEUED")
		T.deepEq(order, { "collect:start" }, "a segunda espera a primeira terminar")
		coroutine.resume(parked)
		T.deepEq(order, { "collect:start", "collect:end", "settings" })
		T.eq(#ctx.results(), 2)
	end)

	T.test("router: quem saiu enquanto esperava na fila nao executa", function()
		local ctx = setup()
		local ran = 0
		local parked
		ctx.router:Register("CollectAll", ctx.Schema.object({}), function()
			parked = coroutine.running()
			coroutine.yield()
			return true
		end)
		ctx.router:Register("UpdateSettings", ctx.Schema.object({}), function()
			ran += 1
			return true
		end)
		local player = ctx.sandbox.addPlayer(1)
		coroutine.wrap(function()
			ctx.router:Handle(player, "CollectAll", "l-1", {})
		end)()
		ctx.router:Handle(player, "UpdateSettings", "l-2", {})
		ctx.router:PlayerRemoving(player)
		coroutine.resume(parked)
		T.eq(ran, 0)
	end)

	T.test("router: registrar acao inexistente ou repetida e erro de programacao", function()
		local ctx = setup()
		local function handler()
			return true
		end
		T.throws(function()
			ctx.router:Register("Inventada", ctx.Schema.object({}), handler)
		end, "unknown action")
		ctx.router:Register("CollectAll", ctx.Schema.object({}), handler)
		T.throws(function()
			ctx.router:Register("CollectAll", ctx.Schema.object({}), handler)
		end, "already registered")
	end)

	T.test("router: Connect liga o ActionRequest ao Handle", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		ctx.router:Connect()
		local player = ctx.sandbox.addPlayer(1)
		ctx.remotes.ActionRequest.OnServerEvent:Fire(player, "BuyItem", "wire-1", { itemId = "basic_egg", qty = 1 })
		T.eq(#calls, 1)
		ctx.remotes.ActionRequest.OnServerEvent:Fire(
			player,
			"BuyItem",
			"wire-2",
			{ itemId = "basic_egg", qty = 1, extra = 1 }
		)
		T.eq(#calls, 1)
	end)

	T.test("router: PlayerRemoving zera o estado do jogador", function()
		local ctx = setup()
		local calls = {}
		registerBuy(ctx, calls)
		local player = ctx.sandbox.addPlayer(1)
		local payload = { itemId = "basic_egg", qty = 1 }
		ctx.router:Handle(player, "BuyItem", "r-1", payload)
		ctx.router:PlayerRemoving(player)
		ctx.clock.now += 10
		T.eq(ctx.router:Handle(player, "BuyItem", "r-1", payload), "OK", "novo ciclo de vida, ids novamente livres")
	end)
end
