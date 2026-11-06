return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"
	local Navigation = Harness.new().require(`{CLIENT}/Controllers/NavigationController`)

	local function fakeScreen(log, name)
		return {
			Show = function(_, args)
				table.insert(log, `show:{name}:{tostring(args)}`)
			end,
			Hide = function()
				table.insert(log, `hide:{name}`)
			end,
		}
	end

	local function setup()
		local log = {}
		local nav = Navigation.new()
		nav:Register("Shop", fakeScreen(log, "Shop"))
		nav:Register("Inventory", fakeScreen(log, "Inventory"))
		nav:Register("Hatch", fakeScreen(log, "Hatch"))
		return nav, log
	end

	T.test("navigation: abre uma tela e fecha a anterior", function()
		local nav, log = setup()
		T.eq(nav:Open("Shop", "x"), true)
		T.eq(nav:Open("Inventory"), true)
		T.deepEq(log, { "show:Shop:x", "hide:Shop", "show:Inventory:nil" })
		T.eq(nav:GetCurrent(), "Inventory")
	end)

	T.test("navigation: tela nao registrada devolve false e nao muda nada", function()
		local nav, log = setup()
		nav:Open("Shop")
		T.eq(nav:Open("Rankings"), false)
		T.eq(nav:GetCurrent(), "Shop")
		T.eq(#log, 1)
	end)

	T.test("navigation: abrir a tela atual nao reabre", function()
		local nav, log = setup()
		nav:Open("Shop")
		nav:Open("Shop")
		T.eq(#log, 1)
	end)

	T.test("navigation: Toggle abre e fecha", function()
		local nav = setup()
		T.eq(nav:Toggle("Shop"), true)
		T.eq(nav:GetCurrent(), "Shop")
		T.eq(nav:Toggle("Shop"), true)
		T.eq(nav:GetCurrent(), nil)
		T.eq(nav:Toggle("Rankings"), false)
	end)

	T.test("navigation: Back volta para a tela anterior e depois fecha tudo", function()
		local nav = setup()
		nav:Open("Shop")
		nav:Open("Inventory")
		nav:Back()
		T.eq(nav:GetCurrent(), "Shop")
		nav:Back()
		T.eq(nav:GetCurrent(), nil)
	end)

	T.test("navigation: Close esconde a tela atual e limpa o historico", function()
		local nav, log = setup()
		nav:Open("Shop")
		nav:Open("Inventory")
		nav:Close()
		T.eq(log[#log], "hide:Inventory")
		nav:Back()
		T.eq(nav:GetCurrent(), nil)
	end)

	T.test("navigation: Changed informa a tela nova e a anterior", function()
		local nav = setup()
		local events = {}
		nav.Changed:Connect(function(new, old)
			table.insert(events, `{tostring(new)}<-{tostring(old)}`)
		end)
		nav:Open("Shop")
		nav:Open("Hatch")
		nav:Close()
		T.deepEq(events, { "Shop<-nil", "Hatch<-Shop", "nil<-Hatch" })
	end)

	T.test("navigation: todos os menus do GDD tem id", function()
		local expected = {
			"MainMenu",
			"MyIsland",
			"Hatch",
			"Inventory",
			"DinoDetails",
			"Food",
			"Upgrades",
			"BattleArena",
			"Rankings",
			"Shop",
			"Settings",
		}
		for _, id in expected do
			T.eq(Navigation.ScreenIds[id], id)
		end
	end)
end
