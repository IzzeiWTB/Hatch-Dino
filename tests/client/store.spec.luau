return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function newStore(overrides)
		local sandbox = Harness.new()
		local Store = sandbox.require(`{CLIENT}/Core/Store`)
		local clock = { now = 100 }
		local requests = 0
		local store = Store.new({
			requestSnapshot = function()
				requests += 1
			end,
			clock = function()
				return clock.now
			end,
			resyncCooldown = overrides and overrides.cooldown or 3,
		})
		return store, clock, function()
			return requests
		end
	end

	local function snapshot(version, coins)
		return { version = version, serverNow = 0, state = { wallet = { coins = coins, gems = 0, food = 0 } } }
	end

	local function patch(version, coins)
		return { version = version, serverNow = 0, patch = { wallet = { coins = coins, gems = 0, food = 0 } } }
	end

	T.test("store: comeca sem estado e nao pronto", function()
		local store = newStore()
		T.eq(store:IsReady(), false)
		T.eq(store:GetState(), nil)
	end)

	T.test("store: snapshot define estado, versao e dispara Ready uma vez", function()
		local store = newStore()
		local ready = 0
		store.Ready:Connect(function()
			ready += 1
		end)
		T.eq(store:ApplySnapshot(snapshot(5, 10)), "applied")
		T.eq(store:ApplySnapshot(snapshot(6, 11)), "applied")
		T.eq(store:GetVersion(), 6)
		T.eq(store:GetState().wallet.coins, 11)
		T.eq(ready, 1)
	end)

	T.test("store: patch em ordem e aplicado e avisa quem ouve a chave", function()
		local store = newStore()
		store:ApplySnapshot(snapshot(1, 10))
		local seen = {}
		store:Subscribe("wallet", function(value)
			table.insert(seen, value.coins)
		end)
		T.eq(store:ApplyPatch(patch(2, 20)), "applied")
		T.eq(store:ApplyPatch(patch(3, 30)), "applied")
		T.deepEq(seen, { 20, 30 })
		T.eq(store:GetVersion(), 3)
		T.eq(store:GetState().wallet.coins, 30)
	end)

	T.test("store: patch de versao antiga ou repetida e ignorado", function()
		local store, _, requests = newStore()
		store:ApplySnapshot(snapshot(4, 10))
		T.eq(store:ApplyPatch(patch(4, 99)), "stale")
		T.eq(store:ApplyPatch(patch(2, 99)), "stale")
		T.eq(store:GetState().wallet.coins, 10)
		T.eq(store:GetVersion(), 4)
		T.eq(requests(), 0)
	end)

	T.test("store: salto de versao descarta o patch e pede snapshot", function()
		local store, _, requests = newStore()
		store:ApplySnapshot(snapshot(1, 10))
		T.eq(store:ApplyPatch(patch(3, 99)), "gap")
		T.eq(store:GetState().wallet.coins, 10)
		T.eq(requests(), 1)
		T.eq(store:IsReady(), false)
	end)

	T.test("store: apos o salto, patches seguintes sao descartados ate o snapshot chegar", function()
		local store, clock, requests = newStore()
		store:ApplySnapshot(snapshot(1, 10))
		store:ApplyPatch(patch(3, 99))
		T.eq(store:ApplyPatch(patch(4, 99)), "desynced")
		T.eq(store:GetState().wallet.coins, 10)
		-- Dentro do intervalo minimo nao repete o pedido.
		T.eq(requests(), 1)
		clock.now += 5
		store:ApplyPatch(patch(5, 99))
		T.eq(requests(), 2)

		T.eq(store:ApplySnapshot(snapshot(6, 77)), "applied")
		T.eq(store:IsReady(), true)
		T.eq(store:ApplyPatch(patch(7, 78)), "applied")
		T.eq(store:GetState().wallet.coins, 78)
	end)

	T.test("store: patch antes do primeiro snapshot espera e pede snapshot", function()
		local store, _, requests = newStore()
		T.eq(store:ApplyPatch(patch(1, 5)), "waiting")
		T.eq(requests(), 1)
		T.eq(store:GetState(), nil)
	end)

	T.test("store: intervalo padrao vem de Economy.RateLimits (1 a cada 5 s, mais 1 s de folga)", function()
		local Store = Harness.new().require(`{CLIENT}/Core/Store`)
		local now = 0
		local sent = 0
		local store = Store.new({
			requestSnapshot = function()
				sent += 1
			end,
			clock = function()
				return now
			end,
		})
		store:RequestSnapshot()
		now = 5.5
		T.eq(store:RequestSnapshot(), false)
		now = 6
		T.eq(store:RequestSnapshot(), true)
		T.eq(sent, 2)
		T.eq(Store.snapshotInterval(), 6)
	end)

	T.test("store: RequestSnapshot respeita o intervalo minimo", function()
		local store, clock, requests = newStore()
		T.eq(store:RequestSnapshot(), true)
		T.eq(store:RequestSnapshot(), false)
		clock.now += 2.9
		T.eq(store:RequestSnapshot(), false)
		clock.now += 0.2
		T.eq(store:RequestSnapshot(), true)
		T.eq(requests(), 2)
	end)

	T.test("store: snapshot mais antigo que o estado atual reseta cooldown e pede novo snapshot", function()
		local store, _, requests = newStore()
		store:ApplySnapshot(snapshot(9, 10))
		T.eq(store:ApplySnapshot(snapshot(3, 1)), "stale")
		T.eq(store:GetVersion(), 9)
		-- O cooldown foi resetado: o proximo RequestSnapshot sai imediatamente.
		T.eq(store:RequestSnapshot(), true)
		T.eq(requests(), 2)
		-- O estado continua valido ate o novo snapshot chegar.
		T.eq(store:GetState().wallet.coins, 10)
	end)

	T.test("store: apos snapshot stale, um snapshot novo atualiza o estado", function()
		local store = newStore()
		store:ApplySnapshot(snapshot(5, 100))
		-- Snapshot antigo chega: marca desynced e pede retry.
		T.eq(store:ApplySnapshot(snapshot(1, 1)), "stale")
		T.eq(store:IsReady(), false)
		-- O servidor envia um snapshot atualizado.
		store:ApplySnapshot(snapshot(10, 500))
		T.eq(store:GetVersion(), 10)
		T.eq(store:GetState().wallet.coins, 500)
		T.eq(store:IsReady(), true)
	end)

	T.test("store: snapshot mais antigo que o estado atual e ignorado", function()
		local store = newStore()
		store:ApplySnapshot(snapshot(9, 10))
		T.eq(store:ApplySnapshot(snapshot(3, 1)), "stale")
		T.eq(store:GetVersion(), 9)
	end)

	T.test("store: dados malformados sao rejeitados sem mexer no estado", function()
		local store = newStore()
		store:ApplySnapshot(snapshot(1, 10))
		T.eq(store:ApplySnapshot(nil), "invalid")
		T.eq(store:ApplySnapshot({ version = "x", state = {} }), "invalid")
		T.eq(store:ApplyPatch({ version = 2 }), "invalid")
		T.eq(store:ApplyPatch("texto"), "invalid")
		T.eq(store:GetVersion(), 1)
		T.eq(store:GetState().wallet.coins, 10)
	end)

	T.test("store: Subscribe sem chave recebe a lista de chaves alteradas", function()
		local store = newStore()
		local received
		store:Subscribe(nil, function(keys)
			received = keys
		end)
		store:ApplySnapshot(snapshot(1, 10))
		store:ApplyPatch(patch(2, 11))
		T.deepEq(received, { "wallet" })
	end)

	T.test("store: Attach liga snapshot e patch aos eventos e desliga", function()
		local store = newStore()
		local snapshotEvent = { OnClientEvent = Harness.newSignal() }
		local patchEvent = { OnClientEvent = Harness.newSignal() }
		local detach = store:Attach(snapshotEvent, patchEvent)
		snapshotEvent.OnClientEvent:Fire(snapshot(1, 10))
		patchEvent.OnClientEvent:Fire(patch(2, 25))
		T.eq(store:GetState().wallet.coins, 25)
		detach()
		patchEvent.OnClientEvent:Fire(patch(3, 99))
		T.eq(store:GetState().wallet.coins, 25)
	end)
end
