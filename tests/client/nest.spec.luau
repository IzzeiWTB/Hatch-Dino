-- Painel do ninho, GameEvent (openNest e offlineReward) e tela de recompensa offline, montados de verdade.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function named(root, name)
		local found = root:FindFirstChild(name, true)
		T.ok(found, `nao achei {name}`)
		return found
	end

	local function dino(id, speciesId, level, extra)
		local record = {
			id = id,
			speciesId = speciesId,
			level = level,
			xp = 0,
			individual = { hp = 5, attack = 4, defense = 3, speed = 6 },
			skillIds = {},
			obtainedAt = 0,
		}
		for key, value in extra or {} do
			record[key] = value
		end
		return record
	end

	local function setup()
		local sandbox = Harness.new()
		local env = sandbox.environment
		local root = env.Instance.new("Frame")
		root.Name = "Root"
		local function load(path)
			return sandbox.require(`{CLIENT}/{path}`)
		end
		local Store = load("Core/Store")
		local store = Store.new({ requestSnapshot = function() end })
		local clock = { now = 1000 }
		local requests = {}
		local net = {
			Request = function(_, action, payload, callback)
				table.insert(requests, { action = action, payload = payload, callback = callback })
				return `req{#requests}`
			end,
		}
		local navigation = { closed = 0 }
		function navigation.Close(self)
			self.closed += 1
		end

		local f = {
			sandbox = sandbox,
			env = env,
			root = root,
			load = load,
			store = store,
			clock = clock,
			requests = requests,
			net = net,
			navigation = navigation,
		}

		function f.state(overrides)
			local state = {
				wallet = { coins = 1000, gems = 0, food = 20 },
				dinos = {
					d1 = dino("d1", "mossling", 3),
					d2 = dino("d2", "cragjaw", 1),
					d3 = dino("d3", "solarex", 10, { nestId = "nest_1" }),
				},
				eggs = {},
				team = {},
				island = {
					tier = 1,
					expansions = {},
					decorations = {},
					nests = {
						nest_1 = { unlocked = true, lastCollectedAt = 900, dinoId = "d3" },
						nest_2 = { unlocked = true, lastCollectedAt = 900 },
						nest_3 = { unlocked = false, lastCollectedAt = 900 },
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
			for key, value in overrides or {} do
				state[key] = value
			end
			return state
		end
		function f.publish(overrides)
			store:ApplySnapshot({ version = 1, serverNow = clock.now, state = f.state(overrides) })
		end
		function f.patch(key, value)
			store:ApplyPatch({ version = store:GetVersion() + 1, serverNow = clock.now, patch = { [key] = value } })
		end
		function f.last()
			return requests[#requests]
		end
		function f.tick(seconds)
			clock.now += seconds
			sandbox.fakes.RunService.Heartbeat:Fire(seconds)
		end
		return f
	end

	local function newPanel(f)
		return f.load("UI/Screens/NestPanel").new({
			Parent = f.root,
			Store = f.store,
			Net = f.net,
			Navigation = f.navigation,
			GetServerTime = function()
				return f.clock.now
			end,
		})
	end

	-- NestPanel ----------------------------------------------------------------------------------------------

	T.test("nestpanel: carregando e ninho inexistente mostram mensagem", function()
		local f = setup()
		local panel = newPanel(f)
		panel:Show({ nestId = "nest_1" })
		T.eq(named(panel.Instance, "Message").Text, "Loading your nest...")
		T.eq(named(panel.Instance, "Occupied").Visible, false)
		f.publish()
		T.eq(named(panel.Instance, "Occupied").Visible, true)
		panel:Show({ nestId = "nest_99" })
		T.eq(named(panel.Instance, "Message").Text, "That nest isn't available.")
		T.eq(named(panel.Instance, "Occupied").Visible, false)
		panel:Show({ nestId = nil })
		T.eq(named(panel.Instance, "Message").Visible, true)
		panel:Destroy()
	end)

	T.test("nestpanel: ninho com dinossauro mostra producao e acumulado, coleta e retira", function()
		local f = setup()
		local Production = f.sandbox.require("ReplicatedStorage/Shared/Modules/Production")
		local Format = f.load("Core/Format")
		local panel = newPanel(f)
		f.publish()
		panel:Show({ nestId = "nest_1" })
		local instance = panel.Instance
		T.eq(instance.Panel.Title.Text, "Nest 1")
		T.eq(named(instance, "Name").Text, "Solarex")
		T.eq(named(instance, "Traits").Text, "Lv 10  -  Legendary")
		local rate = Production.rate("solarex", 10, 0)
		T.eq(named(instance, "Rate").Text, `{Format.rate(rate)} Coins/s`)
		T.ok(named(instance, "ModelHolder"):FindFirstChild("ModelView"))

		local function expectedStored()
			return Format.number(Production.pending(rate, 900, f.clock.now))
		end
		local capacity = Format.number(math.floor(rate * 3600))
		T.eq(named(instance, "Stored").Text, `Stored:  {expectedStored()} / {capacity}`)

		-- o acumulado cresce com o tempo, sem nenhum patch
		local before = named(instance, "Stored").Text
		f.tick(10)
		T.ok(named(instance, "Stored").Text ~= before)
		T.eq(named(instance, "Stored").Text, `Stored:  {expectedStored()} / {capacity}`)

		named(instance, "Collect").Activated:Fire()
		T.eq(f.last().action, "CollectNest")
		T.deepEq(f.last().payload, { nestId = "nest_1" })
		T.eq(named(instance, "Collect").Label.Text, "...")
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(named(instance, "Collect").Label.Text, "Collect")

		-- o servidor zera o acumulo: Collect fica desabilitado
		local state = f.state()
		state.island.nests.nest_1.lastCollectedAt = f.clock.now
		f.patch("island", state.island)
		T.eq(named(instance, "Stored").Text, `Stored:  0 / {capacity}`)
		local requests = #f.requests
		named(instance, "Collect").Activated:Fire()
		T.eq(#f.requests, requests, "nada a coletar")

		named(instance, "Remove").Activated:Fire()
		T.eq(f.last().action, "UnassignNest")
		T.deepEq(f.last().payload, { nestId = "nest_1" })
		f.last().callback({ requestId = "r", ok = false, code = "NEST_EMPTY" })
		T.eq(named(instance, "Remove").Label.Text, "Remove")

		instance.Panel.Close.Activated:Fire()
		T.eq(f.navigation.closed, 1)
		panel:Hide()
		f.tick(5) -- fechado: o relogio nao faz mais nada
		panel:Destroy()
	end)

	T.test("nestpanel: acumulo no teto mostra Full", function()
		local f = setup()
		local panel = newPanel(f)
		local state = f.state()
		state.island.nests.nest_1.lastCollectedAt = 1000 - 9999
		f.publish(state)
		panel:Show({ nestId = "nest_1" })
		T.eq(named(panel.Instance, "StoredBar").Label.Text, "Full")
		panel:Destroy()
	end)

	T.test("nestpanel: ninho vazio lista os dinossauros livres, os que mais rendem primeiro", function()
		local f = setup()
		local panel = newPanel(f)
		f.publish()
		panel:Show({ nestId = "nest_2" })
		local instance = panel.Instance
		T.eq(instance.Panel.Title.Text, "Nest 2")
		T.eq(named(instance, "Empty").Visible, true)
		T.eq(named(instance, "Occupied").Visible, false)
		local choices = named(instance, "Choices")
		T.eq(choices.d2.LayoutOrder, 1, "Cragjaw (Rare) rende mais")
		T.eq(choices.d1.LayoutOrder, 2)
		T.eq(choices:FindFirstChild("d3"), nil, "d3 ja esta em um ninho")

		choices.d2.Actions.Place.Activated:Fire()
		T.eq(f.last().action, "AssignNest")
		T.deepEq(f.last().payload, { dinoId = "d2", nestId = "nest_2" })
		T.eq(choices.d2.Actions.Place.Label.Text, "...")
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(choices.d2.Actions.Place.Label.Text, "Place")

		-- o servidor confirma: o painel passa a mostrar o dinossauro
		local state = f.state()
		state.dinos.d2.nestId = "nest_2"
		state.island.nests.nest_2.dinoId = "d2"
		f.patch("dinos", state.dinos)
		f.patch("island", state.island)
		T.eq(named(instance, "Occupied").Visible, true)
		T.eq(named(instance, "Name").Text, "Cragjaw")
		panel:Destroy()
	end)

	T.test("nestpanel: ninho vazio sem dinossauros livres avisa", function()
		local f = setup()
		local panel = newPanel(f)
		f.publish({ dinos = {} })
		panel:Show({ nestId = "nest_2" })
		T.eq(named(named(panel.Instance, "Empty"), "Title").Text, "You have no free dinos. Hatch an egg first!")
		panel:Destroy()
	end)

	T.test("nestpanel: ninho bloqueado mostra o preco e envia UnlockNest", function()
		local f = setup()
		local panel = newPanel(f)
		f.publish()
		panel:Show({ nestId = "nest_3" })
		T.eq(named(panel.Instance, "Locked").Visible, true)
		T.eq(named(panel.Instance, "Unlock").Label.Text, "Unlock for 500 Coins")
		named(panel.Instance, "Unlock").Activated:Fire()
		T.eq(f.last().action, "UnlockNest")
		T.deepEq(f.last().payload, { nestId = "nest_3" })
		f.last().callback({ requestId = "r", ok = false, code = "INSUFFICIENT_COINS" })
		T.eq(named(panel.Instance, "Unlock").Label.Text, "Unlock for 500 Coins")

		local state = f.state()
		state.island.nests.nest_3.unlocked = true
		f.patch("island", state.island)
		T.eq(named(panel.Instance, "Locked").Visible, false)
		T.eq(named(panel.Instance, "Empty").Visible, true)
		panel:Destroy()
	end)

	-- GameEvent e recompensa offline -------------------------------------------------------------------------

	T.test("gameevents: offlineReward valido abre a tela; formatos invalidos e outros tipos sao ignorados", function()
		local f = setup()
		local GameEventController = f.load("Controllers/GameEventController")
		local remote = { OnClientEvent = Harness.newSignal() }
		local shown = {}
		local Navigation = f.load("Controllers/NavigationController")
		local navigation = Navigation.new()
		local opened = {}
		navigation:Register("NestPanel", {
			Show = function(_, args)
				table.insert(opened, args)
			end,
			Hide = function() end,
		})
		local controller = GameEventController.new({
			GameEvent = remote,
			Navigation = navigation,
			OfflineReward = {
				Show = function(_, reward)
					table.insert(shown, reward)
				end,
			},
		})
		remote.OnClientEvent:Fire({ kind = "offlineReward", payload = { coins = 1234, seconds = 3600 } })
		T.eq(#shown, 1)
		T.eq(shown[1].coins, 1234)
		T.eq(shown[1].seconds, 3600)

		local invalid = {
			"texto",
			42,
			{},
			{ kind = "offlineReward" },
			{ kind = "offlineReward", payload = "x" },
			{ kind = "offlineReward", payload = { coins = "1", seconds = 5 } },
			{ kind = "offlineReward", payload = { coins = 5, seconds = "1" } },
			{ kind = "offlineReward", payload = { coins = 0 / 0, seconds = 5 } },
			{ kind = "offlineReward", payload = { coins = math.huge, seconds = 5 } },
			{ kind = "offlineReward", payload = { coins = 5, seconds = math.huge } },
			{ kind = "offlineReward", payload = { coins = 0, seconds = 5 } },
			{ kind = "offlineReward", payload = { coins = -5, seconds = 5 } },
			{ kind = "levelUp", payload = { coins = 5, seconds = 5 } },
			{ kind = 5, payload = {} },
		}
		for _, event in invalid do
			T.eq(controller:Handle(event), false)
		end
		remote.OnClientEvent:Fire(nil)
		T.eq(#shown, 1)

		-- tempo negativo (relogio estranho) vira zero
		T.eq(controller:Handle({ kind = "offlineReward", payload = { coins = 10, seconds = -9 } }), true)
		T.eq(shown[2].seconds, 0)

		-- openNest: so ninhos que existem na ilha e com payload no formato certo
		remote.OnClientEvent:Fire({ kind = "openNest", payload = { nestId = "nest_2" } })
		T.eq(#opened, 1)
		T.eq(opened[1].nestId, "nest_2")
		T.eq(navigation:GetCurrent(), "NestPanel")
		navigation:Close()
		for _, event in
			{
				{ kind = "openNest" },
				{ kind = "openNest", payload = {} },
				{ kind = "openNest", payload = { nestId = 5 } },
				{ kind = "openNest", payload = { nestId = "nest_99" } },
				{ kind = "openNest", payload = { nestId = "" } },
			}
		do
			T.eq(controller:Handle(event), false)
		end
		T.eq(#opened, 1)
		T.eq(navigation:GetCurrent(), nil)

		controller:Destroy()
		remote.OnClientEvent:Fire({ kind = "offlineReward", payload = { coins = 1, seconds = 1 } })
		remote.OnClientEvent:Fire({ kind = "openNest", payload = { nestId = "nest_1" } })
		T.eq(#shown, 2)
		T.eq(#opened, 1)
	end)

	T.test("gameevents: levelUp mostra toast e dispara o sinal GameEvent", function()
		local f = setup()
		local GameEventController = f.load("Controllers/GameEventController")
		local Navigation = f.load("Controllers/NavigationController")
		local remote = { OnClientEvent = Harness.newSignal() }
		local toasts = {}
		local controller = GameEventController.new({
			GameEvent = remote,
			Navigation = Navigation.new(),
			OfflineReward = { Show = function() end },
			Toast = {
				Show = function(_, text, _, __)
					table.insert(toasts, text)
				end,
			},
		})
		-- valido
		remote.OnClientEvent:Fire({
			kind = "levelUp",
			payload = { level = 5, dinoId = "abc-123" },
		})
		T.eq(#toasts, 1, "levelUp valido mostra toast")
		T.eq(toasts[1], "Level up! Now Lv 5")
		-- GameEvent signal deve ter sido disparado
		local signalFired = false
		controller.GameEvent:Connect(function(event)
			if event.kind == "levelUp" and event.payload.level == 6 then
				signalFired = true
			end
		end)
		remote.OnClientEvent:Fire({
			kind = "levelUp",
			payload = { level = 6, dinoId = "def-456" },
		})
		T.ok(signalFired)
		-- invalidos (nao devem mostrar toast)
		local invalid = {
			{ kind = "levelUp", payload = { level = 0 } },
			{ kind = "levelUp", payload = { level = -1, dinoId = "x" } },
			{ kind = "levelUp", payload = { level = 5 } },
			{ kind = "levelUp", payload = { level = 5, dinoId = 42 } },
			{ kind = "levelUp", payload = { level = math.huge, dinoId = "x" } },
			{ kind = "levelUp", payload = { level = math.huge - math.huge, dinoId = "x" } },
			{ kind = "levelUp" },
		}
		for _, event in invalid do
			T.eq(controller:Handle(event), false)
		end
		T.eq(#toasts, 2, "invalidos nao mostram toast")
		controller:Destroy()
	end)

	T.test("gameevents: openNest sem a tela registrada nao quebra", function()
		local f = setup()
		local GameEventController = f.load("Controllers/GameEventController")
		local Navigation = f.load("Controllers/NavigationController")
		local controller = GameEventController.new({
			GameEvent = { OnClientEvent = Harness.newSignal() },
			Navigation = Navigation.new(),
			OfflineReward = { Show = function() end },
		})
		T.eq(controller:Handle({ kind = "openNest", payload = { nestId = "nest_1" } }), false)
	end)

	T.test("offlinereward: mostra tempo fora e Coins, conta ate o valor e fecha em Collect", function()
		local f = setup()
		local OfflineReward = f.load("UI/Screens/OfflineReward")
		local GameEventController = f.load("Controllers/GameEventController")
		local screen = OfflineReward.new({ Parent = f.root })
		local remote = { OnClientEvent = Harness.newSignal() }
		GameEventController.new({
			GameEvent = remote,
			OfflineReward = screen,
			Navigation = f.load("Controllers/NavigationController").new(),
		})

		T.eq(screen:IsOpen(), false)
		remote.OnClientEvent:Fire({ kind = "offlineReward", payload = { coins = 12345, seconds = 7500 } })
		T.eq(screen:IsOpen(), true)
		T.eq(screen.Instance.Panel.Title.Text, "Welcome back!")
		T.eq(named(screen.Instance, "Away").Text, "You were away for 2h 05m")
		T.eq(named(screen.Instance, "Amount").Text, "0")

		Harness.wait(0.9)
		f.sandbox.fakes.RunService.Heartbeat:Fire(1)
		T.eq(named(screen.Instance, "Amount").Text, "12.3K")

		-- segundo evento com a tela aberta troca os valores
		remote.OnClientEvent:Fire({ kind = "offlineReward", payload = { coins = 80, seconds = 45 } })
		T.eq(named(screen.Instance, "Away").Text, "You were away for 45s")
		screen.Instance.Activated:Fire() -- o fundo nao fecha
		T.eq(screen:IsOpen(), true)
		named(screen.Instance, "Collect").Activated:Fire()
		T.eq(screen:IsOpen(), false)
		screen:Hide()
		screen:Destroy()
	end)
end
