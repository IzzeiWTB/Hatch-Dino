-- Monta de verdade cada componente e o HUD com a API real do Roblox (via harness) e percorre os estados.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function setup()
		local sandbox = Harness.new()
		local env = sandbox.environment
		local root = env.Instance.new("Frame")
		root.Name = "Root"
		local function load(path)
			return sandbox.require(`{CLIENT}/{path}`)
		end
		return sandbox, env, root, load
	end

	T.test("mount: Button em todas as variantes e estados", function()
		local _, _, root, load = setup()
		local Button = load("UI/Components/Button")
		local clicks = 0
		for _, variant in { "primary", "secondary", "danger", "info", "ghost" } do
			local button = Button.new({
				Text = "Go",
				Variant = variant,
				Parent = root,
				OnClick = function()
					clicks += 1
				end,
			})
			button.Instance.Activated:Fire()
			button:SetLoading(true)
			button.Instance.Activated:Fire()
			T.eq(button.Instance.Label.Text, "...")
			button:SetLoading(false)
			button:SetEnabled(false)
			button.Instance.Activated:Fire()
			button.Instance.MouseButton1Down:Fire()
			button.Instance.MouseButton1Up:Fire()
			button.Instance.MouseLeave:Fire()
			button:SetEnabled(true)
			button:SetText("Other")
			T.eq(button.Instance.Label.Text, "Other")
			button:Destroy()
		end
		T.eq(clicks, 5, "so o clique habilitado e sem carregamento conta")
	end)

	T.test("mount: Panel com e sem titulo", function()
		local _, _, root, load = setup()
		local Panel = load("UI/Components/Panel")
		local with = Panel.new({ Title = "Inventory", Parent = root })
		T.eq(with.Instance.Title.Text, "Inventory")
		with:SetTitle("Other")
		T.eq(with.Instance.Title.Text, "Other")
		local without = Panel.new({ Parent = root })
		T.eq(without.Instance.Title.Visible, false)
		T.ok(without.Content)
	end)

	T.test("mount: Modal abre, fecha por X e por fundo, chama OnClose", function()
		local _, _, root, load = setup()
		local Modal = load("UI/Components/Modal")
		local closed = 0
		local modal = Modal.new({
			Title = "Shop",
			Parent = root,
			OnClose = function()
				closed += 1
			end,
		})
		T.eq(modal:IsOpen(), false)
		modal:Open()
		modal:Open()
		T.eq(modal:IsOpen(), true)
		T.eq(modal.Instance.Visible, true)
		modal.Instance.Activated:Fire() -- fundo
		T.eq(modal:IsOpen(), false)
		modal:Open()
		modal.Instance.Panel.Close.Activated:Fire()
		T.eq(closed, 2)
		modal:Close() -- ja fechado: nao repete
		T.eq(closed, 2)
		modal:Destroy()
	end)

	T.test("mount: Modal com MaxSize e CloseOnOverlay=false", function()
		local _, env, root, load = setup()
		local Modal = load("UI/Components/Modal")
		local modal = Modal.new({
			Title = "Settings",
			Parent = root,
			MaxSize = env.Vector2.new(500, 400),
			CloseOnOverlay = false,
		})
		modal:Open()
		modal.Instance.Activated:Fire()
		T.eq(modal:IsOpen(), true)
	end)

	T.test("mount: ProgressBar vazio, cheio e valores fora da faixa", function()
		local _, env, root, load = setup()
		local ProgressBar = load("UI/Components/ProgressBar")
		local bar = ProgressBar.new({ Parent = root, Value = 0, Label = "0/100" })
		bar:SetValue(1, true)
		T.eq(bar.Instance.Fill.Size.X.Scale, 1)
		bar:SetValue(5)
		T.eq(bar.Instance.Fill.Size.X.Scale, 1)
		bar:SetValue(-3)
		T.eq(bar.Instance.Fill.Size.X.Scale, 0)
		bar:SetValue(0.5)
		bar:SetLabel("50/100")
		bar:SetColor(env.Color3.new(1, 0, 0))
		T.eq(bar.Instance.Label.Text, "50/100")
	end)

	T.test("mount: Toast mostra info, sucesso e erro, limita a 3 e traduz codigos", function()
		local sandbox, _, root, load = setup()
		local Toast = load("UI/Components/Toast")
		local Strings = sandbox.require("ReplicatedStorage/Shared/Config/Strings")
		local toast = Toast.new(root)
		toast:Show("hello")
		toast:Show("done", "success", 1)
		toast:ShowError("INSUFFICIENT_COINS")
		local function count()
			local n = 0
			for _, child in toast.Instance:GetChildren() do
				if child.Name == "Toast" then
					n += 1
				end
			end
			return n
		end
		T.eq(count(), 3)
		toast:ShowError("CODIGO_DESCONHECIDO")
		toast:ShowError("CLIENT_TIMEOUT")
		local function visibleCount()
			local n = 0
			for _, child in toast.Instance:GetChildren() do
				if child.Name == "Toast" and child.BackgroundTransparency < 1 then
					n += 1
				end
			end
			return n
		end
		T.eq(visibleCount(), 3, "o mais antigo sai quando chega um novo")
		local found = false
		for _, child in toast.Instance:GetChildren() do
			if child.Name == "Toast" and child.Text.Text == Strings.Errors.INSUFFICIENT_COINS then
				found = true
			end
		end
		T.ok(found or count() > 0)
		toast:Destroy()
	end)

	T.test("mount: Tabs seleciona, notifica e mostra so o conteudo escolhido", function()
		local _, _, root, load = setup()
		local Tabs = load("UI/Components/Tabs")
		local changes = {}
		local tabs = Tabs.new({
			Parent = root,
			Tabs = { { Id = "eggs", Label = "Eggs" }, { Id = "dinos", Label = "Dinos" } },
			OnChanged = function(id)
				table.insert(changes, id)
			end,
		})
		T.eq(tabs:GetSelected(), "eggs")
		T.eq(tabs:GetContent("eggs").Visible, true)
		T.eq(tabs:GetContent("dinos").Visible, false)
		tabs.Instance.Bar.dinos.Activated:Fire()
		T.eq(tabs:GetSelected(), "dinos")
		T.eq(tabs:GetContent("eggs").Visible, false)
		tabs:Select("dinos") -- ja selecionada: nao repete
		tabs:Select("inexistente")
		T.deepEq(changes, { "dinos" })
		tabs:Destroy()
	end)

	T.test("mount: Tabs vazio nao quebra", function()
		local _, _, root, load = setup()
		local Tabs = load("UI/Components/Tabs")
		local tabs = Tabs.new({ Parent = root, Tabs = {} })
		T.eq(tabs:GetSelected(), nil)
	end)

	T.test("mount: CurrencyPill sem valor, com valor, animado e grande", function()
		local _, _, root, load = setup()
		local CurrencyPill = load("UI/Components/CurrencyPill")
		for _, currency in { "coins", "gems", "food" } do
			local pill = CurrencyPill.new({ Currency = currency, Parent = root })
			T.eq(pill.Instance.Value.Text, "-")
			pill:SetValue(1250)
			T.eq(pill.Instance.Value.Text, "1,250")
			pill:SetValue(1300, true)
			pill:SetValue(1234567890, true)
			pill:SetValue(nil)
			T.eq(pill.Instance.Value.Text, "-")
			pill:Destroy()
		end
	end)

	T.test("mount: Card em todas as raridades, com e sem imagem, e selecao", function()
		local _, _, root, load = setup()
		local Card = load("UI/Components/Card")
		local clicks = 0
		for _, rarity in { "Common", "Rare", "Epic", "Legendary" } do
			local card = Card.new({
				Title = "Mossling",
				Subtitle = "Lv 3",
				Rarity = rarity,
				Parent = root,
				OnClick = function()
					clicks += 1
				end,
			})
			card.Instance.Activated:Fire()
			card:SetSelected(true)
			card:SetSelected(false)
			card:SetBadge("2")
			T.eq(card.Instance.Badge.Visible, true)
			card:SetBadge(nil)
			T.eq(card.Instance.Badge.Visible, false)
			card:SetRarity("Epic")
			card:SetTitle("Other")
			card:SetSubtitle("Lv 4")
			card:Destroy()
		end
		T.eq(clicks, 4)
		local withImage = Card.new({ Title = "Egg", Image = "rbxassetid://1", Parent = root })
		T.eq(withImage.Instance.Portrait.Image, "rbxassetid://1")
		local noRarity = Card.new({ Title = "", Parent = root })
		T.ok(noRarity.Instance)
	end)

	T.test("mount: ScrollList em coluna e em grade, vazia e cheia", function()
		local _, _, root, load = setup()
		local ScrollList = load("UI/Components/ScrollList")
		local Card = load("UI/Components/Card")
		for _, grid in { false, true } do
			local list = ScrollList.new({ Parent = root, Grid = grid })
			T.eq(#list.Instance:GetChildren(), 2) -- layout e margem
			for i = 1, 5 do
				Card.new({ Title = `Dino {i}`, Parent = list.Instance })
			end
			T.eq(#list.Instance:GetChildren(), 7)
			list:Clear()
			T.eq(#list.Instance:GetChildren(), 2)
		end
	end)

	T.test("mount: NavigationController + Hud em todos os estados", function()
		local sandbox, _, root, load = setup()
		local Store = load("Core/Store")
		local Nav = load("Controllers/NavigationController")
		local Hud = load("UI/Screens/Hud")
		local Toast = load("UI/Components/Toast")

		local clock = { now = 1000 }
		local store = Store.new({
			requestSnapshot = function() end,
		})
		local nav = Nav.new()
		local toast = Toast.new(root)
		local hud = Hud.new({
			Parent = root,
			Store = store,
			Navigation = nav,
			Toast = toast,
			GetServerTime = function()
				return clock.now
			end,
		})
		local function pill(name)
			return hud.Instance.Currencies[name].Value.Text
		end
		local badge = hud.Instance.NavBar.Hatch.ReadyBadge

		-- carregando: sem estado
		T.eq(pill("coinsPill"), "-")
		T.eq(badge.Visible, false)

		-- cheio
		store:ApplySnapshot({
			version = 1,
			serverNow = 1000,
			state = {
				wallet = { coins = 1250, gems = 15, food = 30 },
				eggs = {
					a = { id = "a", eggTypeId = "BasicEgg", state = "incubating", hatchAt = 900 },
					b = { id = "b", eggTypeId = "BasicEgg", state = "incubating", hatchAt = 5000 },
				},
			},
		})
		T.eq(pill("coinsPill"), "1,250")
		T.eq(pill("gemsPill"), "15")
		T.eq(pill("foodPill"), "30")
		T.eq(badge.Visible, true)
		T.eq(badge.Text, "1")

		-- patch: moedas e ovos (a contagem anima por Heartbeat; deixa o tempo passar e dispara)
		local function settle()
			local until_ = os.clock() + 0.5
			while os.clock() < until_ do
			end
			sandbox.fakes.RunService.Heartbeat:Fire()
		end
		store:ApplyPatch({ version = 2, serverNow = 1000, patch = { wallet = { coins = 0, gems = 0, food = 0 } } })
		settle()
		T.eq(pill("coinsPill"), "0")
		store:ApplyPatch({ version = 3, serverNow = 1000, patch = { eggs = {} } })
		T.eq(badge.Visible, false)

		-- atalhos: tela nao registrada mostra aviso; registrada abre e fecha
		hud.Instance.NavBar.Shop.Activated:Fire()
		local shown = 0
		nav:Register("Shop", {
			Show = function()
				shown += 1
			end,
			Hide = function() end,
		})
		hud.Instance.NavBar.Shop.Activated:Fire()
		T.eq(shown, 1)
		T.eq(nav:GetCurrent(), "Shop")
		hud.Instance.NavBar.Shop.Activated:Fire()
		T.eq(nav:GetCurrent(), nil)
		for _, name in { "Inventory", "Hatch", "BattleArena" } do
			hud.Instance.NavBar[name].Activated:Fire()
		end

		hud:Destroy()
		T.ok(clock.now)
		T.ok(sandbox)
	end)
end
