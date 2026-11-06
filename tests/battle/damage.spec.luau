return function(T, Harness)
	local sandbox = Harness.new()
	local Damage = sandbox.require("ServerScriptService/Server/Battle/Damage")
	local Rng = sandbox.require("ServerScriptService/Server/Battle/Rng")
	local TurnOrder = sandbox.require("ServerScriptService/Server/Battle/TurnOrder")
	local BattleConfig = sandbox.require("ReplicatedStorage/Shared/Config/Battle")

	local function input(overrides)
		local base = {
			power = 40,
			skillElement = "Fire",
			attack = 20,
			defense = 10,
			defenderElement = "Fire",
			guarding = false,
		}
		for key, value in overrides or {} do
			base[key] = value
		end
		return base
	end

	T.test("dano: nunca abaixo do minimo", function()
		local rng = Rng.new(1)
		for _ = 1, 200 do
			local result = Damage.compute(input({ power = 1, attack = 1, defense = 1000 }), rng)
			T.ok(result.damage >= BattleConfig.Damage.MinDamage)
		end
	end)

	T.test("dano: vantagem de elemento causa mais que desvantagem", function()
		local strong = Damage.expected(input({ skillElement = "Water", defenderElement = "Fire" }))
		local neutral = Damage.expected(input())
		local weak = Damage.expected(input({ skillElement = "Fire", defenderElement = "Water" }))
		T.ok(strong > neutral and neutral > weak, `{strong} {neutral} {weak}`)
	end)

	T.test("dano: Earth recebe menos dano", function()
		local normal = Damage.expected(input({ skillElement = "Fire", defenderElement = "Fire" }))
		local earth = Damage.expected(input({ skillElement = "Fire", defenderElement = "Earth" }))
		T.ok(earth < normal)
	end)

	T.test("dano: guarda reduz o dano recebido", function()
		local open = Damage.expected(input({ power = 100 }))
		local guarded = Damage.expected(input({ power = 100, guarding = true }))
		T.ok(guarded < open)
	end)

	T.test("dano: ataque maior e defesa menor aumentam o dano", function()
		T.ok(Damage.expected(input({ attack = 40 })) > Damage.expected(input()))
		T.ok(Damage.expected(input({ defense = 5 })) > Damage.expected(input()))
	end)

	T.test("dano: variacao fica dentro da faixa configurada e e reproduzivel", function()
		local expected = 40 * (20 / 10) * BattleConfig.Damage.Scale
		local a, b = Rng.new(5), Rng.new(5)
		for _ = 1, 200 do
			local first = Damage.compute(input(), a)
			local second = Damage.compute(input(), b)
			T.eq(first.damage, second.damage)
			T.ok(first.damage >= math.floor(expected * BattleConfig.Damage.VarianceMin))
			T.ok(first.damage <= math.ceil(expected * BattleConfig.Damage.VarianceMax))
		end
	end)

	T.test("ordem: maior velocidade age primeiro", function()
		local order = TurnOrder.sort({
			{ unitId = "A1", speed = 5, guard = false },
			{ unitId = "B1", speed = 20, guard = false },
			{ unitId = "A2", speed = 10, guard = false },
		}, Rng.new(1))
		T.deepEq(order, { "B1", "A2", "A1" })
	end)

	T.test("ordem: defesa age antes, mesmo sendo mais lenta", function()
		local order = TurnOrder.sort({
			{ unitId = "A1", speed = 50, guard = false },
			{ unitId = "B1", speed = 1, guard = true },
		}, Rng.new(1))
		T.deepEq(order, { "B1", "A1" })
	end)

	T.test("ordem: empate e decidido pela RNG, reproduzivel e independente da ordem de entrada", function()
		local entries = {
			{ unitId = "A1", speed = 10, guard = false },
			{ unitId = "B1", speed = 10, guard = false },
			{ unitId = "A2", speed = 10, guard = false },
		}
		local reversed = { entries[3], entries[2], entries[1] }
		T.deepEq(TurnOrder.sort(entries, Rng.new(8)), TurnOrder.sort(reversed, Rng.new(8)))
		local outcomes = {}
		for seed = 1, 30 do
			outcomes[table.concat(TurnOrder.sort(entries, Rng.new(seed)), ",")] = true
		end
		local distinct = 0
		for _ in outcomes do
			distinct += 1
		end
		T.ok(distinct > 1, "empates deveriam variar com a seed")
	end)

	T.test("ordem: nao altera a lista recebida", function()
		local entries = {
			{ unitId = "B1", speed = 1, guard = false },
			{ unitId = "A1", speed = 9, guard = false },
		}
		TurnOrder.sort(entries, Rng.new(1))
		T.eq(entries[1].unitId, "B1")
	end)
end
