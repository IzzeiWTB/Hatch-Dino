return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	-- Monta Net com remotes falsos e um agendador manual (nenhum teste espera tempo real).
	local function setup(options)
		local sandbox = Harness.new()
		local Net = sandbox.require(`{CLIENT}/Core/Net`)

		local fired = {}
		local actionRequest = {
			FireServer = function(_, action, requestId, payload)
				if options and options.sendFails then
					error("remote indisponivel")
				end
				table.insert(fired, { action = action, requestId = requestId, payload = payload })
			end,
		}
		local actionResult = { OnClientEvent = Harness.newSignal() }

		local timers = {}
		local function schedule(seconds, fn)
			local timer = { seconds = seconds, fn = fn, cancelled = false }
			table.insert(timers, timer)
			return function()
				timer.cancelled = true
			end
		end
		local function elapse()
			for _, timer in timers do
				if not timer.cancelled then
					timer.cancelled = true
					timer.fn()
				end
			end
		end

		local net = Net.new({
			actionRequest = actionRequest,
			actionResult = actionResult,
			schedule = schedule,
			timeout = 10,
		})
		return net, fired, actionResult, timers, elapse, Net
	end

	T.test("net: cada pedido recebe um requestId unico e envia action, id e payload", function()
		local net, fired = setup()
		local first = net:Request("BuyItem", { itemId = "a", qty = 1 })
		local second = net:Request("BuyItem", { itemId = "a", qty = 1 })
		T.ok(first ~= second)
		T.eq(#fired, 2)
		T.eq(fired[1].action, "BuyItem")
		T.eq(fired[1].requestId, first)
		T.eq(fired[1].payload.itemId, "a")
	end)

	T.test("net: sem payload envia tabela vazia", function()
		local net, fired = setup()
		net:Request("CollectAll")
		T.deepEq(fired[1].payload, {})
	end)

	T.test("net: ActionResult resolve o pedido certo por requestId", function()
		local net, _, actionResult = setup()
		local results = {}
		local idA = net:Request("BuyItem", {}, function(r)
			results.a = r
		end)
		local idB = net:Request("CollectAll", {}, function(r)
			results.b = r
		end)
		actionResult.OnClientEvent:Fire({ requestId = idB, ok = true, code = "OK", data = { coins = 5 } })
		T.eq(results.a, nil)
		T.eq(results.b.ok, true)
		T.eq(results.b.code, "OK")
		T.eq(results.b.data.coins, 5)
		actionResult.OnClientEvent:Fire({ requestId = idA, ok = false, code = "INSUFFICIENT_COINS" })
		T.eq(results.a.ok, false)
		T.eq(results.a.code, "INSUFFICIENT_COINS")
	end)

	T.test("net: callback roda uma vez; resposta repetida e ignorada", function()
		local net, _, actionResult = setup()
		local calls = 0
		local id = net:Request("BuyItem", {}, function()
			calls += 1
		end)
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		T.eq(calls, 1)
	end)

	T.test("net: resposta com requestId desconhecido ou formato invalido e ignorada", function()
		local net, _, actionResult = setup()
		local calls = 0
		net:Request("BuyItem", {}, function()
			calls += 1
		end)
		actionResult.OnClientEvent:Fire({ requestId = "outro", ok = true, code = "OK" })
		actionResult.OnClientEvent:Fire("lixo")
		actionResult.OnClientEvent:Fire({ ok = true })
		T.eq(calls, 0)
		T.eq(net:IsBusy("BuyItem"), true)
	end)

	T.test("net: timeout termina o pedido com CLIENT_TIMEOUT e libera o estado ocupado", function()
		local net, _, _, timers, elapse, Net = setup()
		local result
		net:Request("HatchEgg", {}, function(r)
			result = r
		end)
		T.eq(timers[1].seconds, 10)
		T.eq(net:IsBusy("HatchEgg"), true)
		elapse()
		T.eq(result.ok, false)
		T.eq(result.code, Net.TIMEOUT_CODE)
		T.eq(net:IsBusy("HatchEgg"), false)
		T.eq(net:IsBusy(), false)
	end)

	T.test("net: resposta tardia depois do timeout nao chama o callback de novo", function()
		local net, _, actionResult, _, elapse = setup()
		local calls = 0
		local id = net:Request("HatchEgg", {}, function()
			calls += 1
		end)
		elapse()
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		T.eq(calls, 1)
	end)

	T.test("net: resposta cancela o temporizador de timeout", function()
		local net, _, actionResult, timers = setup()
		local id = net:Request("BuyItem", {})
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		T.eq(timers[1].cancelled, true)
	end)

	T.test("net: IsBusy conta pedidos simultaneos da mesma acao", function()
		local net, _, actionResult = setup()
		local first = net:Request("BuyItem", {})
		local second = net:Request("BuyItem", {})
		T.eq(net:IsBusy("BuyItem"), true)
		actionResult.OnClientEvent:Fire({ requestId = first, ok = true, code = "OK" })
		T.eq(net:IsBusy("BuyItem"), true)
		actionResult.OnClientEvent:Fire({ requestId = second, ok = true, code = "OK" })
		T.eq(net:IsBusy("BuyItem"), false)
		T.eq(net:IsBusy("OutraAcao"), false)
	end)

	T.test("net: falha ao enviar termina com CLIENT_SEND_FAILED sem travar", function()
		local net, _, _, _, _, Net = setup({ sendFails = true })
		local result
		net:Request("BuyItem", {}, function(r)
			result = r
		end)
		T.eq(result.ok, false)
		T.eq(result.code, Net.SEND_FAILED_CODE)
		T.eq(net:IsBusy(), false)
	end)

	T.test("net: Completed dispara com a acao e o resultado, inclusive no timeout", function()
		local net, _, actionResult, _, elapse = setup()
		local seen = {}
		net.Completed:Connect(function(action, result)
			table.insert(seen, `{action}:{result.code}`)
		end)
		local id = net:Request("BuyItem", {})
		actionResult.OnClientEvent:Fire({ requestId = id, ok = false, code = "INSUFFICIENT_COINS" })
		net:Request("HatchEgg", {})
		elapse()
		T.deepEq(seen, { "BuyItem:INSUFFICIENT_COINS", "HatchEgg:CLIENT_TIMEOUT" })
	end)

	T.test("net: erro dentro do callback nao impede o fim do pedido", function()
		local net, _, actionResult = setup()
		local id = net:Request("BuyItem", {}, function()
			error("falha de callback")
		end)
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		T.eq(net:IsBusy(), false)
	end)

	T.test("net: campos invalidos na resposta viram ok=false e INTERNAL_ERROR", function()
		local net, _, actionResult = setup()
		local result
		local id = net:Request("BuyItem", {}, function(r)
			result = r
		end)
		actionResult.OnClientEvent:Fire({ requestId = id, ok = "sim", code = 42 })
		T.eq(result.ok, false)
		T.eq(result.code, "INTERNAL_ERROR")
	end)

	T.test("net: requestId padrao usa Guid e cabe no limite de 36 caracteres do servidor", function()
		local sandbox = Harness.new()
		local Net = sandbox.require(`{CLIENT}/Core/Net`)
		local ids = {}
		local net = Net.new({
			actionRequest = {
				FireServer = function(_, _, requestId)
					table.insert(ids, requestId)
				end,
			},
			actionResult = { OnClientEvent = Harness.newSignal() },
			schedule = function()
				return function() end
			end,
		})
		net:Request("A", {})
		net:Request("A", {})
		T.ok(ids[1] ~= ids[2])
		T.ok(#ids[1] <= 36)
	end)

	T.test("net: Destroy cancela pendentes e para de ouvir resultados", function()
		local net, _, actionResult, timers = setup()
		local calls = 0
		local id = net:Request("BuyItem", {}, function()
			calls += 1
		end)
		net:Destroy()
		T.eq(timers[1].cancelled, true)
		actionResult.OnClientEvent:Fire({ requestId = id, ok = true, code = "OK" })
		T.eq(calls, 0)
	end)
end
