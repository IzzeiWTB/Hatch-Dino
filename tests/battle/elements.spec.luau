return function(T, Harness)
	local sandbox = Harness.new()
	local ElementChart = sandbox.require("ReplicatedStorage/Shared/Modules/ElementChart")
	local Elements = sandbox.require("ReplicatedStorage/Shared/Config/Elements")

	T.test("elementos: quatro elementos do MVP", function()
		T.deepEq(Elements.Order, { "Fire", "Water", "Nature", "Earth" })
	end)

	T.test("elementos: Water forte contra Fire, Fire contra Nature, Nature contra Water", function()
		T.eq(ElementChart.multiplier("Water", "Fire"), 1.5)
		T.eq(ElementChart.multiplier("Fire", "Nature"), 1.5)
		T.eq(ElementChart.multiplier("Nature", "Water"), 1.5)
	end)

	T.test("elementos: relacao inversa e fraca", function()
		T.eq(ElementChart.multiplier("Fire", "Water"), 0.75)
		T.eq(ElementChart.multiplier("Nature", "Fire"), 0.75)
		T.eq(ElementChart.multiplier("Water", "Nature"), 0.75)
	end)

	T.test("elementos: mesmo elemento e neutro", function()
		T.eq(ElementChart.multiplier("Fire", "Fire"), 1)
		T.eq(ElementChart.multiplier("Water", "Water"), 1)
		T.eq(ElementChart.multiplier("Nature", "Nature"), 1)
	end)

	T.test("elementos: Earth ataca neutro e recebe 0,9", function()
		T.eq(ElementChart.multiplier("Earth", "Fire"), 1)
		T.eq(ElementChart.multiplier("Earth", "Water"), 1)
		T.eq(ElementChart.multiplier("Fire", "Earth"), 0.9)
		T.eq(ElementChart.multiplier("Water", "Earth"), 0.9)
		T.eq(ElementChart.multiplier("Earth", "Earth"), 0.9)
	end)

	T.test("elementos: multiplicadores vem da configuracao", function()
		T.eq(Elements.StrongMultiplier, 1.5)
		T.eq(Elements.WeakMultiplier, 0.75)
		T.eq(Elements.DefenseMultiplier.Earth, 0.9)
		local custom = ElementChart.multiplier("Water", "Fire", {
			Order = Elements.Order,
			Advantage = Elements.Advantage,
			StrongMultiplier = 2,
			WeakMultiplier = 0.5,
			DefenseMultiplier = {},
		})
		T.eq(custom, 2)
	end)

	T.test("elementos: elemento desconhecido e erro", function()
		T.throws(function()
			ElementChart.multiplier("Shadow", "Fire")
		end, "Shadow")
	end)

	T.test("elementos: toda relacao de vantagem usa elementos validos", function()
		for attacker, defender in Elements.Advantage do
			T.ok(table.find(Elements.Order, attacker) ~= nil, attacker)
			T.ok(table.find(Elements.Order, defender) ~= nil, defender)
		end
	end)
end
