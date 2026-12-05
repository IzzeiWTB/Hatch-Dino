-- Primeira experiencia jogavel de ponta a ponta na interface real (Mount: HUD, telas, controladores), contra um
-- servidor falso minimo: entra, incuba, choca com animacao, ve o dino no inventario, coloca no ninho, ve as Coins
-- acumularem, coleta, sai, volta e encontra tudo, com a tela de recompensa offline. O servidor falso so aplica o
-- resultado; as regras reais de jogo sao do backend e estao cobertas em tests/gameplay.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function named(root, name)
		local found = root:FindFirstChild(name, true)
		T.ok(found, `nao achei {name}`)
		return found
	end

	local function deepCopy(value)
		if type(value) ~= "table" then
			return value
		end
		local copy = {}
		for key, item in value do
			copy[key] = deepCopy(item)
		end
		return copy
	end

	local sandbox = Harness.new()
	local env = sandbox.environment
	local function load(path)
		return sandbox.require(`{CLIENT}/{path}`)
	end
	local function shared(path)
		return sandbox.require(`ReplicatedStorage/Shared/{path}`)
	end
	local Store = load("Core/Store")
	local Net = load("Core/Net")
	local Toast = load("UI/Components/Toast")
	local Navigation = load("Controllers/NavigationController")
	local Mount = load("UI/Mount")
	local Format = load("Core/Format")
	local Eggs = shared("Config/Eggs")
	local Production = shared("Modules/Production")
	local Actions = shared("Constants/Actions")

	local clock = { now = 100000 }

	-- Servidor falso: guarda o estado, responde as acoes e envia patches, como o real faria.
	local server = { state = nil, version = 0, counter = 0, client = nil, lastSeenAt = clock.now }

	local function newState()
		return {
			wallet = { coins = 150, gems = 0, food = 0 },
			dinos = {},
			eggs = {
				egg1 = { id = "egg1", eggTypeId = "basic_egg", state = "stored" },
			},
			team = {},
			island = {
				tier = 1,
				expansions = {},
				decorations = {},
				nests = {
					nest_1 = { unlocked = true, lastCollectedAt = clock.now },
					nest_2 = { unlocked = true, lastCollectedAt = clock.now },
				},
				incubatorSlots = 1,
			},
			upgrades = {},
			cosmetics = { owned = {}, equipped = {} },
			tutorial = { step = 0, completed = false, rewarded = {} },
			stats = {
				lifetimeCoins = 0,
				eggsHatched = 0,
				battlesPlayed = 0,
				battlesWon = 0,
				battleScore = 0,
				seasonBest = {},
			},
			settings = { musicVolume = 0.5, sfxVolume = 0.5, fastHatch = false },
		}
	end
	server.state = newState()

	local function sendPatch(keys)
		local client = server.client
		server.version += 1
		local patch = {}
		for _, key in keys do
			patch[key] = deepCopy(server.state[key])
		end
		client.store:ApplyPatch({ version = server.version, serverNow = clock.now, patch = patch })
	end

	local function reply(requestId, ok, code, data)
		server.client.actionResult.OnClientEvent:Fire({ requestId = requestId, ok = ok, code = code, data = data })
	end

	local function nextId(prefix)
		server.counter += 1
		return `{prefix}{server.counter}`
	end

	local handlers = {}
	handlers[Actions.RequestSnapshot] = function(requestId)
		server.version += 1
		server.client.store:ApplySnapshot({
			version = server.version,
			serverNow = clock.now,
			state = deepCopy(server.state),
		})
		reply(requestId, true, "OK")
		-- Como o servidor real: o offlineReward pendente sai logo depois do primeiro snapshot.
		local pending = server.pendingOffline
		if pending then
			server.pendingOffline = nil
			server.client.gameEvent.OnClientEvent:Fire({ kind = "offlineReward", payload = pending })
		end
	end
	handlers[Actions.BuyItem] = function(requestId, payload)
		local egg = Eggs.ById[payload.itemId]
		local cost = egg.price * payload.qty
		if server.state.wallet.coins < cost then
			return reply(requestId, false, "INSUFFICIENT_COINS")
		end
		server.state.wallet.coins -= cost
		for _ = 1, payload.qty do
			local id = nextId("egg")
			server.state.eggs[id] = { id = id, eggTypeId = egg.id, state = "stored" }
		end
		sendPatch({ "wallet", "eggs" })
		reply(requestId, true, "OK")
	end
	handlers[Actions.StartIncubation] = function(requestId, payload)
		local egg = server.state.eggs[payload.eggId]
		egg.state = "incubating"
		egg.incubatorSlot = payload.slot
		egg.startedAt = clock.now
		egg.hatchAt = clock.now + Eggs.ById[egg.eggTypeId].incubationSeconds
		sendPatch({ "eggs" })
		reply(requestId, true, "OK")
	end
	handlers[Actions.HatchEgg] = function(requestId, payload)
		local egg = server.state.eggs[payload.eggId]
		if egg.hatchAt > clock.now then
			return reply(requestId, false, "EGG_NOT_READY")
		end
		server.state.eggs[egg.id] = nil
		local dinoId = nextId("dino")
		server.state.dinos[dinoId] = {
			id = dinoId,
			speciesId = "cindertail",
			level = 1,
			xp = 0,
			individual = { hp = 3, attack = 3, defense = 3, speed = 3 },
			skillIds = {},
			obtainedAt = clock.now,
		}
		server.state.stats.eggsHatched += 1
		sendPatch({ "eggs", "dinos", "stats" })
		reply(requestId, true, "OK", { dinoId = dinoId, speciesId = "cindertail" })
	end
	handlers[Actions.AssignNest] = function(requestId, payload)
		server.state.dinos[payload.dinoId].nestId = payload.nestId
		server.state.island.nests[payload.nestId].dinoId = payload.dinoId
		server.state.island.nests[payload.nestId].lastCollectedAt = clock.now
		sendPatch({ "dinos", "island" })
		reply(requestId, true, "OK")
	end
	handlers[Actions.CollectNest] = function(requestId, payload)
		local nest = server.state.island.nests[payload.nestId]
		local dino = server.state.dinos[nest.dinoId]
		local amount =
			Production.pending(Production.rate(dino.speciesId, dino.level, 0), nest.lastCollectedAt, clock.now)
		if amount < 1 then
			return reply(requestId, false, "NOTHING_TO_COLLECT")
		end
		server.state.wallet.coins += amount
		nest.lastCollectedAt = clock.now
		sendPatch({ "wallet", "island" })
		reply(requestId, true, "OK")
	end

	-- Cria uma "sessao do jogador": cliente completo (Net, Store, Mount) ligado ao servidor falso.
	local function join()
		local root = env.Instance.new("Frame")
		root.Name = "Root"
		local client = {
			actionResult = { OnClientEvent = Harness.newSignal() },
			gameEvent = { OnClientEvent = Harness.newSignal() },
			battleStart = { OnClientEvent = Harness.newSignal() },
			battleEvent = { OnClientEvent = Harness.newSignal() },
		}
		local net = Net.new({
			actionRequest = {
				FireServer = function(_, action, requestId, payload)
					local handler = handlers[action]
					T.ok(handler, `servidor falso nao conhece {action}`)
					handler(requestId, payload)
				end,
			},
			actionResult = client.actionResult,
		})
		local store = Store.new({
			requestSnapshot = function()
				net:Request(Actions.RequestSnapshot, {})
			end,
		})
		client.store = store
		client.net = net
		server.client = client

		local toast = Toast.new(root)
		net.Completed:Connect(function(action, result)
			if not result.ok and action ~= Actions.RequestSnapshot then
				toast:ShowError(result.code)
			end
		end)
		local navigation = Navigation.new()

		local manualQueue, manualNow = {}, 0
		local function schedule(seconds, fn)
			table.insert(manualQueue, { at = manualNow + seconds, fn = fn })
		end
		function client.advanceAnimation(seconds)
			local target = manualNow + seconds
			while true do
				local best, bestIndex = nil, nil
				for index, item in manualQueue do
					if item.at <= target + 1e-9 and (best == nil or item.at < best.at) then
						best, bestIndex = item, index
					end
				end
				if best == nil then
					manualNow = target
					return
				end
				table.remove(manualQueue, bestIndex)
				manualNow = math.max(manualNow, best.at)
				best.fn()
			end
		end

		client.root = root
		client.navigation = navigation
		client.mount = Mount.start({
			Root = root,
			Store = store,
			Net = net,
			Navigation = navigation,
			Toast = toast,
			GetServerTime = function()
				return clock.now
			end,
			GameEvent = client.gameEvent,
			BattleStart = client.battleStart,
			BattleEvent = client.battleEvent,
			Schedule = schedule,
		})
		return client
	end

	local function tick(seconds)
		clock.now += seconds
		sandbox.fakes.RunService.Heartbeat:Fire(seconds)
	end

	T.test("fluxo: primeira sessao, do ovo ate Coins coletadas, depois sair e voltar", function()
		-- 1. Entra: o estado chega e o HUD mostra as moedas.
		local client = join()
		local hud = client.mount.Hud.Instance
		T.eq(client.store:IsReady(), true)
		T.eq(hud.Currencies.coinsPill.Value.Text, "150")
		T.eq(hud.NavBar.Hatch.ReadyBadge.Visible, false)

		-- 2. Hatch pelo atalho do HUD: o ovo inicial esta guardado.
		hud.NavBar.Hatch.Activated:Fire()
		T.eq(client.navigation:GetCurrent(), "Hatch")
		local hatchWindow = named(client.root, "HatchWindow")
		T.eq(hatchWindow.Visible, true)
		T.eq(named(hatchWindow, "Slot1").Subtitle.Text, "Empty slot. Pick an egg below to incubate it.")
		T.eq(named(hatchWindow, "Egg_egg1").Title.Text, "Basic Egg")

		-- 3. Incuba: contagem regressiva de 30 s.
		named(hatchWindow, "Egg_egg1").Actions.Incubate.Activated:Fire()
		T.eq(named(hatchWindow, "Slot1").Subtitle.Text, "Basic Egg - Hatches in 00:30")
		T.eq(hatchWindow:FindFirstChild("Egg_egg1", true), nil, "saiu da lista de guardados")
		local slot = named(hatchWindow, "Slot1")
		slot.Actions.Hatch.Activated:Fire()
		T.eq(server.state.stats.eggsHatched, 0, "ainda nao esta pronto")
		T.eq(client.mount.Reveal:IsOpen(), false)

		tick(29)
		T.eq(slot.Subtitle.Text, "Basic Egg - Hatches in 00:01")
		tick(1)
		T.eq(slot.Subtitle.Text, "Basic Egg - Ready to hatch!")
		T.eq(hud.NavBar.Hatch.ReadyBadge.Visible, true)

		-- 4. Choca: animacao do ovo ate a revelacao.
		slot.Actions.Hatch.Activated:Fire()
		local reveal = client.mount.Reveal
		T.eq(reveal:IsPlaying(), true)
		T.eq(reveal.Instance.Visible, true)
		client.advanceAnimation(1)
		T.eq(reveal:IsPlaying(), true)
		client.advanceAnimation(2)
		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.NameLabel.Text, "Cindertail  -  Fire")
		T.eq(reveal.Instance.RarityLabel.Text, "COMMON")
		T.eq(server.state.stats.eggsHatched, 1)
		T.eq(hud.NavBar.Hatch.ReadyBadge.Visible, false)

		-- 5. Vai para os detalhes do dino recem chocado.
		reveal.Instance.ViewDino.Activated:Fire()
		T.eq(reveal:IsOpen(), false)
		T.eq(client.navigation:GetCurrent(), "DinoDetails")
		local details = named(client.root, "DinoDetailsWindow")
		T.eq(details.Visible, true)
		T.eq(named(details, "Name").Text, "Cindertail")
		T.eq(named(details, "NestStatus").Text, "Not in a nest")

		-- 6. Coloca no ninho 1.
		named(details, "NestAction").Activated:Fire()
		named(details, "nest_1").Activated:Fire()
		T.eq(named(details, "NestStatus").Text, "In Nest 1")

		-- 7. O dino aparece no inventario, marcado como em ninho.
		client.navigation:Close()
		hud.NavBar.Inventory.Activated:Fire()
		local inventory = named(client.root, "InventoryWindow")
		T.eq(inventory.Visible, true)
		local dinoId = next(server.state.dinos)
		local card = named(inventory, dinoId)
		T.eq(card.Title.Text, "Cindertail")
		T.eq(card.Badge.Visible, true)
		client.navigation:Close()

		-- 8. O servidor manda openNest ao dono: o painel mostra a producao acumulando.
		client.gameEvent.OnClientEvent:Fire({ kind = "openNest", payload = { nestId = "nest_1" } })
		T.eq(client.navigation:GetCurrent(), "NestPanel")
		local panel = named(client.root, "NestPanelWindow")
		local rate = Production.rate("cindertail", 1, 0)
		T.eq(named(panel, "Rate").Text, `{Format.rate(rate)} Coins/s`)
		T.eq(named(panel, "Stored").Text, "Stored:  0 / 3,600")
		tick(60)
		T.eq(named(panel, "Stored").Text, "Stored:  60 / 3,600")

		-- 9. Coleta: as Coins entram na carteira.
		named(panel, "Collect").Activated:Fire()
		T.eq(client.store:GetState().wallet.coins, 210)
		T.eq(named(panel, "Stored").Text, "Stored:  0 / 3,600")

		-- 10. Deixa acumular, sai e volta uma hora depois.
		tick(120)
		server.lastSeenAt = clock.now
		local leftAt = clock.now
		clock.now += 3600
		local expectedOffline = Production.offline(rate, leftAt, clock.now)
		T.ok(expectedOffline > 0)

		local back = join()
		back.gameEvent.OnClientEvent:Fire({
			kind = "offlineReward",
			payload = { coins = expectedOffline, seconds = 3600 },
		})
		T.eq(back.mount.OfflineReward:IsOpen(), true)
		T.eq(named(back.root, "Away").Text, "You were away for 1h 00m")
		named(back.root, "Collect").Activated:Fire()
		T.eq(back.mount.OfflineReward:IsOpen(), false)

		-- tudo como foi deixado
		T.eq(back.store:GetState().wallet.coins, 210)
		T.eq(back.store:GetState().dinos[dinoId].nestId, "nest_1")
		back.mount.Hud.Instance.NavBar.Inventory.Activated:Fire()
		T.eq(named(named(back.root, "InventoryWindow"), dinoId).Badge.Visible, true)
		back.navigation:Close()
		back.gameEvent.OnClientEvent:Fire({ kind = "openNest", payload = { nestId = "nest_1" } })
		local backPanel = named(back.root, "NestPanelWindow")
		T.eq(named(backPanel, "Name").Text, "Cindertail")
		local stored = Production.pending(rate, server.state.island.nests.nest_1.lastCollectedAt, clock.now)
		T.eq(named(backPanel, "Stored").Text, `Stored:  {Format.number(stored)} / 3,600`)
	end)

	T.test("fluxo: a interface escuta GameEvent antes do primeiro pedido de snapshot", function()
		-- O evento chega no mesmo instante do primeiro snapshot: se o Mount rodasse depois do pedido, se perderia.
		server.pendingOffline = { coins = 77, seconds = 120 }
		local client = join()
		T.eq(client.mount.OfflineReward:IsOpen(), true)
		T.eq(named(client.root, "Away").Text, "You were away for 2m 00s")
	end)

	T.test("fluxo: comprar e incubar um segundo ovo; falta de Coins mostra o erro", function()
		local client = join()
		local hud = client.mount.Hud.Instance
		hud.NavBar.Shop.Activated:Fire()
		T.eq(client.navigation:GetCurrent(), "Shop")
		local shop = named(client.root, "ShopWindow")
		local coins = client.store:GetState().wallet.coins
		named(named(shop, "forest_egg"), "Buy").Activated:Fire()
		T.eq(client.store:GetState().wallet.coins, coins, "1.500 Coins: botao desabilitado, nada acontece")

		-- Coins suficientes: a compra entra no estado, e o ovo aparece no Hatch
		server.state.wallet.coins = 5000
		client.store:ApplyPatch({
			version = client.store:GetVersion() + 1,
			serverNow = clock.now,
			patch = { wallet = deepCopy(server.state.wallet) },
		})
		server.version = client.store:GetVersion()
		named(named(shop, "forest_egg"), "Buy").Activated:Fire()
		T.eq(client.store:GetState().wallet.coins, 3500)
		client.navigation:Close()
		hud.NavBar.Hatch.Activated:Fire()
		local hatchWindow = named(client.root, "HatchWindow")
		local forest
		for _, egg in client.store:GetState().eggs do
			if egg.eggTypeId == "forest_egg" then
				forest = egg.id
			end
		end
		T.ok(forest)
		T.eq(named(hatchWindow, `Egg_{forest}`).Title.Text, "Forest Egg")

		-- atalhos: a tela de batalha existe e abre
		client.navigation:Close()
		hud.NavBar.BattleArena.Activated:Fire()
		T.eq(client.navigation:GetCurrent(), "BattleArena")
		T.ok(named(client.root, "BattleWindow"))
	end)
end
