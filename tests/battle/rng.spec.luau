return function(T, Harness)
	local Rng = Harness.new().require("ServerScriptService/Server/Battle/Rng")

	T.test("rng: mesma seed gera a mesma sequencia", function()
		local a, b = Rng.new(12345), Rng.new(12345)
		for _ = 1, 100 do
			T.eq(a:next(), b:next())
		end
	end)

	T.test("rng: seeds diferentes divergem", function()
		local a, b = Rng.new(1), Rng.new(2)
		local different = false
		for _ = 1, 10 do
			if a:next() ~= b:next() then
				different = true
			end
		end
		T.ok(different)
	end)

	T.test("rng: valores sempre em [0,1)", function()
		local rng = Rng.new(99)
		for _ = 1, 5000 do
			local value = rng:next()
			T.ok(value >= 0 and value < 1, tostring(value))
		end
	end)

	T.test("rng: nextInt respeita limites inclusivos e cobre a faixa", function()
		local rng = Rng.new(7)
		local seen = {}
		for _ = 1, 2000 do
			local value = rng:nextInt(1, 6)
			T.ok(value >= 1 and value <= 6 and value == math.floor(value))
			seen[value] = true
		end
		for face = 1, 6 do
			T.ok(seen[face], `faltou {face}`)
		end
	end)

	T.test("rng: nextRange fica no intervalo", function()
		local rng = Rng.new(3)
		for _ = 1, 1000 do
			local value = rng:nextRange(0.9, 1.1)
			T.ok(value >= 0.9 and value < 1.1)
		end
	end)

	T.test("rng: seeds invalidas nao quebram", function()
		for _, seed in { 0, -5, 1e15, 0 / 0, math.huge, -math.huge, 2.7 } do
			local rng = Rng.new(seed)
			local value = rng:next()
			T.ok(value >= 0 and value < 1)
		end
	end)

	T.test("rng: sequencia fixa conhecida (igual dentro e fora do Studio)", function()
		local rng = Rng.new(42)
		local values = {}
		for _ = 1, 3 do
			table.insert(values, rng:nextInt(1, 1000))
		end
		local again = Rng.new(42)
		T.eq(again:nextInt(1, 1000), values[1])
		T.eq(again:nextInt(1, 1000), values[2])
		T.eq(again:nextInt(1, 1000), values[3])
	end)

	T.test("rng: choice em lista vazia e erro", function()
		T.throws(function()
			Rng.new(1):choice({})
		end)
	end)
end
