return function(T, Harness)
	local sandbox = Harness.new()
	local DinoList = sandbox.require("StarterPlayer/StarterPlayerScripts/Client/Core/DinoList")
	local Stats = sandbox.require("ReplicatedStorage/Shared/Modules/Stats")
	local Production = sandbox.require("ReplicatedStorage/Shared/Modules/Production")

	local function dino(id, speciesId, level)
		return {
			id = id,
			speciesId = speciesId,
			level = level,
			xp = 0,
			individual = { hp = 1, attack = 2, defense = 3, speed = 4 },
			skillIds = {},
			obtainedAt = 0,
		}
	end

	local state = {
		upgrades = { production = 2 },
		dinos = {
			a = dino("a", "mossling", 5),
			b = dino("b", "worldroot", 5),
			c = dino("c", "cragjaw", 12),
			d = dino("d", "puddlesnout", 5),
			e = dino("e", "especie_que_nao_existe", 1),
		},
	}

	T.test("dinolist.entry: especie, raridade, elemento e producao pelas formulas compartilhadas", function()
		local entry = DinoList.entry(state, state.dinos.c)
		T.eq(entry.name, "Cragjaw")
		T.eq(entry.rarity, "Rare")
		T.eq(entry.element, "Earth")
		T.eq(entry.rate, Production.rate("cragjaw", 12, 2))
		T.ok(entry.rate > Production.rate("cragjaw", 12, 0), "a melhoria de producao entra na conta")
	end)

	T.test("dinolist.entry: especie desconhecida nao quebra e nao produz", function()
		local entry = DinoList.entry(state, state.dinos.e)
		T.eq(entry.name, "especie_que_nao_existe")
		T.eq(entry.rarity, "Common")
		T.eq(entry.element, "None")
		T.eq(entry.rate, 0)
		T.eq(DinoList.stats(state.dinos.e), nil)
		T.eq(DinoList.speciesInfo("mossling").known, true)
		T.eq(DinoList.speciesInfo("x").known, false)
	end)

	T.test("dinolist.stats: usa Stats.derive", function()
		local derived = DinoList.stats(state.dinos.a)
		local expected = Stats.derive("mossling", 5, state.dinos.a.individual, nil)
		T.deepEq(derived, expected)
	end)

	T.test("dinolist.build: um item por dinossauro; sem estado, lista vazia", function()
		T.eq(#DinoList.build(state), 5)
		T.eq(#DinoList.build(nil), 0)
	end)

	T.test("dinolist.filter: raridade, elemento, ambos e nenhum", function()
		local all = DinoList.build(state)
		T.eq(#DinoList.filter(all, {}), 5)
		T.eq(#DinoList.filter(all, { rarity = "Common" }), 3)
		T.eq(#DinoList.filter(all, { element = "Water" }), 1)
		T.eq(#DinoList.filter(all, { rarity = "Rare", element = "Earth" }), 1)
		T.eq(#DinoList.filter(all, { rarity = "Epic" }), 0)
	end)

	T.test("dinolist.sortByLevel: nivel, depois raridade, nome e id; nao altera a lista original", function()
		local all = DinoList.build(state)
		local desc = DinoList.sortByLevel(all, true)
		local ids = {}
		for _, entry in desc do
			table.insert(ids, entry.id)
		end
		-- c (nivel 12); nivel 5: worldroot (Legendary), depois Common por nome (Mossling, Puddlesnout); e (nivel 1)
		T.deepEq(ids, { "c", "b", "a", "d", "e" })
		local asc = DinoList.sortByLevel(all, false)
		T.eq(asc[1].id, "e")
		T.eq(asc[5].id, "c")
		T.ok(all[1] ~= nil)
	end)
end
