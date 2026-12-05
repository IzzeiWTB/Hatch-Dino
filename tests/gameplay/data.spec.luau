local task = require("@lune/task")

return function(T, Harness)
	local ADAPTER = "ServerScriptService/Server/Data/DataStoreAdapter"
	local PLAYER_DATA = "ServerScriptService/Server/Data/PlayerData"
	local MIGRATIONS = "ServerScriptService/Server/Data/Migrations"
	local KEY = "Player_1"

	local function newServer(backend, clock, jobId, overrides)
		local sandbox = Harness.new({ dataStoreBackend = backend })
		local waits = {}
		local options = {
			store = sandbox.fakes.DataStoreService:GetDataStore("PlayerData_test"),
			jobId = jobId,
			now = function()
				return clock.now
			end,
			wait = function(seconds)
				table.insert(waits, seconds)
				task.wait()
			end,
			warn = function() end,
		}
		for name, value in overrides or {} do
			options[name] = value
		end
		local Adapter = sandbox.require(ADAPTER)
		return Adapter.new(options), waits, sandbox
	end

	-- Leitura direta do backend falso (o valor fica em JSON, entao sempre passa por GetAsync).
	local function reader(backend)
		return Harness.new({ dataStoreBackend = backend }).fakes.DataStoreService:GetDataStore("PlayerData_test")
	end

	local function stored(backend)
		return reader(backend):GetAsync(KEY)
	end

	-- PlayerData -------------------------------------------------------------------------------

	-- Registro de dinossauro completo: o save real sempre tem todos os campos.
	local function dinoRecord(id: string, speciesId: string?)
		return {
			id = id,
			speciesId = speciesId or "mossling",
			level = 1,
			xp = 0,
			individual = { hp = 0, attack = 0, defense = 0, speed = 0 },
			skillIds = {},
			obtainedAt = 1,
			favorite = false,
		}
	end

	T.test("playerdata: padroes seguem a economia e o schema atual", function()
		local sandbox = Harness.new()
		local PlayerData = sandbox.require(PLAYER_DATA)
		local Migrations = sandbox.require(MIGRATIONS)
		local data = PlayerData.new(1000)
		T.eq(data.schemaVersion, Migrations.CURRENT)
		T.eq(data.wallet.coins, 150)
		T.eq(data.wallet.gems, 0)
		T.eq(data.island.nests.nest_1.unlocked, true)
		T.eq(data.island.nests.nest_2.unlocked, true)
		T.eq(data.island.nests.nest_3.unlocked, false)
		T.eq(data.island.nests.nest_6.lastCollectedAt, 1000)
		local ok, reason = PlayerData.validate(data)
		T.ok(ok, reason)
	end)

	T.test("playerdata: cada chamada devolve tabelas independentes", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local a, b = PlayerData.new(1), PlayerData.new(1)
		a.wallet.coins = 999
		a.island.nests.nest_1.unlocked = false
		T.eq(b.wallet.coins, 150)
		T.eq(b.island.nests.nest_1.unlocked, true)
	end)

	T.test("playerdata: reconcile completa campos faltantes sem tocar no existente", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local data = PlayerData.new(1)
		data.wallet.coins = 777
		data.wallet.food = nil
		data.settings = nil
		data.island.nests.nest_4 = nil
		data.dinos.keep = { id = "keep" }
		PlayerData.reconcile(data, 50)
		T.eq(data.wallet.coins, 777)
		T.eq(data.wallet.food, 0)
		T.eq(data.settings.musicVolume, 0.5)
		T.eq(data.island.nests.nest_4.unlocked, false)
		T.ok(data.dinos.keep ~= nil)
		T.eq(next(data.upgrades), nil)
	end)

	T.test("playerdata: validate recusa saldo negativo, fracionado ou nao numerico", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		for _, bad in { -1, 1.5, 0 / 0, math.huge, "10", 1e13 } do
			local data = PlayerData.new(1)
			data.wallet.coins = bad
			T.eq((PlayerData.validate(data)), false)
		end
	end)

	T.test("playerdata: validate confere ninho x dino, equipe e nivel", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local function withDino()
			local data = PlayerData.new(1)
			data.dinos.d1 = dinoRecord("d1")
			return data
		end
		local data = withDino()
		data.dinos.d1.nestId = "nest_1"
		T.eq((PlayerData.validate(data)), false, "dino aponta ninho que nao aponta de volta")
		data.island.nests.nest_1.dinoId = "d1"
		T.eq((PlayerData.validate(data)), true)

		data = withDino()
		data.island.nests.nest_1.dinoId = "d1"
		T.eq((PlayerData.validate(data)), false, "ninho aponta dino sem nestId")

		data = withDino()
		data.team = { "d1", "d1" }
		T.eq((PlayerData.validate(data)), false, "equipe repetida")
		data.team = { "ghost" }
		T.eq((PlayerData.validate(data)), false, "equipe com dino inexistente")

		data = withDino()
		data.dinos.d1.level = 31
		T.eq((PlayerData.validate(data)), false, "nivel acima do maximo")
		data.dinos.d1.level = 1
		data.dinos.d1.id = "outro"
		T.eq((PlayerData.validate(data)), false, "id divergente da chave")
	end)

	T.test("playerdata: validate limita equipe, ovos e dinossauros", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local function dino(id)
			return dinoRecord(id)
		end
		local data = PlayerData.new(1)
		for _, id in { "a", "b", "c", "d" } do
			data.dinos[id] = dino(id)
		end
		data.team = { "a", "b", "c" }
		T.eq((PlayerData.validate(data)), true)
		data.team = { "a", "b", "c", "d" }
		T.eq((PlayerData.validate(data)), false, "equipe com 4")
		data.team = { "a", nil, "c" }
		T.eq((PlayerData.validate(data)), false, "equipe com buraco")
		data.team = {}

		data.eggs.e1 = { id = "other", eggTypeId = "basic_egg", state = "stored" }
		T.eq((PlayerData.validate(data)), false, "id do ovo diferente da chave")
		data.eggs = {}
		for index = 1, 51 do
			data.eggs[`e{index}`] = { id = `e{index}`, eggTypeId = "basic_egg", state = "stored" }
		end
		T.eq((PlayerData.validate(data)), false, "ovos guardados acima do limite")
		data.eggs.e51 = nil
		T.eq((PlayerData.validate(data)), true)

		data.dinos = {}
		for index = 1, 501 do
			data.dinos[`d{index}`] = dino(`d{index}`)
		end
		T.eq((PlayerData.validate(data)), false, "dinossauros acima do limite")
		data.dinos.d501 = nil
		T.eq((PlayerData.validate(data)), true)
	end)

	T.test("playerdata: reconcile completa registros antigos de dino e ovo", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local data = PlayerData.new(1)
		-- Save de uma versao antiga: sem favorito, sem stats individuais, sem data.
		data.dinos.old = { id = "old", speciesId = "mossling", level = 2, xp = 10 }
		data.eggs.old = { id = "old", eggTypeId = "basic_egg" }
		PlayerData.reconcile(data, 500)
		T.eq(data.dinos.old.favorite, false)
		T.eq(data.dinos.old.individual.hp, 0)
		T.deepEq(data.dinos.old.skillIds, {})
		T.eq(data.dinos.old.obtainedAt, 500)
		T.eq(data.eggs.old.state, "stored")
		local ok, reason = PlayerData.validate(data)
		T.ok(ok, reason)
	end)

	T.test("playerdata: validate recusa numero corrompido (NaN, infinito) em qualquer campo", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local function refuse(change: (any) -> (), label: string)
			local data = PlayerData.new(1)
			change(data)
			T.eq((PlayerData.validate(data)), false, label)
		end
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.xp = 0 / 0
		end, "xp do dino e NaN")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.xp = math.huge
		end, "xp do dino e infinito")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.xp = "10"
		end, "xp do dino e texto")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.individual.hp = 11
		end, "stat individual acima do maximo")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.individual.hp = 1.5
		end, "stat individual fracionado")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.skillIds = { 42 }
		end, "habilidade com id numerico")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.favorite = "sim"
		end, "favorito com tipo errado")
		refuse(function(data)
			data.dinos.d1 = dinoRecord("d1")
			data.dinos.d1.obtainedAt = 0 / 0
		end, "obtainedAt e NaN")
		refuse(function(data)
			data.stats.battlesWon = math.huge
		end, "contador de batalhas e infinito")
		refuse(function(data)
			data.stats.seasonBest.s1 = 0 / 0
		end, "melhor temporada e NaN")
		refuse(function(data)
			data.settings.musicVolume = 2
		end, "volume fora de 0 a 1")
		refuse(function(data)
			data.settings.fastHatch = "sim"
		end, "flag de ajustes com tipo errado")
		refuse(function(data)
			data.tutorial.step = -1
		end, "passo do tutorial negativo")
		refuse(function(data)
			data.tutorial.rewarded.step1 = "sim"
		end, "recompensa do tutorial com tipo errado")
		refuse(function(data)
			data.upgrades.production = 1.5
		end, "nivel de melhoria fracionado")
		refuse(function(data)
			data.island.expansions.island_2 = "sim"
		end, "expansao com tipo errado")
		refuse(function(data)
			data.island.nests.nest_1.lastCollectedAt = 0 / 0
		end, "carimbo do ninho e NaN")
		refuse(function(data)
			data.island.nests.nest_1.unlocked = 1
		end, "ninho desbloqueado com tipo errado")
		refuse(function(data)
			data.dex.discovered.mossling = "sim"
		end, "dex com flag errada")
		refuse(function(data)
			data.cosmetics.owned.hat = "sim"
		end, "cosmetico com flag errada")
		refuse(function(data)
			data.meta.lastSeenAt = 0 / 0
		end, "meta com NaN")
		refuse(function(data)
			data.grants = { 42 }
		end, "grant com id numerico")
		refuse(function(data)
			data.eggs.e1 = { id = "e1", eggTypeId = "basic_egg", state = "pronto" }
		end, "estado de ovo desconhecido")
		refuse(function(data)
			data.eggs.e1 = { id = "e1", eggTypeId = "basic_egg", state = "incubating", hatchAt = 0 / 0 }
		end, "ovo com hatchAt em NaN")
	end)

	T.test("playerdata: validate aceita o registro completo de um dinossauro", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local data = PlayerData.new(1)
		data.dinos.d1 = dinoRecord("d1")
		local ok, reason = PlayerData.validate(data)
		T.ok(ok, reason)
	end)

	T.test("playerdata: toPublic omite grants e meta e copia profundamente", function()
		local PlayerData = Harness.new().require(PLAYER_DATA)
		local data = PlayerData.new(1)
		data.grants = { "g1" }
		local state = PlayerData.toPublic(data)
		T.eq(state.grants, nil)
		T.eq(state.meta, nil)
		T.eq(state.wallet.coins, 150)
		state.wallet.coins = 5
		T.eq(data.wallet.coins, 150)
	end)

	-- Migrations -------------------------------------------------------------------------------

	T.test("migrations: versao atual passa sem alterar; versao futura e recusada", function()
		local sandbox = Harness.new()
		local Migrations = sandbox.require(MIGRATIONS)
		local PlayerData = sandbox.require(PLAYER_DATA)
		T.eq(PlayerData.SCHEMA_VERSION, Migrations.CURRENT)
		local result = Migrations.run(PlayerData.new(1))
		T.eq(result.ok, true)
		T.eq(result.migrated, false)
		local future = PlayerData.new(1)
		future.schemaVersion = Migrations.CURRENT + 1
		T.eq(Migrations.run(future).ok, false)
		T.eq(Migrations.run({ schemaVersion = "1" }).ok, false)
		T.eq(Migrations.run("x").ok, false)
		T.eq(Migrations.run({ schemaVersion = 0 }).ok, false)
	end)

	T.test("migrations: passos rodam em ordem e a versao avanca", function()
		local Migrations = Harness.new().require(MIGRATIONS)
		local steps = {
			[1] = function(data)
				data.trail = (data.trail or "") .. "1"
				return data
			end,
			[2] = function(data)
				data.trail ..= "2"
				return data
			end,
		}
		local result = Migrations.run({ schemaVersion = 1 }, steps, 3)
		T.eq(result.ok, true)
		T.eq(result.migrated, true)
		T.eq(result.data.trail, "12")
		T.eq(result.data.schemaVersion, 3)
	end)

	T.test("migrations: passo ausente ou com erro falha sem devolver dados", function()
		local Migrations = Harness.new().require(MIGRATIONS)
		T.eq(Migrations.run({ schemaVersion = 1 }, {}, 2).ok, false)
		local broken = {
			[1] = function()
				error("boom")
			end,
		}
		T.eq(Migrations.run({ schemaVersion = 1 }, broken, 2).ok, false)
	end)

	-- DataStoreAdapter -------------------------------------------------------------------------

	T.test("adapter: chave vazia carrega como nova e toma o lock", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		local result = adapter:Load(KEY)
		T.eq(result.status, "new")
		T.eq(stored(backend).session.jobId, "A")
		T.eq(stored(backend).session.lockedAt, 1000)
	end)

	T.test("adapter: save e load devolvem os mesmos dados e preservam o lock", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		adapter:Load(KEY)
		clock.now = 1100
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 42 } }).ok, true)
		T.eq(stored(backend).session.lockedAt, 1100, "o save renova o lock")
		local again = adapter:Load(KEY)
		T.eq(again.status, "ok")
		T.eq(again.data.wallet.coins, 42)
	end)

	T.test("adapter: dois servidores simulados nao abrem o mesmo perfil ao mesmo tempo", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		T.eq(serverA:Load(KEY).status, "new")
		serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 10 } })
		local writesBefore = backend.writes
		clock.now = 1100
		local attempt = serverB:Load(KEY)
		T.eq(attempt.status, "locked")
		T.eq(attempt.data, nil)
		T.eq(backend.writes, writesBefore, "o servidor bloqueado nao escreve nada")
		T.eq(stored(backend).session.jobId, "A")
	end)

	T.test("adapter: o lock expira em 420 segundos e o outro servidor assume", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		serverA:Load(KEY)
		serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 10 } })
		clock.now = 1000 + 419
		T.eq(serverB:Load(KEY).status, "locked")
		clock.now = 1000 + 421
		local takeover = serverB:Load(KEY)
		T.eq(takeover.status, "ok")
		T.eq(takeover.data.wallet.coins, 10)
		T.eq(stored(backend).session.jobId, "B")
	end)

	T.test("adapter: servidor que perdeu o lock nao sobrescreve o save do novo dono", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		serverA:Load(KEY)
		serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 10 } })
		clock.now = 2000
		serverB:Load(KEY)
		serverB:Save(KEY, { schemaVersion = 1, wallet = { coins = 500 } })
		local stale = serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 1 } })
		T.eq(stale.ok, false)
		T.eq(stale.reason, "lost_lock")
		T.eq(stored(backend).data.wallet.coins, 500)
	end)

	T.test("adapter: falha de carga nunca grava por cima do save existente", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local seed = newServer(backend, clock, "A")
		seed:Load(KEY)
		seed:Save(KEY, { schemaVersion = 1, wallet = { coins = 321 } }, true)
		local before = backend.writes

		local adapter, waits = newServer(backend, clock, "B", { maxAttempts = 3 })
		backend.failures.UpdateAsync = 99
		local result = adapter:Load(KEY)
		T.eq(result.status, "error")
		T.eq(result.data, nil)
		T.eq(backend.writes, before)
		T.eq(stored(backend).data.wallet.coins, 321)
		T.deepEq(waits, { 1, 2 }, "backoff exponencial entre as tentativas")

		backend.failures.UpdateAsync = 0
		T.eq(adapter:Load(KEY).data.wallet.coins, 321)
	end)

	T.test("adapter: retry com falhas injetadas acaba conseguindo", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter, waits = newServer(backend, clock, "A", { maxAttempts = 5 })
		backend.failures.UpdateAsync = 3
		T.eq(adapter:Load(KEY).status, "new")
		T.deepEq(waits, { 1, 2, 4 })

		backend.failures.UpdateAsync = 2
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 7 } }).ok, true)
		T.eq(stored(backend).data.wallet.coins, 7)
	end)

	T.test("adapter: save que esgota as tentativas devolve falha sem apagar o anterior", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A", { maxAttempts = 2 })
		adapter:Load(KEY)
		adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 1 } })
		backend.failures.UpdateAsync = 10
		local result = adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 2 } })
		T.eq(result.ok, false)
		T.eq(stored(backend).data.wallet.coins, 1)
	end)

	T.test("adapter: registro corrompido nao e sobrescrito", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		reader(backend):SetAsync(KEY, { weird = true })
		local adapter = newServer(backend, clock, "A")
		T.eq(adapter:Load(KEY).status, "error")
		T.deepEq(stored(backend), { weird = true })
	end)

	T.test("adapter: save com schema mais antigo que o gravado e recusado", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		adapter:Load(KEY)
		adapter:Save(KEY, { schemaVersion = 2, wallet = { coins = 9 } })
		local result = adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 1 } })
		T.eq(result.ok, false)
		T.eq(result.reason, "newer_schema")
	end)

	T.test("adapter: release libera o lock e mantem os dados", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		serverA:Load(KEY)
		serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 5 } })
		T.eq(serverA:Release(KEY).ok, true)
		T.eq(stored(backend).session, nil)
		T.eq(serverB:Load(KEY).data.wallet.coins, 5)
		-- Release de quem nao e dono nao mexe em nada.
		local before = backend.writes
		T.eq(serverA:Release(KEY).ok, true)
		T.eq(backend.writes, before)
		T.eq(stored(backend).session.jobId, "B")
	end)

	T.test("adapter: save com release solta o lock junto", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		adapter:Load(KEY)
		adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 5 } }, true)
		T.eq(stored(backend).session, nil)
		T.eq(stored(backend).data.wallet.coins, 5)
	end)

	T.test("adapter: Studio sem acesso as APIs cai para memoria e avisa", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local warnings = {}
		local adapter = newServer(backend, clock, "A", {
			studioMemoryFallback = true,
			warn = function(message)
				table.insert(warnings, message)
			end,
		})
		backend.failures.UpdateAsync = 1
		-- Troca a mensagem do erro injetado.
		local store = adapter._store
		local original = store.UpdateAsync
		function store:UpdateAsync(key, transform)
			local ok, err = pcall(original, self, key, transform)
			if not ok then
				error("403: StudioAccessToApisNotAllowed", 0)
			end
			return err
		end
		T.eq(adapter:Load(KEY).status, "new")
		T.eq(#warnings, 1)
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 3 } }).ok, true)
		T.eq(adapter:Load(KEY).data.wallet.coins, 3)
		T.eq(stored(backend), nil, "nada foi gravado no DataStore real")
	end)

	T.test("adapter: fora do Studio o erro de acesso nao ativa a memoria", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A", { maxAttempts = 1 })
		local store = adapter._store
		function store:UpdateAsync()
			error("403: StudioAccessToApisNotAllowed", 0)
		end
		T.eq(adapter:Load(KEY).status, "error")
	end)

	local REAL_STUDIO_ERROR = "403: Cannot write to DataStore from studio if API access is not enabled."

	local function failingStore(adapter, message)
		local store = adapter._store
		function store:UpdateAsync()
			error(message, 0)
		end
	end

	T.test("adapter: a mensagem real do Studio (403 API access) cai para memoria e avisa", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local warnings = {}
		local adapter = newServer(backend, clock, "A", {
			studioMemoryFallback = true,
			warn = function(message)
				table.insert(warnings, message)
			end,
		})
		failingStore(adapter, REAL_STUDIO_ERROR)
		T.eq(adapter:Load(KEY).status, "new")
		T.eq(#warnings, 1)
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 9 } }).ok, true)
		T.eq(adapter:Load(KEY).data.wallet.coins, 9)
		T.eq(stored(backend), nil, "nada foi gravado no DataStore real")
	end)

	T.test("adapter: variacoes de caixa e os textos antigos continuam reconhecidos no Studio", function()
		for _, message in
			{
				"403: CANNOT WRITE TO DATASTORE FROM STUDIO IF API ACCESS IS NOT ENABLED.",
				"Studio access to APIs is not allowed",
				"You must publish this place to the web to access DataStore.",
				"StudioAccessToApisNotAllowed",
			}
		do
			local adapter = newServer(
				Harness.newDataStoreBackend(),
				{ now = 1000 },
				"A",
				{ studioMemoryFallback = true }
			)
			failingStore(adapter, message)
			T.eq(adapter:Load(KEY).status, "new", message)
		end
	end)

	T.test("adapter: fora do Studio a mensagem real falha sem gravar", function()
		local backend = Harness.newDataStoreBackend()
		local adapter = newServer(backend, { now = 1000 }, "A", { maxAttempts = 1 })
		failingStore(adapter, REAL_STUDIO_ERROR)
		T.eq(adapter:Load(KEY).status, "error")
		T.eq(backend.writes, 0)
		T.eq(stored(backend), nil)
	end)

	T.test("adapter: erro comum (503) nao aciona o fallback no Studio", function()
		local backend = Harness.newDataStoreBackend()
		local warnings = {}
		local adapter = newServer(backend, { now = 1000 }, "A", {
			studioMemoryFallback = true,
			maxAttempts = 2,
			warn = function(message)
				table.insert(warnings, message)
			end,
		})
		failingStore(adapter, "503: DataStore request was throttled")
		T.eq(adapter:Load(KEY).status, "error")
		T.eq(#warnings, 0)
	end)

	T.test("adapter: operacoes na mesma chave rodam uma por vez", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		adapter:Load(KEY)

		local inflight, maxInflight = 0, 0
		local real = adapter._store
		adapter._store = {
			UpdateAsync = function(_, key, transform)
				inflight += 1
				maxInflight = math.max(maxInflight, inflight)
				local ok, result = pcall(real.UpdateAsync, real, key, transform)
				inflight -= 1
				if not ok then
					error(result, 0)
				end
				return result
			end,
		}

		local finished = {}
		for coins = 1, 3 do
			task.spawn(function()
				adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = coins } })
				table.insert(finished, coins)
			end)
		end
		for _ = 1, 30 do
			task.wait()
		end
		T.eq(maxInflight, 1, "nunca duas escritas ao mesmo tempo")
		T.deepEq(finished, { 1, 2, 3 })
		T.eq(stored(backend).data.wallet.coins, 3, "a ordem de chegada e preservada")
	end)

	T.test("adapter: a transformacao e reexecutada em conflito sem efeito colateral", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")
		backend.conflicts.UpdateAsync = 1
		T.eq(adapter:Load(KEY).status, "new")
		backend.conflicts.UpdateAsync = 1
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 8 } }).ok, true)
		backend.conflicts.UpdateAsync = 1
		local loaded = adapter:Load(KEY)
		T.eq(loaded.status, "ok")
		T.eq(loaded.data.wallet.coins, 8)
	end)

	T.test("adapter: erro depois da escrita aplicada (resultado desconhecido) se resolve no retry", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local adapter = newServer(backend, clock, "A")

		backend.failuresAfterWrite.UpdateAsync = 1
		local loaded = adapter:Load(KEY)
		T.eq(loaded.status, "new", "o lock tomado na tentativa que 'falhou' vale para o retry")
		T.eq(stored(backend).session.jobId, "A")

		backend.failuresAfterWrite.UpdateAsync = 1
		T.eq(adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 11 } }).ok, true)
		T.eq(stored(backend).data.wallet.coins, 11)

		-- Com release: a primeira tentativa solta o lock, o retry ve o lock solto e reconhece o resultado.
		backend.failuresAfterWrite.UpdateAsync = 1
		local result = adapter:Save(KEY, { schemaVersion = 1, wallet = { coins = 12 } }, true)
		T.eq(result.ok, true)
		T.eq(stored(backend).data.wallet.coins, 12)
		T.eq(stored(backend).session, nil)

		-- Release sozinho com resultado desconhecido.
		adapter:Load(KEY)
		backend.failuresAfterWrite.UpdateAsync = 1
		T.eq(adapter:Release(KEY).ok, true)
		T.eq(stored(backend).session, nil)
		T.eq(stored(backend).data.wallet.coins, 12)
	end)

	T.test("adapter: release com resultado desconhecido nao esconde a perda de lock real", function()
		local backend = Harness.newDataStoreBackend()
		local clock = { now = 1000 }
		local serverA = newServer(backend, clock, "A")
		local serverB = newServer(backend, clock, "B")
		serverA:Load(KEY)
		serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 1 } })
		clock.now += 500
		serverB:Load(KEY)
		serverB:Save(KEY, { schemaVersion = 1, wallet = { coins = 2 } })
		local result = serverA:Save(KEY, { schemaVersion = 1, wallet = { coins = 3 } }, true)
		T.eq(result.ok, false)
		T.eq(stored(backend).data.wallet.coins, 2)
	end)
end
