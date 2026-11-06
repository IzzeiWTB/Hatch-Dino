return function(T, Harness)
	local sandbox = Harness.new()
	local Stats = sandbox.require("ReplicatedStorage/Shared/Modules/Stats")
	local StatFormula = sandbox.require("ReplicatedStorage/Shared/Config/StatFormula")
	local Economy = sandbox.require("ReplicatedStorage/Shared/Config/Economy")
	local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")

	local ZERO = { hp = 0, attack = 0, defense = 0, speed = 0 }

	T.test("stats: nivel 1 sem individual devolve atributos-base", function()
		local base = Species.ById.mossling.baseStats
		local s = Stats.derive("mossling", 1, ZERO, nil)
		T.deepEq(s, { hp = base.hp, attack = base.attack, defense = base.defense, speed = base.speed })
	end)

	T.test("stats: deterministico", function()
		local individual = { hp = 3, attack = 2, defense = 1, speed = 4 }
		T.deepEq(Stats.derive("cragjaw", 7, individual, nil), Stats.derive("cragjaw", 7, individual, nil))
	end)

	T.test("stats: nivel maior nunca reduz atributos e HP cresce", function()
		local previous = Stats.derive("thornback", 1, ZERO, nil)
		for level = 2, Economy.MaxLevel do
			local current = Stats.derive("thornback", level, ZERO, nil)
			T.ok(current.hp > previous.hp, `hp nivel {level}`)
			T.ok(current.attack >= previous.attack and current.defense >= previous.defense, `nivel {level}`)
			T.ok(current.speed >= previous.speed, `nivel {level}`)
			previous = current
		end
	end)

	T.test("stats: nivel maximo tem fonte unica em Economy", function()
		T.eq((StatFormula :: any).MaxLevel, nil)
		T.deepEq(
			Stats.derive("mossling", Economy.MaxLevel + 1, ZERO, nil),
			Stats.derive("mossling", Economy.MaxLevel, ZERO, nil)
		)
		T.ok(
			Stats.derive("mossling", Economy.MaxLevel, ZERO, nil).hp
				> Stats.derive("mossling", Economy.MaxLevel - 1, ZERO, nil).hp
		)
	end)

	T.test("stats: respeita nivel maximo e minimo", function()
		local atMax = Stats.derive("solarex", Economy.MaxLevel, ZERO, nil)
		T.deepEq(Stats.derive("solarex", Economy.MaxLevel + 50, ZERO, nil), atMax)
		T.deepEq(Stats.derive("solarex", 0, ZERO, nil), Stats.derive("solarex", 1, ZERO, nil))
		T.deepEq(Stats.derive("solarex", -3, ZERO, nil), Stats.derive("solarex", 1, ZERO, nil))
	end)

	T.test("stats: resultado sao inteiros positivos", function()
		for _, species in Species.List do
			for _, level in { 1, 2, 15, Economy.MaxLevel } do
				local s = Stats.derive(species.id, level, { hp = 1, attack = 1, defense = 1, speed = 1 }, nil)
				for _, value in { s.hp, s.attack, s.defense, s.speed } do
					T.eq(value, math.floor(value))
					T.ok(value > 0)
				end
			end
		end
	end)

	T.test("stats: individual altera e e limitado", function()
		local base = Stats.derive("pebbletop", 5, ZERO, nil)
		local better = Stats.derive("pebbletop", 5, { hp = 5, attack = 5, defense = 5, speed = 5 }, nil)
		T.ok(better.hp > base.hp and better.attack > base.attack)
		local huge = Stats.derive("pebbletop", 5, { hp = 1e9, attack = 1e9, defense = 1e9, speed = 1e9 }, nil)
		local max = StatFormula.IndividualMax
		local capped = Stats.derive("pebbletop", 5, { hp = max, attack = max, defense = max, speed = max }, nil)
		T.deepEq(huge, capped)
		local negative = Stats.derive("pebbletop", 5, { hp = -9, attack = -9, defense = -9, speed = -9 }, nil)
		T.deepEq(negative, base)
	end)

	T.test("stats: dados invalidos nao produzem NaN", function()
		local nan = 0 / 0
		local s = Stats.derive("mossling", nan, { hp = nan, attack = 0, defense = 0, speed = 0 }, nil)
		T.deepEq(s, Stats.derive("mossling", 1, ZERO, nil))
	end)

	T.test("stats: especie desconhecida e erro", function()
		T.throws(function()
			Stats.derive("nope", 1, ZERO, nil)
		end, "nope")
	end)

	T.test("stats: mutacao desconhecida nao altera atributos", function()
		T.deepEq(Stats.derive("mossling", 3, ZERO, "ghost"), Stats.derive("mossling", 3, ZERO, nil))
	end)

	T.test("stats: nao modifica a entrada", function()
		local individual = { hp = 1, attack = 2, defense = 3, speed = 4 }
		Stats.derive("mossling", 4, individual, nil)
		T.deepEq(individual, { hp = 1, attack = 2, defense = 3, speed = 4 })
	end)
end
