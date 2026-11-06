return function(T, Harness)
	local Selectors = Harness.new().require("StarterPlayer/StarterPlayerScripts/Client/Core/Selectors")

	local state = {
		wallet = { coins = 150, gems = 3, food = 20 },
		eggs = {
			a = { id = "a", eggTypeId = "basic", state = "incubating", hatchAt = 100 },
			b = { id = "b", eggTypeId = "basic", state = "incubating", hatchAt = 500 },
			c = { id = "c", eggTypeId = "basic", state = "stored" },
			d = { id = "d", eggTypeId = "basic", state = "incubating", hatchAt = 90 },
		},
	}

	T.test("selectors.wallet: le a moeda ou devolve nil sem estado", function()
		T.eq(Selectors.wallet(state, "coins"), 150)
		T.eq(Selectors.wallet(state, "gems"), 3)
		T.eq(Selectors.wallet(nil, "coins"), nil)
	end)

	T.test("selectors.readyEggCount: conta so ovos incubando com hatchAt vencido", function()
		T.eq(Selectors.readyEggCount(state, 120), 2)
		T.eq(Selectors.readyEggCount(state, 89), 0)
		T.eq(Selectors.readyEggCount(state, 500), 3)
		T.eq(Selectors.readyEggCount(nil, 500), 0)
	end)
end
