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

	local full = {
		upgrades = { production = 3 },
		eggs = {
			b = { id = "b", eggTypeId = "basic_egg", state = "stored" },
			a = { id = "a", eggTypeId = "forest_egg", state = "stored" },
			c = { id = "c", eggTypeId = "basic_egg", state = "incubating", incubatorSlot = 2, hatchAt = 5 },
		},
		island = {
			incubatorSlots = 3,
			nests = {
				nest_1 = { unlocked = true, lastCollectedAt = 0, dinoId = "d1" },
				nest_2 = { unlocked = false, lastCollectedAt = 0 },
			},
		},
	}

	T.test("selectors.productionLevel: nivel da melhoria ou zero", function()
		T.eq(Selectors.productionLevel(full), 3)
		T.eq(Selectors.productionLevel({ upgrades = {} }), 0)
		T.eq(Selectors.productionLevel(nil), 0)
	end)

	T.test("selectors.storedEggs: so os guardados, em ordem de id", function()
		local list = Selectors.storedEggs(full)
		T.eq(#list, 2)
		T.eq(list[1].id, "a")
		T.eq(list[2].id, "b")
		T.eq(#Selectors.storedEggs(nil), 0)
	end)

	T.test("selectors.incubatorSlots e freeIncubatorSlot: primeira vaga livre", function()
		T.eq(Selectors.incubatorSlots(full)[2].id, "c")
		T.eq(Selectors.freeIncubatorSlot(full), 1)
		full.eggs.d = { id = "d", eggTypeId = "basic_egg", state = "incubating", incubatorSlot = 1, hatchAt = 5 }
		T.eq(Selectors.freeIncubatorSlot(full), 3)
		full.eggs.e = { id = "e", eggTypeId = "basic_egg", state = "incubating", incubatorSlot = 3, hatchAt = 5 }
		T.eq(Selectors.freeIncubatorSlot(full), nil)
		T.eq(Selectors.freeIncubatorSlot(nil), nil)
		T.eq(next(Selectors.incubatorSlots(nil)), nil)
	end)

	T.test("selectors.nests: ordem da ilha; sem registro conta como bloqueado", function()
		local nests = Selectors.nests(full)
		T.eq(#nests, 6)
		T.eq(nests[1].id, "nest_1")
		T.eq(nests[1].unlocked, true)
		T.eq(nests[2].unlocked, false)
		T.eq(nests[3].unlocked, false)
		T.eq(nests[3].record, nil)
		T.eq(nests[6].index, 6)
		T.eq(Selectors.nests(nil)[1].unlocked, false)
	end)
end
