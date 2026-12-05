return function(T, Harness)
	local sandbox = Harness.new()
	local Eggs = sandbox.require("ReplicatedStorage/Shared/Config/Eggs")
	local Xp = sandbox.require("ReplicatedStorage/Shared/Modules/Xp")
	local Production = sandbox.require("ReplicatedStorage/Shared/Modules/Production")
	local Upgrades = sandbox.require("ReplicatedStorage/Shared/Config/Upgrades")
	local Shop = sandbox.require("ReplicatedStorage/Shared/Config/Shop")
	local Island = sandbox.require("ReplicatedStorage/Shared/Config/Island")
	local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")
	local Economy = sandbox.require("ReplicatedStorage/Shared/Config/Economy")

	T.test("ovos: a soma das chances de cada ovo e exatamente 100%", function()
		T.eq(#Eggs.List, 4)
		for _, egg in Eggs.List do
			local total = 0
			for _, drop in egg.drops do
				T.eq(drop.chanceBp % 1, 0, `{egg.id}: chance nao inteira`)
				T.ok(drop.chanceBp > 0)
				total += drop.chanceBp
			end
			T.eq(total, Eggs.TotalBp, egg.id)
			T.eq(Eggs.TotalBp, 10000)
		end
	end)

	T.test("ovos: so usa especies conhecidas, sem repeticao", function()
		for _, egg in Eggs.List do
			local seen = {}
			for _, drop in egg.drops do
				T.ok(Species.ById[drop.speciesId] ~= nil, drop.speciesId)
				T.no(seen[drop.speciesId], `repetida em {egg.id}`)
				seen[drop.speciesId] = true
			end
		end
	end)

	T.test("ovos: distribuicao por raridade bate com a tabela da arquitetura", function()
		local function byRarity(eggId)
			local result = {}
			for _, drop in Eggs.ById[eggId].drops do
				local rarity = Species.ById[drop.speciesId].rarity
				result[rarity] = (result[rarity] or 0) + drop.chanceBp
			end
			return result
		end
		local function check(eggId, expected)
			local actual = byRarity(eggId)
			for rarity, expectedBp in expected do
				T.eq(actual[rarity], expectedBp, `{eggId}.{rarity}`)
			end
			local total = 0
			for _, bp in actual do
				total += bp
			end
			T.eq(total, Eggs.TotalBp, `{eggId} total`)
		end
		check("basic_egg", { Common = 8000, Rare = 1800, Epic = 130, Legendary = 70 })
		check("forest_egg", { Common = 4100, Rare = 4200, Epic = 1325, Legendary = 375 })
		check("volcano_egg", { Common = 2000, Rare = 2800, Epic = 3400, Legendary = 1800 })
		check("crystal_egg", { Epic = 2500, Legendary = 7500 })
	end)

	T.test("xp: a curva gera 20, 35, 55, 80", function()
		T.eq(Xp.forLevel(1), 20)
		T.eq(Xp.forLevel(2), 35)
		T.eq(Xp.forLevel(3), 55)
		T.eq(Xp.forLevel(4), 80)
		T.eq(Xp.forLevel(0), 0)
		T.eq(Xp.forLevel(1.5), 0)
	end)

	T.test("xp: apply sobe varios niveis e guarda o resto", function()
		local result = Xp.apply(1, 0, 20 + 35 + 5)
		T.eq(result.level, 3)
		T.eq(result.xp, 5)
		T.eq(result.levelsGained, 2)
		T.eq(result.xpUsed, 60)
	end)

	T.test("xp: apply respeita o nivel maximo e nao acumula alem dele", function()
		local result = Xp.apply(29, 0, 1e9)
		T.eq(result.level, 30)
		T.eq(result.xp, 0)
		T.eq(result.levelsGained, 1)
		T.eq(result.xpUsed, Xp.forLevel(29))
		local capped = Xp.apply(30, 0, 100)
		T.eq(capped.level, 30)
		T.eq(capped.xpUsed, 0)
	end)

	T.test("xp: quantidade nao positiva nao muda nada", function()
		local result = Xp.apply(2, 10, 0)
		T.eq(result.level, 2)
		T.eq(result.xp, 10)
		T.eq(result.xpUsed, 0)
	end)

	T.test("producao: taxa por raridade, nivel e melhoria", function()
		T.eq(Production.rate("mossling", 1, 0), Species.ById.mossling.baseProduction)
		T.eq(Production.rate("solarex", 1, 0), 50)
		T.eq(math.floor(Production.rate("mossling", 26, 0) * 1000 + 0.5), 2000) -- +4% x 25
		T.eq(math.floor(Production.rate("thornback", 1, 5) * 1000 + 0.5), 6000) -- +50%
		T.eq(Production.rate("not_a_species", 1, 0), 0)
		T.eq(Production.rate("mossling", 999, 0), Production.rate("mossling", 30, 0))
	end)

	T.test("producao: acumulo tem teto e relogio para tras vale zero", function()
		T.eq(Production.pending(2, 1000, 1010), 20)
		T.eq(Production.pending(2, 1000, 1000 + 999999), 7200)
		T.eq(Production.pending(2, 1000, 900), 0)
		T.eq(Production.pending(0, 0, 100), 0)
	end)

	T.test("producao: offline usa 50% e teto de 8 horas", function()
		T.eq(Production.offline(4, 0, 100), 200)
		T.eq(Production.offline(4, 0, 100 * 3600), 4 * 0.5 * 8 * 3600)
		T.eq(Production.offline(4, 500, 100), 0)
	end)

	T.test("melhorias: custo cresce x1,6 e termina no nivel maximo", function()
		T.eq(Upgrades.costForNext("production", 0), 250)
		T.eq(Upgrades.costForNext("production", 1), 400)
		T.eq(Upgrades.costForNext("production", 2), 640)
		T.eq(Upgrades.costForNext("production", 20), nil)
		T.eq(Upgrades.costForNext("nope", 0), nil)
	end)

	T.test("loja: precos de ovos e comida vem das tabelas de origem", function()
		T.eq(Shop.Items.basic_egg.unitPrice, 100)
		T.eq(Shop.Items.volcano_egg.eggTypeId, "volcano_egg")
		T.eq(Shop.Items.basic.unitPrice, 5)
		T.eq(next(Shop.GemItems), nil)
	end)

	T.test("economia: limites de volume e de frequencia vem de Config/Economy", function()
		T.eq(Economy.MaxDinos, 500)
		T.eq(Economy.MaxStoredEggs, 50)
		T.deepEq(Economy.RateLimits.Default, { burst = 16, perSecond = 8 })
		T.deepEq(Economy.RateLimits.Rules.BattleAction, { burst = 8, perSecond = 4 })
		T.eq(Economy.RateLimits.Rules.RequestSnapshot.perSecond, 0.2)
		T.eq(Economy.RateLimits.RecentRequestIds, 64)
	end)

	T.test("comida: tipo basic define consumo e XP", function()
		local Food = sandbox.require("ReplicatedStorage/Shared/Config/Food")
		T.eq(Food.Items.basic.foodCost, 1)
		T.eq(Food.Items.basic.xp, 10)
		T.eq(Food.DefaultId, "basic")
	end)

	T.test("ilha: seis ninhos e precos de abertura para os quatro ultimos", function()
		T.eq(#Island.NestIds, 6)
		for index = Island.StartingUnlockedNests + 1, Island.NestCount do
			T.ok(Island.NestPrices[Island.NestIds[index]] ~= nil)
		end
	end)
end
