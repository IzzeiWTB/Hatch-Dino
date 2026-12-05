local serde = require("@lune/serde")
local task = require("@lune/task")

return function(T, Harness)
	local KEY = "Player_1"

	-- Cada operacao do DataStore falso cede; deixa as tarefas pendentes terminarem.
	local function settle(ticks)
		for _ = 1, ticks or 40 do
			task.wait()
		end
	end

	local function newServer(backend, clock, jobId, overrides, harnessOptions)
		local sandbox = Harness.new({
			dataStoreBackend = backend,
			studio = harnessOptions and harnessOptions.studio,
			dataStoreUnavailable = harnessOptions and harnessOptions.dataStoreUnavailable,
		})
		rawset(sandbox.game, "JobId", jobId)
		local ctx = { sandbox = sandbox, clock = clock, delayed = {}, waits = {}, kicked = {} }

		ctx.Bootstrap = sandbox.require("ServerScriptService/Server/Bootstrap")
		ctx.DataService = sandbox.require("ServerScriptService/Server/Services/DataService")
		ctx.EconomyService = sandbox.require("ServerScriptService/Server/Services/EconomyService")
		ctx.NetService = sandbox.require("ServerScriptService/Server/Services/NetService")
		ctx.PlayerData = sandbox.require("ServerScriptService/Server/Data/PlayerData")

		local config = {
			now = function()
				return clock.now
			end,
			wait = function(seconds)
				table.insert(ctx.waits, seconds)
				clock.now += seconds
				task.wait()
			end,
			delay = function(_, callback)
				table.insert(ctx.delayed, callback)
			end,
			lockedRetries = 2,
			autosaveTick = 1e9, -- os testes chamam Autosave() na mao
			lockedRetryDelay = 3,
		}
		for name, value in overrides or {} do
			config[name] = value
		end
		ctx.DataService.Configure(config)
		ctx.Bootstrap.Run({ ctx.DataService, ctx.EconomyService, ctx.NetService })

		-- Entra e espera terminar a carga (carregado ou expulso).
		function ctx.join(userId)
			local player = ctx.joinNoWait(userId)
			for _ = 1, 400 do
				if ctx.DataService.Get(player) ~= nil or player.kicked ~= nil then
					break
				end
				task.wait()
			end
			return player
		end

		function ctx.joinNoWait(userId)
			local player = sandbox.addPlayer(userId)
			sandbox.fakes.Players.PlayerAdded:Fire(player)
			return player
		end

		function ctx.leaveNoWait(player)
			local index = table.find(sandbox.players, player)
			if index then
				table.remove(sandbox.players, index)
			end
			sandbox.fakes.Players.PlayerRemoving:Fire(player)
		end

		function ctx.leave(player)
			ctx.leaveNoWait(player)
			settle()
		end

		function ctx.remote(name)
			return sandbox.replicatedStorage:FindFirstChild("Remotes"):FindFirstChild(name)
		end

		function ctx.request(player, action, requestId, payload)
			ctx.remote("ActionRequest").OnServerEvent:Fire(player, action, requestId, payload)
		end

		return ctx
	end

	local function newWorld()
		return Harness.newDataStoreBackend(), { now = 1000000 }
	end

	local function reader(backend)
		return Harness.new({ dataStoreBackend = backend }).fakes.DataStoreService:GetDataStore("PlayerData_v1")
	end

	local function stored(backend)
		return reader(backend):GetAsync(KEY)
	end

	-- Edita o registro salvo (simula save antigo, corrompido ou de outra versao).
	local function poke(backend, mutate)
		local record = stored(backend)
		mutate(record)
		reader(backend):SetAsync(KEY, record)
	end

	-- DataService -------------------------------------------------------------------------------

	T.test("data: jogador novo recebe o perfil padrao e PlayerLoaded dispara", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local loaded = {}
		server.DataService.PlayerLoaded:Connect(function(player, data, info)
			table.insert(loaded, { player = player, data = data, info = info })
		end)
		local player = server.join(1)
		local data = server.DataService.Get(player)
		T.ok(data ~= nil)
		T.eq(data.wallet.coins, 150)
		T.eq(#loaded, 1)
		T.eq(loaded[1].info.isNew, true)
		T.eq(stored(backend).session.jobId, "A")
	end)

	T.test("data: Get devolve nil para quem nao carregou", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		T.eq(server.DataService.Get(server.sandbox.addPlayer(9)), nil)
	end)

	T.test("data: salva ao sair, libera o lock e devolve tudo ao voltar", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 4321
		clock.now += 600
		server.leave(player)
		T.eq(stored(backend).data.wallet.coins, 4321)
		T.eq(stored(backend).session, nil)
		T.eq(stored(backend).data.meta.lastSeenAt, clock.now)
		T.eq(server.DataService.Get(player), nil)

		local again = server.join(1)
		T.eq(server.DataService.Get(again).wallet.coins, 4321)
	end)

	T.test("data: carga que falha nunca grava por cima do save existente", function()
		local backend, clock = newWorld()
		local seed = newServer(backend, clock, "A")
		local first = seed.join(1)
		seed.DataService.Get(first).wallet.coins = 999
		seed.leave(first)
		local writesBefore = backend.writes
		local snapshot = stored(backend).data.wallet.coins

		local server = newServer(backend, clock, "B")
		backend.failures.UpdateAsync = 1000
		local player = server.join(1)
		T.eq(server.DataService.Get(player), nil)
		T.ok(player.kicked ~= nil, "o jogador sai com uma mensagem")
		T.eq(backend.writes, writesBefore, "nenhuma escrita aconteceu")
		T.eq(stored(backend).data.wallet.coins, snapshot)

		backend.failures.UpdateAsync = 0
		local retry = server.join(1)
		T.eq(server.DataService.Get(retry).wallet.coins, 999)
	end)

	T.test("data: dois servidores nao abrem o perfil ao mesmo tempo e o lock expira", function()
		local backend, clock = newWorld()
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		local onA = serverA.join(1)
		serverA.DataService.Get(onA).wallet.coins = 77
		T.eq(serverA.DataService.SaveNow(onA), true)
		local writesBefore = backend.writes

		local onB = serverB.join(1)
		T.eq(serverB.DataService.Get(onB), nil)
		T.ok(onB.kicked ~= nil)
		T.deepEq(serverB.waits, { 3, 3 }, "tenta de novo antes de desistir")
		T.eq(backend.writes, writesBefore, "o servidor bloqueado nao escreveu")
		T.eq(stored(backend).session.jobId, "A")

		clock.now += 421
		local takeover = serverB.join(1)
		T.eq(serverB.DataService.Get(takeover).wallet.coins, 77)
		T.eq(stored(backend).session.jobId, "B")
	end)

	T.test("data: servidor que perdeu o lock nao sobrescreve e expulsa o jogador", function()
		local backend, clock = newWorld()
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		local onA = serverA.join(1)
		serverA.DataService.SaveNow(onA)
		clock.now += 500
		local onB = serverB.join(1)
		serverB.DataService.Get(onB).wallet.coins = 5000
		serverB.DataService.SaveNow(onB)

		serverA.DataService.Get(onA).wallet.coins = 1
		T.eq(serverA.DataService.SaveNow(onA), false)
		T.ok(onA.kicked ~= nil)
		T.eq(stored(backend).data.wallet.coins, 5000)
		serverA.leave(onA)
		T.eq(stored(backend).data.wallet.coins, 5000, "nem a saida do jogador sobrescreve")
	end)

	T.test("data: falha de escrita nao descarta os dados em memoria", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 600
		backend.failures.UpdateAsync = 1000
		T.eq(server.DataService.SaveNow(player), false)
		T.eq(server.DataService.Get(player).wallet.coins, 600)
		backend.failures.UpdateAsync = 0
		T.eq(server.DataService.SaveNow(player), true)
		T.eq(stored(backend).data.wallet.coins, 600)
	end)

	T.test("data: autosave roda no horario, mesmo sem mudancas, e renova o lock", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		local lockedAtStart = stored(backend).session.lockedAt
		server.DataService.Autosave()
		settle()
		T.eq(stored(backend).session.lockedAt, lockedAtStart, "ainda nao e a hora")

		clock.now += 181
		server.DataService.Autosave()
		settle()
		T.eq(stored(backend).session.lockedAt, clock.now)
		T.eq(stored(backend).data.meta.lastSavedAt, clock.now)
		T.ok(server.DataService.Get(player) ~= nil)

		local writes = backend.writes
		server.DataService.Autosave()
		settle()
		T.eq(backend.writes, writes, "nao salva de novo antes do proximo intervalo")
	end)

	T.test("data: BindToClose salva todos e libera os locks", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 123
		T.ok(server.sandbox.closeHandler ~= nil)
		server.sandbox.closeHandler()
		T.eq(stored(backend).data.wallet.coins, 123)
		T.eq(stored(backend).session, nil)
	end)

	T.test("data: save de versao futura ou corrompido e recusado sem alterar os dados", function()
		local backend, clock = newWorld()
		local seed = newServer(backend, clock, "A")
		local first = seed.join(1)
		seed.leave(first)

		poke(backend, function(record)
			record.data.schemaVersion = 99
		end)
		local server = newServer(backend, clock, "B")
		local player = server.join(1)
		T.eq(server.DataService.Get(player), nil)
		T.ok(player.kicked ~= nil)
		T.eq(stored(backend).data.schemaVersion, 99, "dados intactos")
		T.eq(stored(backend).session, nil, "lock devolvido")

		poke(backend, function(record)
			record.data.schemaVersion = 1
			record.data.wallet.coins = -5
		end)
		local second = server.join(1)
		T.eq(server.DataService.Get(second), nil)
		T.eq(stored(backend).data.wallet.coins, -5, "o save ruim nao e consertado as escondidas")
	end)

	T.test("data: campos que faltam num save antigo sao completados", function()
		local backend, clock = newWorld()
		local seed = newServer(backend, clock, "A")
		local first = seed.join(1)
		seed.leave(first)
		poke(backend, function(record)
			record.data.settings = nil
			record.data.wallet.food = nil
		end)

		local server = newServer(backend, clock, "B")
		local player = server.join(1)
		local data = server.DataService.Get(player)
		T.eq(data.settings.musicVolume, 0.5)
		T.eq(data.wallet.food, 0)
	end)

	T.test("data: jogador que sai durante a carga devolve o lock", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.joinNoWait(1)
		server.leaveNoWait(player)
		settle(80)
		T.eq(server.DataService.Get(player), nil)
		T.eq(stored(backend).session, nil, "lock liberado")
	end)

	T.test("data: saida com erro depois da escrita aplicada ainda deixa o save correto", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 808
		backend.failuresAfterWrite.UpdateAsync = 1
		server.leave(player)
		T.eq(stored(backend).data.wallet.coins, 808)
		T.eq(stored(backend).session, nil)
		local again = server.join(1)
		T.eq(server.DataService.Get(again).wallet.coins, 808)
	end)

	T.test("data: autosave em andamento nao atropela o save final da saida", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 1
		clock.now += 181
		server.DataService.Autosave()
		server.DataService.Get(player).wallet.coins = 2
		server.leave(player)
		T.eq(stored(backend).data.wallet.coins, 2)
		T.eq(stored(backend).session, nil)
	end)

	T.test("data: reentrar logo apos sair espera o save anterior e ve os dados novos", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 4242
		server.leaveNoWait(player)
		local again = server.join(1)
		T.eq(server.DataService.Get(again).wallet.coins, 4242)
	end)

	-- Leitura crua do backend: GetAsync cede e daria tempo ao save, escondendo o defeito.
	local function rawCoins(backend)
		local encoded = backend.stores["PlayerData_v1"] and backend.stores["PlayerData_v1"]["Player_1"]
		if encoded == nil then
			return nil
		end
		local record = serde.decode("json", encoded).value
		return record.data and record.data.wallet.coins
	end

	T.test("data: BindToClose espera o save de quem acabou de sair", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 7777
		server.leaveNoWait(player)
		server.sandbox.closeHandler()
		T.eq(rawCoins(backend), 7777, "o servidor so pode fechar depois do save")
	end)

	T.test("data: BindToClose espera a saida mesmo quando o save precisa de retry", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 7777
		backend.failures.UpdateAsync = 1
		server.leaveNoWait(player)
		server.DataService.SaveAllAndRelease()
		T.eq(rawCoins(backend), 7777)
		T.eq(backend.failures.UpdateAsync, 0, "o retry realmente aconteceu")
	end)

	T.test("data: BindToClose espera autosave e SaveNow em andamento", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.DataService.Get(player).wallet.coins = 11
		clock.now += 181
		server.DataService.Autosave() -- em voo
		server.DataService.Get(player).wallet.coins = 22
		task.spawn(server.DataService.SaveNow, player) -- em voo, enfileirado
		server.DataService.SaveAllAndRelease()
		T.eq(rawCoins(backend), 22)
		T.eq(stored(backend).session, nil, "lock liberado ao fechar")
	end)

	T.test("data: BindToClose salva varios jogadores, saindo ou nao", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local first = server.join(1)
		local second = server.join(2)
		server.DataService.Get(first).wallet.coins = 31
		server.DataService.Get(second).wallet.coins = 32
		server.leaveNoWait(first)
		server.DataService.SaveAllAndRelease()
		local encoded2 = backend.stores["PlayerData_v1"]["Player_2"]
		T.eq(rawCoins(backend), 31)
		T.eq(serde.decode("json", encoded2).value.data.wallet.coins, 32)
	end)

	T.test("data: DataStore indisponivel no Studio cai para memoria e avisa", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A", nil, { studio = true, dataStoreUnavailable = true })
		local player = server.join(1)
		local data = server.DataService.Get(player)
		T.ok(data ~= nil, "o jogador joga mesmo assim")
		data.wallet.coins = 55
		server.leave(player)
		local again = server.join(1)
		T.eq(server.DataService.Get(again).wallet.coins, 55, "a memoria guarda enquanto o servidor vive")
		T.eq(backend.writes, 0, "nada vai ao DataStore real")
	end)

	T.test("data: DataStore indisponivel fora do Studio recusa a carga e nao grava", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A", nil, { studio = false, dataStoreUnavailable = true })
		local player = server.join(1)
		T.eq(server.DataService.Get(player), nil)
		T.ok(player.kicked ~= nil, "o jogador sai com mensagem")
		T.eq(backend.writes, 0)
	end)

	T.test("data: mutar Get depois de salvar nao altera o que foi gravado ate o proximo save", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		T.eq(server.DataService.SaveNow(player), true)
		server.DataService.Get(player).wallet.coins = 999999
		T.eq(stored(backend).data.wallet.coins, 150)
		T.eq(server.DataService.SaveNow(player), true)
		T.eq(stored(backend).data.wallet.coins, 999999)
	end)

	T.test("rede: duas requisicoes simultaneas do mesmo jogador rodam em fila com o DataStore cedendo", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local ActionRouter = server.sandbox.require("ServerScriptService/Server/Net/ActionRouter")
		local Schema = server.sandbox.require("ReplicatedStorage/Shared/Modules/Schema")
		local order = {}
		ActionRouter.Register("CollectAll", Schema.object({}), function(player)
			table.insert(order, "start")
			server.DataService.SaveNow(player) -- cede varias vezes
			table.insert(order, "end")
			return true
		end)
		local player = server.join(1)
		-- No Roblox cada evento remoto roda em sua propria thread; o falso chama direto, entao usamos spawn.
		task.spawn(server.request, player, "CollectAll", "c-1", {})
		task.spawn(server.request, player, "CollectAll", "c-2", {})
		T.deepEq(order, { "start" }, "a segunda espera a primeira terminar")
		settle(60)
		T.deepEq(order, { "start", "end", "start", "end" })
		local results = server.remote("ActionResult").fired
		T.eq(#results, 2)
		T.eq(results[1].args[1].requestId, "c-1")
		T.eq(results[2].args[1].requestId, "c-2")
	end)

	T.test("rede: RequestSnapshot envia so o estado publico, com versao e serverNow", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.request(player, "RequestSnapshot", "snap-1", {})
		local fired = server.remote("StateSnapshot").fired
		T.eq(#fired, 1)
		T.eq(fired[1].player, player)
		local snapshot = fired[1].args[1]
		T.eq(snapshot.version, 1)
		T.ok(snapshot.serverNow ~= nil)
		T.eq(snapshot.state.wallet.coins, 150)
		T.eq(snapshot.state.grants, nil)
		T.eq(snapshot.state.meta, nil)
		T.eq(server.remote("ActionResult").fired[1].args[1].code, "OK")

		server.request(player, "RequestSnapshot", "snap-1b", {})
		T.eq(#server.remote("StateSnapshot").fired, 1, "snapshot e limitado a 1 a cada 5 s")
		T.eq(server.remote("ActionResult").fired[2].args[1].code, "RATE_LIMITED")

		server.sandbox:advance(6)
		server.request(player, "RequestSnapshot", "snap-2", {})
		T.eq(server.remote("StateSnapshot").fired[2].args[1].version, 2)
	end)

	T.test("rede: pedido antes de carregar responde NOT_LOADED", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local stranger = server.sandbox.addPlayer(5)
		server.request(stranger, "RequestSnapshot", "early-1", {})
		T.eq(server.remote("ActionResult").fired[1].args[1].code, "NOT_LOADED")
		T.eq(#server.remote("StateSnapshot").fired, 0)
	end)

	T.test("rede: UpdateSettings altera so campos validos e envia patch agrupado", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.request(player, "UpdateSettings", "set-1", { musicVolume = 0.2, fastHatch = true })
		server.request(player, "UpdateSettings", "set-2", { sfxVolume = 0.9 })
		local settings = server.DataService.Get(player).settings
		T.eq(settings.musicVolume, 0.2)
		T.eq(settings.sfxVolume, 0.9)
		T.eq(settings.fastHatch, true)
		T.eq(#server.delayed, 1, "uma unica entrega agendada para varias mudancas")
		T.eq(#server.remote("StatePatch").fired, 0)
		server.delayed[1]()
		local patches = server.remote("StatePatch").fired
		T.eq(#patches, 1)
		T.eq(patches[1].args[1].patch.settings.sfxVolume, 0.9)
		T.eq(patches[1].args[1].patch.wallet, nil)

		server.request(player, "UpdateSettings", "set-3", { musicVolume = 2 })
		server.request(player, "UpdateSettings", "set-4", { volume = 1 })
		T.eq(settings.musicVolume, 0.2)
		T.eq(server.remote("ActionResult").fired[4].args[1].code, "INVALID_PAYLOAD")
	end)

	-- EconomyService ----------------------------------------------------------------------------

	T.test("economia: Spend nao deixa o saldo ficar negativo", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		T.eq(Economy.Spend(player, "coins", 151, "test"), false)
		T.eq(Economy.Balance(player, "coins"), 150)
		T.eq(Economy.Spend(player, "coins", 100, "test"), true)
		T.eq(Economy.Balance(player, "coins"), 50)
		T.eq(Economy.Spend(player, "coins", 51, "test"), false)
		T.eq(Economy.Spend(player, "coins", 50, "test"), true)
		T.eq(Economy.Balance(player, "coins"), 0)
		T.eq(Economy.Spend(player, "coins", 1, "test"), false)
		T.eq(Economy.Balance(player, "coins"), 0)
	end)

	T.test("economia: Spend e Add recusam quantidades invalidas", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		for _, bad in { 0, -5, 1.5, 0 / 0, math.huge, -math.huge, "10", true, {}, 1e13 } do
			T.eq(Economy.Spend(player, "coins", bad, "test"), false)
			T.eq(Economy.Add(player, "coins", bad, "test"), false)
		end
		T.eq(Economy.Balance(player, "coins"), 150)
		T.eq(Economy.Spend(player, "rubies", 1, "test"), false)
		T.eq(Economy.Add(player, "rubies", 1, "test"), false)
		T.eq(Economy.Spend(server.sandbox.addPlayer(99), "coins", 1, "test"), false)
	end)

	T.test("economia: Add soma, conta moedas ganhas e satura no teto", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		local data = server.DataService.Get(player)
		T.eq(Economy.Add(player, "coins", 50, "test"), true)
		T.eq(Economy.Balance(player, "coins"), 200)
		T.eq(data.stats.lifetimeCoins, 50)
		Economy.Add(player, "gems", 3, "test")
		Economy.Add(player, "food", 4, "test")
		T.eq(data.wallet.gems, 3)
		T.eq(data.wallet.food, 4)
		T.eq(data.stats.lifetimeCoins, 50, "so Coins contam como ganho")
		Economy.Spend(player, "coins", 100, "test")
		T.eq(data.stats.lifetimeCoins, 50, "gastar nao reduz o total ganho")

		data.wallet.coins = 1e12 - 1
		T.eq(Economy.Add(player, "coins", 10, "test"), true)
		T.eq(data.wallet.coins, 1e12)
	end)

	T.test("economia: mudancas geram patch de wallet", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local player = server.join(1)
		server.EconomyService.Add(player, "coins", 10, "test")
		server.DataService.FlushPatches(player)
		local patches = server.remote("StatePatch").fired
		T.eq(#patches, 1)
		T.eq(patches[1].args[1].patch.wallet.coins, 160)
		T.eq(patches[1].args[1].patch.stats.lifetimeCoins, 10)
	end)

	T.test("economia: Grant credita uma vez e ignora o mesmo grantId", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		local rewards = { coins = 100, gems = 2, food = 5 }
		T.eq(Economy.Grant(player, "battle:abc-1", rewards), true)
		T.eq(Economy.Grant(player, "battle:abc-1", rewards), false)
		T.eq(Economy.Grant(player, "battle:abc-1", rewards), false)
		local wallet = server.DataService.Get(player).wallet
		T.eq(wallet.coins, 250)
		T.eq(wallet.gems, 2)
		T.eq(wallet.food, 5)
		T.eq(Economy.HasGrant(player, "battle:abc-1"), true)
		T.eq(Economy.Grant(player, "battle:abc-2", rewards), true)
		T.eq(wallet.coins, 350)
	end)

	T.test("economia: Grant repetido nao credita de novo depois de salvar e reconectar", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		Economy.Grant(player, "tutorial:first-egg", { coins = 100 })
		server.leave(player)

		local again = server.join(1)
		T.eq(server.DataService.Get(again).wallet.coins, 250)
		T.eq(Economy.Grant(again, "tutorial:first-egg", { coins = 100 }), false)
		T.eq(server.DataService.Get(again).wallet.coins, 250)
	end)

	T.test("economia: Grant e atomico, recompensa invalida nao credita nada", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		local data = server.DataService.Get(player)
		local before = server.PlayerData.deepCopy(data)

		T.eq(Economy.Grant(player, "bad-1", { coins = 100, dinoXp = { ghost = 10 } }), false)
		T.eq(Economy.Grant(player, "bad-2", { coins = 100, secret = 1 }), false)
		T.eq(Economy.Grant(player, "bad-3", { coins = -100 }), false)
		T.eq(Economy.Grant(player, "bad-4", { coins = 100, gems = 1.5 }), false)
		T.eq(Economy.Grant(player, "bad 5", { coins = 1 }), false)
		T.eq(Economy.Grant(player, "", { coins = 1 }), false)
		T.eq(Economy.Grant(player, string.rep("a", 101), { coins = 1 }), false)
		T.eq(Economy.Grant(player, "bad-6", "muito dinheiro"), false)
		T.deepEq(data, before)
		-- Um id recusado pode ser usado depois com recompensa valida.
		T.eq(Economy.Grant(player, "bad-1", { coins = 100 }), true)
	end)

	T.test("economia: Grant com XP sobe de nivel e respeita o maximo", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		local data = server.DataService.Get(player)
		data.dinos.d1 = { id = "d1", speciesId = "mossling", level = 1, xp = 0 }
		data.dinos.d2 = { id = "d2", speciesId = "mossling", level = 30, xp = 0 }
		T.eq(Economy.Grant(player, "xp-1", { dinoXp = { d1 = 60, d2 = 500 } }), true)
		T.eq(data.dinos.d1.level, 3)
		T.eq(data.dinos.d1.xp, 5)
		T.eq(data.dinos.d2.level, 30)
		T.eq(data.dinos.d2.xp, 0)
		-- O save real tem todos os campos do registro; o reconcile completa o que falta.
		server.PlayerData.reconcile(data, 1000)
		T.eq((server.PlayerData.validate(data)), true)
	end)

	T.test("economia: o historico de grants guarda os 256 mais recentes", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local Economy = server.EconomyService
		local player = server.join(1)
		for index = 1, 300 do
			Economy.Grant(player, `g-{index}`, { coins = 1 })
		end
		local data = server.DataService.Get(player)
		T.eq(#data.grants, 256)
		T.eq(data.grants[1], "g-45")
		T.eq(data.grants[256], "g-300")
		T.eq(Economy.HasGrant(player, "g-300"), true)
		T.eq(Economy.HasGrant(player, "g-1"), false)
		T.eq(data.wallet.coins, 450)
	end)

	T.test("economia: nada funciona para jogador sem dados carregados", function()
		local backend, clock = newWorld()
		local server = newServer(backend, clock, "A")
		local stranger = server.sandbox.addPlayer(77)
		T.eq(server.EconomyService.Grant(stranger, "x-1", { coins = 5 }), false)
		T.eq(server.EconomyService.Add(stranger, "coins", 5, "test"), false)
		T.eq(server.EconomyService.Balance(stranger, "coins"), nil)
	end)
end
