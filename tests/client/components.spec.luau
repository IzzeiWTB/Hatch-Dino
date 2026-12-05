-- Componentes novos da Etapa 3 montados de verdade: Window, ListRow, ChipRow, EggIcon, ModelView, OddsList, Card com modelo.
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

	T.test("window: abre, fecha por Hide sem avisar e por X avisando OnUserClose", function()
		local _, _, root, load = setup()
		local Window = load("UI/Components/Window")
		local closes = 0
		local window = Window.new({
			Title = "Hatch",
			Parent = root,
			OnUserClose = function()
				closes += 1
			end,
		})
		T.eq(window:IsOpen(), false)
		window:Show()
		T.eq(window:IsOpen(), true)
		window:Hide()
		T.eq(window:IsOpen(), false)
		T.eq(closes, 0, "Hide nao deve avisar")
		window:Show()
		window.Instance.Panel.Close.Activated:Fire()
		T.eq(window:IsOpen(), false)
		T.eq(closes, 1)
		window:Show()
		window.Instance.Activated:Fire() -- fundo
		T.eq(closes, 2)
		window:SetTitle("Other")
		T.eq(window.Instance.Panel.Title.Text, "Other")
		window:Destroy()
	end)

	T.test("window: clique dentro do painel nao fecha a janela", function()
		local _, env, root, load = setup()
		local Window = load("UI/Components/Window")
		local closes = 0
		local window = Window.new({
			Title = "Hatch",
			Parent = root,
			OnUserClose = function()
				closes += 1
			end,
		})
		window:Show()
		-- O overlay e uma TextButton de tela cheia: o clique num texto do painel chega nele
		-- e fechava a janela. O clique de dentro do painel tem de ser ignorado.
		window.Instance.InputBegan:Fire({ Position = env.Vector2.new(20, 20) })
		window.Instance.Activated:Fire()
		T.eq(closes, 0, "clique dentro do painel nao deve avisar")
		T.eq(window:IsOpen(), true, "clique dentro do painel nao deve fechar")
		-- Clique fora do painel (no fundo escurecido): fecha.
		window.Instance.InputBegan:Fire({ Position = env.Vector2.new(5000, 5000) })
		window.Instance.Activated:Fire()
		T.eq(closes, 1, "clique fora do painel deve avisar")
		T.eq(window:IsOpen(), false, "clique fora do painel deve fechar")
		window:Destroy()
	end)

	T.test("window: recusa propriedade desconhecida", function()
		local _, _, root, load = setup()
		local Window = load("UI/Components/Window")
		T.throws(function()
			Window.new({ Title = "x", Parent = root, OnClose = function() end })
		end, "unknown prop")
	end)

	T.test("listrow: titulo, subtitulo e area de acoes", function()
		local _, _, root, load = setup()
		local ListRow = load("UI/Components/ListRow")
		local Button = load("UI/Components/Button")
		local row = ListRow.new({ Title = "Basic Egg", Subtitle = "30s", Parent = root })
		T.eq(row.Instance.Title.Text, "Basic Egg")
		T.eq(row.Instance.Subtitle.Text, "30s")
		row:SetTitle("Forest Egg")
		row:SetSubtitle("5m")
		T.eq(row.Instance.Title.Text, "Forest Egg")
		T.eq(row.Instance.Subtitle.Text, "5m")
		local clicked = 0
		Button.new({
			Text = "Go",
			Parent = row.Actions,
			OnClick = function()
				clicked += 1
			end,
		})
		row.Actions.Button.Activated:Fire()
		T.eq(clicked, 1)
		T.ok(row.Icon)
		row:Destroy()
	end)

	T.test("chiprow: um selecionado por vez e OnChanged so quando muda", function()
		local _, _, root, load = setup()
		local ChipRow = load("UI/Components/ChipRow")
		local changes = {}
		local row = ChipRow.new({
			Options = {
				{ Id = "All", Label = "All" },
				{ Id = "Rare", Label = "Rare" },
				{ Id = "Epic", Label = "Epic" },
			},
			Parent = root,
			OnChanged = function(id)
				table.insert(changes, id)
			end,
		})
		T.eq(row:GetSelected(), "All")
		row.Instance.Rare.Activated:Fire()
		row.Instance.Rare.Activated:Fire()
		row.Instance.Epic.Activated:Fire()
		T.deepEq(changes, { "Rare", "Epic" })
		T.eq(row:GetSelected(), "Epic")
		row:SetSelected("All")
		T.eq(row:GetSelected(), "All")
		row:SetSelected("nao_existe")
		T.eq(row:GetSelected(), "All")
		T.deepEq(changes, { "Rare", "Epic" }, "SetSelected nao dispara OnChanged")
		row:Destroy()
	end)

	T.test("chiprow: sem opcoes monta vazio", function()
		local _, _, root, load = setup()
		local row = load("UI/Components/ChipRow").new({ Options = {}, Parent = root })
		T.eq(row:GetSelected(), nil)
	end)

	T.test("eggicon: rachaduras aparecem por nivel e ovo desconhecido monta", function()
		local _, _, root, load = setup()
		local EggIcon = load("UI/Components/EggIcon")
		for _, id in { "basic_egg", "forest_egg", "volcano_egg", "ovo_novo" } do
			local icon = EggIcon.new({ EggTypeId = id, Parent = root })
			local function visible()
				local count = 0
				for _, child in icon.Shell:GetChildren() do
					if string.sub(child.Name, 1, 5) == "Crack" and child.Visible then
						count += 1
					end
				end
				return count
			end
			T.eq(visible(), 0)
			icon:SetCrack(1)
			local one = visible()
			icon:SetCrack(3)
			local three = visible()
			T.ok(one > 0 and three > one)
			icon:SetCrack(99)
			T.eq(icon:GetCrack(), 3)
			icon:SetCrack(-5)
			T.eq(icon:GetCrack(), 0)
			T.eq(visible(), 0)
			icon:Destroy()
		end
		local plain = EggIcon.new({ Parent = root })
		T.ok(plain.Instance)
	end)

	T.test("modelview: monta ViewportFrame com WorldModel, camera e o modelo da especie", function()
		local sandbox, _, root, load = setup()
		local ModelView = load("UI/Components/ModelView")
		local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")
		for _, species in Species.List do
			local view = ModelView.new({ SpeciesId = species.id, Parent = root })
			local world = view.Instance.World
			local model = world:FindFirstChildOfClass("Model")
			T.ok(model, `sem modelo para {species.id}`)
			T.eq(model:GetAttribute("SpeciesId"), species.id)
			T.ok(view.Instance.Camera)
			view:Destroy()
		end
	end)

	T.test("modelview: trocar de especie substitui o modelo e girar move o pivo", function()
		local sandbox, _, root, load = setup()
		local ModelView = load("UI/Components/ModelView")
		local view = ModelView.new({ SpeciesId = "mossling", Spin = true, Parent = root })
		T.eq(view:GetSpecies(), "mossling")
		local first = view.Instance.World:FindFirstChildOfClass("Model")
		local before = first:GetPivot()
		sandbox.fakes.RunService.Heartbeat:Fire(0.5)
		T.ok(first:GetPivot() ~= before, "o modelo deveria girar")
		view:SetSpecies("solarex")
		T.eq(view:GetSpecies(), "solarex")
		local models = 0
		for _, child in view.Instance.World:GetChildren() do
			if child.ClassName == "Model" then
				models += 1
				T.eq(child:GetAttribute("SpeciesId"), "solarex")
			end
		end
		T.eq(models, 1)
		view:SetSpecies("solarex")
		view:Destroy()
		sandbox.fakes.RunService.Heartbeat:Fire(0.5) -- depois de destruir nao deve falhar
	end)

	T.test("modelview: especie desconhecida monta o modelo neutro", function()
		local _, _, root, load = setup()
		local view = load("UI/Components/ModelView").new({ SpeciesId = "nao_existe", Parent = root })
		T.ok(view.Instance.World:FindFirstChildOfClass("Model"))
	end)

	T.test("card: com SpeciesId mostra o modelo 3D no lugar da inicial", function()
		local _, _, root, load = setup()
		local Card = load("UI/Components/Card")
		local card = Card.new({ Title = "Mossling", Rarity = "Common", SpeciesId = "mossling", Parent = root })
		T.eq(card.Instance.Portrait.ClassName, "ViewportFrame")
		card:Destroy()
		local plain = Card.new({ Title = "Mossling", Parent = root })
		T.eq(plain.Instance.Portrait.ClassName, "Frame")
	end)

	T.test("oddslist: resumo por raridade e uma linha por especie, somando 100%", function()
		local sandbox, _, root, load = setup()
		local OddsList = load("UI/Components/OddsList")
		local Eggs = sandbox.require("ReplicatedStorage/Shared/Config/Eggs")
		local list = OddsList.new({ Parent = root })
		T.eq(list.Instance.Summary.Text, "")
		for _, egg in Eggs.List do
			list:SetEgg(egg.id)
			local rows = 0
			for _, row in list.Instance.Rows:GetChildren() do
				if row.ClassName == "Frame" then
					rows += 1
					T.ok(row.Chance.Text ~= "")
				end
			end
			T.eq(rows, #egg.drops)
			local total = 0
			for _, entry in OddsList.summary(egg.id) do
				total += entry.chanceBp
			end
			T.eq(total, Eggs.TotalBp)
		end
		list:SetEgg("basic_egg")
		T.eq(list.Instance.Summary.Text, "Common 80%  -  Rare 18%  -  Epic 1.3%  -  Legendary 0.7%")
		list:SetEgg("volcano_egg")
		T.ok(string.find(list.Instance.Summary.Text, "Legendary", 1, true))
		list:SetEgg("ovo_novo")
		T.eq(list.Instance.Summary.Text, "")
		list:SetEgg(nil)
		T.eq(#OddsList.summary("ovo_novo"), 0)
	end)

	T.test("ticker: chama a cada N segundos e para quando desligado", function()
		local sandbox, _, _, load = setup()
		local Ticker = load("Core/Ticker")
		local calls = 0
		local stop = Ticker.every(1, function()
			calls += 1
		end)
		local heartbeat = sandbox.fakes.RunService.Heartbeat
		heartbeat:Fire(0.4)
		heartbeat:Fire(0.4)
		T.eq(calls, 0)
		heartbeat:Fire(0.4)
		T.eq(calls, 1)
		heartbeat:Fire(1.5)
		T.eq(calls, 2)
		stop()
		stop()
		heartbeat:Fire(5)
		T.eq(calls, 2)
	end)
end
