-- Inventory e Dino Details montados de verdade, com todos os estados: carregando, vazio, cheio, filtrado, erro.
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
		local requests = {}
		local net = {
			Request = function(_, action, payload, callback)
				table.insert(requests, { action = action, payload = payload, callback = callback })
				return `req{#requests}`
			end,
		}
		local navigation = { closed = 0, opened = {}, backs = 0 }
		function navigation.Close(self)
			self.closed += 1
		end
		function navigation.Open(self, id, args)
			table.insert(self.opened, { id = id, args = args })
			return true
		end
		function navigation.Back(self)
			self.backs += 1
		end

		local f = { sandbox = sandbox, root = root, load = load, store = store, requests = requests, net = net }
		f.navigation = navigation

		function f.state(overrides)
			local state = {
				wallet = { coins = 1000, gems = 0, food = 20 },
				dinos = {
					d1 = dino("d1", "mossling", 3, { xp = 10 }),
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
			store:ApplySnapshot({ version = 1, serverNow = 1000, state = f.state(overrides) })
		end
		function f.patch(key, value)
			store:ApplyPatch({ version = store:GetVersion() + 1, serverNow = 1000, patch = { [key] = value } })
		end
		function f.last()
			return requests[#requests]
		end
		return f
	end

	local function cardNames(grid)
		local names = {}
		for _, child in grid:GetChildren() do
			if child.ClassName == "TextButton" then
				table.insert(names, child.Name)
			end
		end
		return names
	end

	local function newInventory(f)
		return f.load("UI/Screens/Inventory").new({ Parent = f.root, Store = f.store, Navigation = f.navigation })
	end

	-- Inventory ---------------------------------------------------------------------------------------------

	T.test("inventory: carregando e vazio mostram mensagem, e o botao leva ao Hatch", function()
		local f = setup()
		local inventory = newInventory(f)
		inventory:Show()
		T.eq(named(inventory.Instance, "Message").Text, "Loading your dinos...")
		T.eq(named(inventory.Instance, "Grid").Visible, false)

		f.publish({ dinos = {} })
		T.eq(
			named(inventory.Instance, "Message").Text,
			"You don't have any dinos yet. Hatch an egg to meet your first one!"
		)
		T.eq(named(inventory.Instance, "Summary").Text, "0 dinos")
		named(inventory.Instance, "Action").Activated:Fire()
		T.eq(f.navigation.opened[1].id, "Hatch")

		f.patch("dinos", { d1 = dino("d1", "mossling", 3) })
		T.eq(named(inventory.Instance, "Message").Visible, false)
		T.eq(named(inventory.Instance, "Grid").Visible, true)
		T.deepEq(cardNames(named(inventory.Instance, "Grid")), { "d1" })
		inventory:Destroy()
	end)

	T.test("inventory: lista ordenada por nivel, selo de ninho, contagem e alternar ordem", function()
		local f = setup()
		local inventory = newInventory(f)
		f.publish()
		inventory:Show()
		local grid = named(inventory.Instance, "Grid")
		T.eq(#cardNames(grid), 3)
		T.eq(grid.d3.LayoutOrder, 1)
		T.eq(grid.d1.LayoutOrder, 2)
		T.eq(grid.d2.LayoutOrder, 3)
		T.eq(grid.d3.Badge.Visible, true)
		T.eq(grid.d1.Badge.Visible, false)
		T.eq(grid.d1.Title.Text, "Mossling")
		T.eq(grid.d1.Subtitle.Text, "Lv 3 - Nature")
		T.eq(named(inventory.Instance, "Summary").Text, "3 dinos")
		T.eq(named(inventory.Instance, "Sort").Label.Text, "Level: high to low")

		named(inventory.Instance, "Sort").Activated:Fire()
		grid = named(inventory.Instance, "Grid")
		T.eq(grid.d2.LayoutOrder, 1)
		T.eq(grid.d3.LayoutOrder, 3)
		T.eq(named(inventory.Instance, "Sort").Label.Text, "Level: low to high")
		inventory:Destroy()
	end)

	T.test("inventory: filtros por raridade e elemento, combinados, e limpar filtros", function()
		local f = setup()
		local inventory = newInventory(f)
		f.publish()
		inventory:Show()
		local function visible()
			return cardNames(named(inventory.Instance, "Grid"))
		end
		named(inventory.Instance, "RarityFilter").Rare.Activated:Fire()
		T.deepEq(visible(), { "d2" })
		T.eq(named(inventory.Instance, "Summary").Text, "1 of 3 dinos")
		named(inventory.Instance, "RarityFilter").All.Activated:Fire()
		named(inventory.Instance, "ElementFilter").Fire.Activated:Fire()
		T.deepEq(visible(), { "d3" })
		named(inventory.Instance, "ElementFilter").Earth.Activated:Fire()
		T.deepEq(visible(), { "d2" })
		named(inventory.Instance, "RarityFilter").Legendary.Activated:Fire()
		T.eq(named(inventory.Instance, "Message").Text, "No dinos match these filters.")
		T.eq(named(inventory.Instance, "Grid").Visible, false)
		named(inventory.Instance, "Action").Activated:Fire() -- Clear filters
		T.eq(#visible(), 3)
		T.eq(named(inventory.Instance, "Message").Visible, false)
		local rarityRow = named(inventory.Instance, "RarityFilter")
		T.ok(rarityRow.All.BackgroundColor3 ~= rarityRow.Legendary.BackgroundColor3, "All volta a ficar selecionado")
		inventory:Destroy()
	end)

	T.test("inventory: selecionar habilita Details, que abre os detalhes; remover o dino limpa a selecao", function()
		local f = setup()
		local inventory = newInventory(f)
		f.publish()
		inventory:Show()
		named(inventory.Instance, "Details").Activated:Fire()
		T.eq(#f.navigation.opened, 0, "sem selecao nada abre")
		named(inventory.Instance, "Grid").d1.Activated:Fire()
		T.eq(named(inventory.Instance, "Summary").Text, "Selected: Mossling")
		named(inventory.Instance, "Details").Activated:Fire()
		T.eq(f.navigation.opened[1].id, "DinoDetails")
		T.eq(f.navigation.opened[1].args.dinoId, "d1")

		local dinos = f.state().dinos
		dinos.d1 = nil
		f.patch("dinos", dinos)
		T.eq(named(inventory.Instance, "Summary").Text, "2 dinos")
		named(inventory.Instance, "Details").Activated:Fire()
		T.eq(#f.navigation.opened, 1)
		inventory.Instance.Panel.Close.Activated:Fire()
		T.eq(f.navigation.closed, 1)
		inventory:Hide()
		inventory:Destroy()
	end)

	T.test("inventory: muitos dinossauros viram paginas e especie desconhecida nao quebra", function()
		local f = setup()
		local inventory = newInventory(f)
		local dinos = {}
		for index = 1, 60 do
			dinos[`x{index}`] = dino(`x{index}`, "mossling", (index % 30) + 1)
		end
		dinos.odd = dino("odd", "especie_que_nao_existe", 2)
		f.publish({ dinos = dinos })
		inventory:Show()
		local grid = named(inventory.Instance, "Grid")
		T.eq(#cardNames(grid), 48 + 1, "48 cartoes e o botao Show more")
		T.ok(grid:FindFirstChild("ShowMore"))
		grid.ShowMore.Activated:Fire()
		grid = named(inventory.Instance, "Grid")
		T.eq(#cardNames(grid), 61)
		T.eq(grid:FindFirstChild("ShowMore"), nil)
		T.eq(grid.odd.Title.Text, "especie_que_nao_existe")
		inventory:Destroy()
	end)

	-- Dino Details ------------------------------------------------------------------------------------------

	local function newDetails(f)
		return f.load("UI/Screens/DinoDetails").new({
			Parent = f.root,
			Store = f.store,
			Net = f.net,
			Navigation = f.navigation,
		})
	end

	T.test("details: nome, nivel, XP, atributos e producao vem das formulas compartilhadas", function()
		local f = setup()
		local Stats = f.sandbox.require("ReplicatedStorage/Shared/Modules/Stats")
		local Production = f.sandbox.require("ReplicatedStorage/Shared/Modules/Production")
		local Format = f.load("Core/Format")
		local details = newDetails(f)
		f.publish()
		details:Show({ dinoId = "d1" })
		local instance = details.Instance
		T.eq(named(instance, "Name").Text, "Mossling")
		T.eq(named(instance, "Traits").Text, "Common  -  Nature")
		T.eq(named(instance, "Level").Text, "Level 3")
		T.eq(named(instance, "XpBar").Label.Text, "XP 10 / 55")
		local stats = Stats.derive("mossling", 3, { hp = 5, attack = 4, defense = 3, speed = 6 }, nil)
		T.eq(named(instance, "Stat_hp").Text, `HP:  {Format.number(stats.hp)}`)
		T.eq(named(instance, "Stat_attack").Text, `Attack:  {Format.number(stats.attack)}`)
		T.eq(named(instance, "Stat_defense").Text, `Defense:  {Format.number(stats.defense)}`)
		T.eq(named(instance, "Stat_speed").Text, `Speed:  {Format.number(stats.speed)}`)
		T.eq(
			named(instance, "Production").Text,
			`Production:  {Format.rate(Production.rate("mossling", 3, 0))} Coins/s`
		)
		T.eq(named(instance, "NestStatus").Text, "Not in a nest")
		T.ok(named(instance, "Left"):FindFirstChild("ModelView"))

		-- um nivel a mais muda atributo e producao (nivel altera atributo em todo o jogo)
		local dinos = f.state().dinos
		dinos.d1.level = 4
		f.patch("dinos", dinos)
		local grown = Stats.derive("mossling", 4, { hp = 5, attack = 4, defense = 3, speed = 6 }, nil)
		T.eq(named(instance, "Stat_hp").Text, `HP:  {Format.number(grown.hp)}`)
		T.ok(grown.hp > stats.hp)

		-- melhoria de producao aparece
		f.patch("upgrades", { production = 5 })
		T.eq(
			named(instance, "Production").Text,
			`Production:  {Format.rate(Production.rate("mossling", 4, 5))} Coins/s`
		)
		details:Destroy()
	end)

	T.test("details: colocar no ninho escolhe entre os ninhos livres e envia AssignNest", function()
		local f = setup()
		local details = newDetails(f)
		f.publish()
		details:Show({ dinoId = "d1" })
		local instance = details.Instance
		T.eq(named(instance, "NestAction").Label.Text, "Place in nest")
		named(instance, "NestAction").Activated:Fire()
		T.eq(named(instance, "Picker").Visible, true)
		T.eq(named(instance, "Info").Visible, false)
		T.ok(named(instance, "Picker"):FindFirstChild("nest_2"))
		T.eq(named(instance, "Picker"):FindFirstChild("nest_1"), nil, "ocupado")
		T.eq(named(instance, "Picker"):FindFirstChild("nest_3"), nil, "bloqueado")

		named(instance, "nest_2").Activated:Fire()
		T.eq(f.last().action, "AssignNest")
		T.deepEq(f.last().payload, { dinoId = "d1", nestId = "nest_2" })
		T.eq(named(instance, "nest_2").Label.Text, "...")
		f.last().callback({ requestId = "r", ok = false, code = "NEST_OCCUPIED" })
		T.eq(named(instance, "Picker").Visible, true, "falha mantem a escolha aberta")
		named(instance, "nest_2").Activated:Fire()
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(named(instance, "Picker").Visible, false)
		T.eq(named(instance, "Info").Visible, true)

		-- o servidor confirma pelo Store
		local state = f.state()
		state.dinos.d1.nestId = "nest_2"
		state.island.nests.nest_2.dinoId = "d1"
		f.patch("dinos", state.dinos)
		f.patch("island", state.island)
		T.eq(named(instance, "NestStatus").Text, "In Nest 2")
		T.eq(named(instance, "NestAction").Label.Text, "Remove from nest")
		details:Destroy()
	end)

	T.test("details: cancelar a escolha, voltar e sem ninho livre", function()
		local f = setup()
		local details = newDetails(f)
		f.publish()
		details:Show({ dinoId = "d2" })
		local instance = details.Instance
		named(instance, "NestAction").Activated:Fire()
		T.eq(named(instance, "Picker").Visible, true)
		named(instance, "Back").Activated:Fire()
		T.eq(named(instance, "Picker").Visible, false)
		T.eq(f.navigation.backs, 0, "Voltar durante a escolha so cancela")
		named(instance, "Back").Activated:Fire()
		T.eq(f.navigation.backs, 1)

		-- todos os ninhos ocupados ou bloqueados
		local state = f.state()
		state.island.nests.nest_2.dinoId = "d1"
		f.patch("island", state.island)
		named(instance, "NestAction").Activated:Fire()
		T.eq(named(instance, "Picker").Visible, false)
		T.eq(named(instance, "NestStatus").Text, "No free nests. Remove a dino from a nest or unlock a new one.")
		details:Destroy()
	end)

	T.test("details: dino no ninho oferece retirar e envia UnassignNest", function()
		local f = setup()
		local details = newDetails(f)
		f.publish()
		details:Show({ dinoId = "d3" })
		local instance = details.Instance
		T.eq(named(instance, "Name").Text, "Solarex")
		T.eq(named(instance, "Traits").Text, "Legendary  -  Fire")
		T.eq(named(instance, "NestStatus").Text, "In Nest 1")
		T.eq(named(instance, "NestAction").Label.Text, "Remove from nest")
		named(instance, "NestAction").Activated:Fire()
		T.eq(f.last().action, "UnassignNest")
		T.deepEq(f.last().payload, { nestId = "nest_1" })
		T.eq(named(instance, "NestAction").Label.Text, "...")
		f.last().callback({ requestId = "r", ok = true, code = "OK" })
		T.eq(named(instance, "NestAction").Label.Text, "Remove from nest")
		details:Destroy()
	end)

	T.test("details: nivel maximo, dino que sumiu e especie desconhecida", function()
		local f = setup()
		local details = newDetails(f)
		local dinos = f.state().dinos
		dinos.max = dino("max", "worldroot", 30)
		dinos.odd = dino("odd", "especie_que_nao_existe", 1)
		f.publish({ dinos = dinos })
		details:Show({ dinoId = "max" })
		local instance = details.Instance
		T.eq(named(instance, "XpBar").Label.Text, "Max level")
		T.eq(named(instance, "Level").Text, "Level 30")

		details:Show({ dinoId = "odd" })
		T.eq(named(instance, "Name").Text, "especie_que_nao_existe")
		T.eq(named(instance, "Stat_hp").Text, "HP:  -")
		T.eq(named(instance, "Production").Text, "Production:  0 Coins/s")

		details:Show({ dinoId = "fantasma" })
		T.eq(named(instance, "NotFound").Visible, true)
		T.eq(named(instance, "NotFound").Text, "This dino isn't here anymore.")
		T.eq(named(instance, "NestAction").Visible, false)
		dinos.fantasma = dino("fantasma", "mossling", 1)
		f.patch("dinos", dinos)
		T.eq(named(instance, "NotFound").Visible, false)
		T.eq(named(instance, "Name").Text, "Mossling")

		instance.Panel.Close.Activated:Fire()
		T.eq(f.navigation.closed, 1)
		details:Hide()
		details:Destroy()
	end)

	T.test("details: sem estado carregado mostra dino ausente em vez de quebrar", function()
		local f = setup()
		local details = newDetails(f)
		details:Show({ dinoId = "d1" })
		T.eq(named(details.Instance, "NotFound").Visible, true)
		T.eq(named(details.Instance, "NotFound").Text, "Loading your dino...")
		f.publish()
		T.eq(named(details.Instance, "NotFound").Visible, false)
		T.eq(named(details.Instance, "Name").Text, "Mossling")
		details:Destroy()
	end)
end
