-- Hatch (incubadora, ovos, compra), animacao de abertura e Shop, montados de verdade e percorridos em todos os estados.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function named(root, name)
		local found = root:FindFirstChild(name, true)
		T.ok(found, `nao achei {name}`)
		return found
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
		local toasts = {}
		local toast = {
			Show = function(_, text, kind)
				table.insert(toasts, { text = text, kind = kind })
			end,
		}
		local odds = {
			shown = {},
			Show = function(self, eggTypeId)
				table.insert(self.shown, eggTypeId)
			end,
		}
		local navigation = { closed = 0 }
		function navigation.Close(self)
			self.closed += 1
		end

		local fixture = {
			sandbox = sandbox,
			root = root,
			load = load,
			store = store,
			clock = clock,
			requests = requests,
			net = net,
			toasts = toasts,
			toast = toast,
			odds = odds,
			navigation = navigation,
		}

		function fixture.state(overrides)
			local state = {
				wallet = { coins = 1000, gems = 0, food = 20 },
				dinos = {},
				eggs = {
					e1 = {
						id = "e1",
						eggTypeId = "basic_egg",
						state = "incubating",
						incubatorSlot = 1,
						startedAt = 960,
						hatchAt = 990,
					},
					e2 = { id = "e2", eggTypeId = "forest_egg", state = "stored" },
				},
				team = {},
				island = {
					tier = 1,
					expansions = {},
					decorations = {},
					nests = {
						nest_1 = { unlocked = true, lastCollectedAt = 900 },
						nest_2 = { unlocked = true, lastCollectedAt = 900 },
						nest_3 = { unlocked = false, lastCollectedAt = 900 },
					},
					incubatorSlots = 2,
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

		function fixture.publish(overrides)
			store:ApplySnapshot({ version = 1, serverNow = clock.now, state = fixture.state(overrides) })
		end

		function fixture.patch(key, value)
			store:ApplyPatch({ version = store:GetVersion() + 1, serverNow = clock.now, patch = { [key] = value } })
		end

		function fixture.last()
			return requests[#requests]
		end

		function fixture.tick(seconds)
			clock.now += seconds
			sandbox.fakes.RunService.Heartbeat:Fire(seconds)
		end

		return fixture
	end

	-- Agendador manual para a animacao de abertura.
	local function newScheduler()
		local queue = {}
		local now = 0
		local function schedule(seconds, fn)
			table.insert(queue, { at = now + seconds, fn = fn })
		end
		-- Cada passo roda no instante em que venceu, como no relogio real, e o que ele agenda parte dali.
		local function advance(seconds)
			local target = now + seconds
			while true do
				local best, bestIndex = nil, nil
				for index, item in queue do
					if item.at <= target + 1e-9 and (best == nil or item.at < best.at) then
						best, bestIndex = item, index
					end
				end
				if best == nil then
					now = target
					return
				end
				table.remove(queue, bestIndex)
				now = math.max(now, best.at)
				best.fn()
			end
		end
		return schedule, advance
	end

	local function visibleCracks(reveal)
		local shell = reveal.Instance.Stage.EggHolder.EggIcon.Shell
		local count = 0
		for _, child in shell:GetChildren() do
			if string.sub(child.Name, 1, 5) == "Crack" and child.Visible then
				count += 1
			end
		end
		return count
	end

	local function countSparks(reveal)
		local count = 0
		for _, child in reveal.Instance.Stage:GetChildren() do
			if child.Name == "Spark" then
				count += 1
			end
		end
		return count
	end

	-- HatchReveal --------------------------------------------------------------------------------------------

	T.test("reveal: sequencia completa, do ovo a revelacao com raridade", function()
		local f = setup()
		local HatchReveal = f.load("UI/Screens/HatchReveal")
		local schedule, advance = newScheduler()
		local closed = {}
		local reveal = HatchReveal.new({
			Parent = f.root,
			Schedule = schedule,
			OnClosed = function(result)
				table.insert(closed, result)
			end,
		})
		T.eq(reveal.Instance.Visible, false)
		T.eq(reveal:IsOpen(), false)

		reveal:Play({ speciesId = "worldroot", eggTypeId = "volcano_egg", dinoId = "d9" })
		T.eq(reveal.Instance.Visible, true)
		T.eq(reveal:IsPlaying(), true)
		T.eq(reveal.Instance.Skip.Visible, true)
		T.eq(reveal.Instance.Fast.Visible, true)
		T.eq(reveal.Instance.Continue.Visible, false)
		T.eq(reveal.Instance.RarityLabel.Visible, false)
		T.eq(visibleCracks(reveal), 0)

		advance(0.8)
		local first = visibleCracks(reveal)
		T.ok(first > 0, "primeira rachadura")
		advance(0.6)
		T.ok(visibleCracks(reveal) > first, "segunda rachadura")
		advance(0.6)
		T.ok(visibleCracks(reveal) >= 7, "terceira rachadura")
		T.eq(reveal:IsPlaying(), true)
		advance(0.7)

		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.RarityLabel.Text, "LEGENDARY")
		T.eq(reveal.Instance.RarityLabel.Visible, true)
		T.eq(reveal.Instance.NameLabel.Text, "Worldroot  -  Nature")
		T.eq(reveal.Instance.Stage.DinoHolder.Visible, true)
		T.eq(reveal.Instance.Stage.EggHolder.Visible, false)
		T.ok(reveal.Instance.Stage.DinoHolder:FindFirstChild("ModelView"))
		T.eq(reveal.Instance.Continue.Visible, true)
		T.eq(reveal.Instance.ViewDino.Visible, true)
		T.eq(reveal.Instance.Skip.Visible, false)
		T.eq(countSparks(reveal), 20)

		reveal.Instance.Continue.Activated:Fire()
		T.eq(reveal.Instance.Visible, false)
		T.eq(reveal:IsOpen(), false)
		T.eq(#closed, 1)
		T.eq(closed[1].speciesId, "worldroot")
		T.eq(closed[1].dinoId, "d9")
		reveal:Close()
		T.eq(#closed, 1, "fechar de novo nao repete")
		reveal:Destroy()
	end)

	T.test("reveal: Fast encurta a animacao e Skip revela na hora", function()
		local f = setup()
		local HatchReveal = f.load("UI/Screens/HatchReveal")
		local schedule, advance = newScheduler()
		local reveal = HatchReveal.new({ Parent = f.root, Schedule = schedule })

		reveal:Play({ speciesId = "mossling", eggTypeId = "basic_egg", fast = true })
		T.eq(reveal.Instance.Fast.Label.Text, "Fast: On")
		advance(2.4 * HatchReveal.FAST_FACTOR - 0.05)
		T.eq(reveal:IsPlaying(), true)
		advance(0.1)
		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.RarityLabel.Text, "COMMON")
		T.eq(countSparks(reveal), 6)
		T.eq(reveal.Instance.ViewDino.Visible, false, "sem dinoId nao oferece View dino")

		reveal:Close()
		reveal:Play({ speciesId = "cragjaw", eggTypeId = "forest_egg" })
		T.eq(reveal.Instance.Fast.Label.Text, "Fast: Off")
		advance(0.8)
		T.eq(reveal:IsPlaying(), true)
		reveal.Instance.Skip.Activated:Fire()
		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.RarityLabel.Text, "RARE")
		T.eq(reveal.Instance.NameLabel.Text, "Cragjaw  -  Earth")
		reveal:Skip() -- ja revelado: nao faz nada
		advance(10) -- callbacks antigos nao quebram nada
		T.eq(countSparks(reveal), 10)
		reveal:Close()
	end)

	T.test("reveal: nova animacao ignora os passos agendados da anterior", function()
		local f = setup()
		local HatchReveal = f.load("UI/Screens/HatchReveal")
		local schedule, advance = newScheduler()
		local reveal = HatchReveal.new({ Parent = f.root, Schedule = schedule })
		reveal:Play({ speciesId = "solarex", eggTypeId = "volcano_egg" })
		advance(1.5)
		reveal:Play({ speciesId = "mossling", eggTypeId = "basic_egg" })
		advance(1) -- passos da primeira cairiam aqui
		T.eq(reveal:IsPlaying(), true)
		advance(1.5)
		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.NameLabel.Text, "Mossling  -  Nature")
		reveal:Close()
		-- Fechar no meio cancela a revelacao.
		reveal:Play({ speciesId = "solarex", eggTypeId = "volcano_egg" })
		advance(1)
		reveal:Close()
		advance(10)
		T.eq(reveal.Instance.Visible, false)
		T.eq(reveal.Instance.RarityLabel.Visible, false)
		reveal:Destroy()
	end)

	T.test("reveal: botoes Fast e View dino avisam o dono; especie desconhecida nao quebra", function()
		local f = setup()
		local HatchReveal = f.load("UI/Screens/HatchReveal")
		local schedule, advance = newScheduler()
		local fast, viewed, closed = {}, {}, 0
		local reveal = HatchReveal.new({
			Parent = f.root,
			Schedule = schedule,
			OnFastChanged = function(value)
				table.insert(fast, value)
			end,
			OnViewDino = function(id)
				table.insert(viewed, id)
			end,
			OnClosed = function()
				closed += 1
			end,
		})
		reveal:Play({ speciesId = "nao_existe", eggTypeId = "ovo_novo", dinoId = "d1" })
		reveal.Instance.Fast.Activated:Fire()
		reveal.Instance.Fast.Activated:Fire()
		T.deepEq(fast, { true, false })
		reveal:SetFast(true)
		advance(1.4) -- o primeiro passo ja estava agendado em velocidade normal; os demais encurtam
		T.eq(reveal:IsPlaying(), false)
		T.eq(reveal.Instance.NameLabel.Text, "nao_existe  -  Unknown")
		T.eq(reveal.Instance.RarityLabel.Text, "COMMON")
		reveal.Instance.ViewDino.Activated:Fire()
		T.deepEq(viewed, { "d1" })
		T.eq(closed, 1)
		T.eq(reveal.Instance.Visible, false)
		reveal:Destroy()
	end)

	T.test("reveal: usa o agendador padrao quando nao e injetado", function()
		local f = setup()
		local reveal = f.load("UI/Screens/HatchReveal").new({ Parent = f.root })
		reveal:Play({ speciesId = "mossling", eggTypeId = "basic_egg" })
		reveal:Skip()
		T.eq(reveal:IsPlaying(), false)
		reveal:Close()
		reveal:Destroy()
	end)

	-- Hatch ---------------------------------------------------------------------------------------------------

	local function newHatch(f)
		local Hatch = f.load("UI/Screens/Hatch")
		local reveal = {
			plays = {},
			Play = function(self, options)
				table.insert(self.plays, options)
			end,
		}
		local hatch = Hatch.new({
			Parent = f.root,
			Store = f.store,
			Net = f.net,
			Navigation = f.navigation,
			Toast = f.toast,
			Odds = f.odds,
			Reveal = reveal,
			GetServerTime = function()
				return f.clock.now
			end,
		})
		return hatch, reveal
	end

	T.test("hatch: carregando mostra aviso e nenhuma linha", function()
		local f = setup()
		local hatch = newHatch(f)
		hatch:Show()
		T.eq(named(hatch.Instance, "Loading").Visible, true)
		T.eq(hatch.Instance:FindFirstChild("Slot1", true), nil)
		f.publish()
		T.eq(named(hatch.Instance, "Loading").Visible, false)
		T.ok(named(hatch.Instance, "Slot1"))
		hatch:Hide()
		hatch:Destroy()
	end)

	T.test("hatch: ovo pronto abre, resultado do servidor vai para a animacao", function()
		local f = setup()
		local hatch, reveal = newHatch(f)
		f.publish()
		hatch:Show()
		local slot1 = named(hatch.Instance, "Slot1")
		T.eq(slot1.Subtitle.Text, "Basic Egg - Ready to hatch!")
		T.eq(named(hatch.Instance, "Slot2").Subtitle.Text, "Empty slot. Pick an egg below to incubate it.")

		slot1.Actions.Hatch.Activated:Fire()
		T.eq(#f.requests, 1)
		T.eq(f.last().action, "HatchEgg")
		T.deepEq(f.last().payload, { eggId = "e1" })
		T.eq(slot1.Actions.Hatch.Label.Text, "...")
		slot1.Actions.Hatch.Activated:Fire()
		T.eq(#f.requests, 1, "botao carregando nao envia de novo")

		f.last().callback({ requestId = "r", ok = true, code = "OK", data = { dinoId = "d9", speciesId = "solarex" } })
		T.eq(slot1.Actions.Hatch.Label.Text, "Hatch!")
		T.eq(#reveal.plays, 1)
		T.eq(reveal.plays[1].speciesId, "solarex")
		T.eq(reveal.plays[1].dinoId, "d9")
		T.eq(reveal.plays[1].eggTypeId, "basic_egg")
		T.eq(reveal.plays[1].fast, false)

		-- settings.fastHatch acelera a animacao
		f.patch("settings", { musicVolume = 0.5, sfxVolume = 0.5, fastHatch = true })
		named(hatch.Instance, "Slot1").Actions.Hatch.Activated:Fire()
		f.last()
			.callback({ requestId = "r", ok = true, code = "OK", data = { dinoId = "d10", speciesId = "mossling" } })
		T.eq(reveal.plays[2].fast, true)
		hatch:Destroy()
	end)

	T.test("hatch: falha do servidor ou resposta sem especie nao inicia a animacao", function()
		local f = setup()
		local hatch, reveal = newHatch(f)
		f.publish()
		hatch:Show()
		local button = named(hatch.Instance, "Slot1").Actions.Hatch
		button.Activated:Fire()
		f.last().callback({ requestId = "r", ok = false, code = "EGG_NOT_READY" })
		T.eq(button.Label.Text, "Hatch!")
		button.Activated:Fire()
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		button.Activated:Fire()
		f.last().callback({ requestId = "r", ok = true, code = "OK", data = { speciesId = 5 } })
		T.eq(#reveal.plays, 0)
		button.Activated:Fire()
		f.last().callback({ requestId = "r", ok = false, code = "CLIENT_TIMEOUT" })
		T.eq(button.Label.Text, "Hatch!")
		hatch:Destroy()
	end)

	T.test("hatch: contagem regressiva muda sozinha e libera o botao quando chega a hora", function()
		local f = setup()
		local hatch = newHatch(f)
		local eggs = f.state().eggs
		eggs.e1.hatchAt = 1020
		f.publish({ eggs = eggs })
		hatch:Show()
		local slot1 = named(hatch.Instance, "Slot1")
		T.eq(slot1.Subtitle.Text, "Basic Egg - Hatches in 00:20")
		slot1.Actions.Hatch.Activated:Fire()
		T.eq(#f.requests, 0, "ovo que nao esta pronto nao envia pedido")
		f.tick(5)
		T.eq(slot1.Subtitle.Text, "Basic Egg - Hatches in 00:15")
		f.tick(15)
		T.eq(slot1.Subtitle.Text, "Basic Egg - Ready to hatch!")
		slot1.Actions.Hatch.Activated:Fire()
		T.eq(#f.requests, 1)
		hatch:Hide()
		local before = slot1.Subtitle.Text
		f.tick(100)
		T.eq(slot1.Subtitle.Text, before, "fechada, a contagem para")
		hatch:Destroy()
	end)

	T.test("hatch: incubar usa a primeira vaga livre; sem vaga avisa e nao envia", function()
		local f = setup()
		local hatch = newHatch(f)
		f.publish()
		hatch:Show()
		local row = named(hatch.Instance, "Egg_e2")
		T.eq(row.Title.Text, "Forest Egg")
		T.eq(row.Subtitle.Text, "Incubation: 5m 00s")
		row.Actions.Incubate.Activated:Fire()
		T.eq(f.last().action, "StartIncubation")
		T.deepEq(f.last().payload, { eggId = "e2", slot = 2 })
		f.last().callback({ requestId = "r", ok = true, code = "OK" })

		-- servidor confirma: as duas vagas ficam ocupadas
		local eggs = f.state().eggs
		eggs.e2 = { id = "e2", eggTypeId = "forest_egg", state = "incubating", incubatorSlot = 2, hatchAt = 1300 }
		eggs.e3 = { id = "e3", eggTypeId = "basic_egg", state = "stored" }
		f.patch("eggs", eggs)
		T.eq(named(hatch.Instance, "Slot2").Subtitle.Text, "Forest Egg - Hatches in 05:00")
		local requests = #f.requests
		named(hatch.Instance, "Egg_e3").Actions.Incubate.Activated:Fire()
		T.eq(#f.requests, requests)
		T.eq(f.toasts[#f.toasts].text, "All incubator slots are busy.")
		hatch:Destroy()
	end)

	T.test("hatch: chances abrem o popup do ovo certo", function()
		local f = setup()
		local hatch = newHatch(f)
		f.publish()
		hatch:Show()
		named(hatch.Instance, "Egg_e2").Actions.Chances.Activated:Fire()
		named(named(hatch.Instance, "forest_egg"), "Chances").Activated:Fire()
		named(named(hatch.Instance, "volcano_egg"), "Chances").Activated:Fire()
		T.deepEq(f.odds.shown, { "forest_egg", "forest_egg", "volcano_egg" })
		hatch:Destroy()
	end)

	T.test("hatch: comprar ovo envia BuyItem e fica desabilitado sem Coins", function()
		local f = setup()
		local hatch = newHatch(f)
		f.publish()
		hatch:Show()
		local buy = named(named(hatch.Instance, "basic_egg"), "Buy")
		buy.Activated:Fire()
		T.eq(f.last().action, "BuyItem")
		T.deepEq(f.last().payload, { itemId = "basic_egg", qty = 1 })
		T.eq(buy.Label.Text, "...")
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(buy.Label.Text, "Buy")
		T.eq(f.toasts[#f.toasts].text, "Purchased!")
		T.eq(f.toasts[#f.toasts].kind, "success")

		-- falha: sem aviso de sucesso
		local toastCount = #f.toasts
		buy.Activated:Fire()
		f.last().callback({ requestId = "r", ok = false, code = "INSUFFICIENT_COINS" })
		T.eq(#f.toasts, toastCount)

		f.patch("wallet", { coins = 50, gems = 0, food = 0 })
		local requests = #f.requests
		buy.Activated:Fire()
		T.eq(#f.requests, requests, "100 Coins nao cabem em 50")
		named(named(hatch.Instance, "volcano_egg"), "Buy").Activated:Fire()
		T.eq(#f.requests, requests)
		f.patch("wallet", { coins = 5000, gems = 0, food = 0 })
		buy.Activated:Fire()
		T.eq(#f.requests, requests + 1)
		hatch:Destroy()
	end)

	T.test("hatch: sem ovos mostra as vagas vazias e o aviso", function()
		local f = setup()
		local hatch = newHatch(f)
		f.publish({ eggs = {} })
		hatch:Show()
		T.eq(named(hatch.Instance, "Slot1").Subtitle.Text, "Empty slot. Pick an egg below to incubate it.")
		T.eq(
			named(hatch.Instance, "NoStored").Text,
			"You have no eggs yet. Buy one in the Buy Eggs tab to get started!"
		)
		T.eq(hatch.Instance:FindFirstChild("Egg_e2", true), nil)
		-- proximo passo claro: o botao leva a aba de compra
		T.eq(named(hatch.Instance, "GoBuy").Label.Text, "Go to Buy Eggs")
		T.eq(named(named(hatch.Instance, "Body"), "Incubator").Visible, true)
		named(hatch.Instance, "GoBuy").Activated:Fire()
		T.eq(named(named(hatch.Instance, "Body"), "Buy").Visible, true)
		T.eq(named(named(hatch.Instance, "Body"), "Incubator").Visible, false)
		f.patch("eggs", f.state().eggs)
		T.eq(hatch.Instance:FindFirstChild("GoBuy", true), nil, "com ovo guardado nao oferece comprar")
		T.ok(named(hatch.Instance, "Egg_e2"))
		hatch.Instance.Panel.Close.Activated:Fire()
		T.eq(f.navigation.closed, 1)
		hatch:Destroy()
	end)

	-- Shop ----------------------------------------------------------------------------------------------------

	T.test("shop: ovos e Food a venda, com quantidade, saldo e falha", function()
		local f = setup()
		local Shop = f.load("UI/Screens/Shop")
		local shop = Shop.new({
			Parent = f.root,
			Store = f.store,
			Net = f.net,
			Navigation = f.navigation,
			Toast = f.toast,
			Odds = f.odds,
		})
		shop:Show() -- carregando: tudo desabilitado, com "carregando" por cima
		T.eq(named(shop.Instance, "Loading").Visible, true)
		local food = named(shop.Instance, "basic")
		T.eq(food.Title.Text, "Basic Food")
		T.eq(food.Subtitle.Text, "Feed your dinos to level them up. Each gives 10 XP.")
		food.Actions.Buy1.Activated:Fire()
		T.eq(#f.requests, 0)

		f.publish()
		T.eq(named(shop.Instance, "Loading").Visible, false, "o estado chegou")
		shop:Show()
		food.Actions.Buy10.Activated:Fire()
		T.eq(f.last().action, "BuyItem")
		T.deepEq(f.last().payload, { itemId = "basic", qty = 10 })
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(f.toasts[#f.toasts].text, "Purchased!")

		f.patch("wallet", { coins = 40, gems = 0, food = 0 })
		local requests = #f.requests
		food.Actions.Buy10.Activated:Fire()
		T.eq(#f.requests, requests, "10 x 5 = 50 Coins, so ha 40")
		food.Actions.Buy1.Activated:Fire()
		T.deepEq(f.last().payload, { itemId = "basic", qty = 1 })
		f.last().callback({ requestId = "r", ok = false, code = "INSUFFICIENT_COINS" })

		named(named(shop.Instance, "forest_egg"), "Chances").Activated:Fire()
		T.deepEq(f.odds.shown, { "forest_egg" })
		f.patch("wallet", { coins = 500, gems = 0, food = 0 })
		named(named(shop.Instance, "basic_egg"), "Buy").Activated:Fire()
		T.deepEq(f.last().payload, { itemId = "basic_egg", qty = 1 })
		shop.Instance.Panel.Close.Activated:Fire()
		T.eq(f.navigation.closed, 1)
		shop:Hide()
		shop:Destroy()
	end)

	T.test("oddspopup: mostra as chances do ovo escolhido com o titulo certo", function()
		local f = setup()
		local OddsPopup = f.load("UI/Screens/OddsPopup")
		local popup = OddsPopup.new({ Parent = f.root })
		popup:Show("basic_egg")
		T.eq(popup.Instance.Visible, true)
		T.eq(popup.Instance.Panel.Title.Text, "Basic Egg chances")
		T.eq(named(popup.Instance, "Summary").Text, "Common 80%  -  Rare 18%  -  Epic 1.3%  -  Legendary 0.7%")
		popup:Show("ovo_novo")
		T.eq(popup.Instance.Panel.Title.Text, "ovo_novo chances")
		popup:Hide()
		popup:Destroy()
	end)
end
