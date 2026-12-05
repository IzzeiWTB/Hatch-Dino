return function(T, Harness)
	local sandbox = Harness.new()
	local Species = sandbox.require("ReplicatedStorage/Shared/Config/Species")
	local Skills = sandbox.require("ReplicatedStorage/Shared/Config/Skills")
	local Elements = sandbox.require("ReplicatedStorage/Shared/Config/Elements")

	local IDS = {
		-- Common (8)
		"mossling",
		"pebbletop",
		"puddlesnout",
		"cindertail",
		"briarwhisk",
		"flintpaw",
		"sparkfin",
		"emberkit",
		-- Rare (8)
		"thornback",
		"cragjaw",
		"rippleclaw",
		"emberhorn",
		"vinecrest",
		"ironbeak",
		"frostbite",
		"flarewing",
		-- Epic (5)
		"abyssfin",
		"stonecrown",
		"stormscale",
		"lavarock",
		"barkwarden",
		-- Legendary (5)
		"worldroot",
		"solarex",
		"tidebringer",
		"titanstone",
		"auroravine",
	}
	local RARITY_PRODUCTION = { Common = 1, Rare = 4, Epic = 15, Legendary = 50 }
	local RARITY_COUNT = { Common = 8, Rare = 8, Epic = 5, Legendary = 5 }

	T.test("especies: exatamente as 26 catalogadas, com ids exatos", function()
		local count = 0
		for id in Species.ById do
			count += 1
			T.ok(table.find(IDS, id) ~= nil, `id inesperado {id}`)
		end
		T.eq(count, 26)
		for _, id in IDS do
			T.ok(Species.ById[id] ~= nil, `falta {id}`)
			T.eq(Species.ById[id].id, id)
		end
		T.eq(#Species.List, 26)
	end)

	T.test("especies: campos obrigatorios validos", function()
		for _, id in IDS do
			local s = Species.ById[id]
			T.eq(type(s.name), "string")
			T.ok(RARITY_PRODUCTION[s.rarity] ~= nil, `raridade de {id}`)
			T.ok(table.find(Elements.Order, s.element) ~= nil, `elemento de {id}`)
			for _, key in { "hp", "attack", "defense", "speed" } do
				T.ok(s.baseStats[key] > 0, `{id}.{key}`)
			end
			T.ok(s.baseProduction > 0)
		end
	end)

	T.test("especies: producao-base e elemento seguem a tabela da arquitetura", function()
		local counts = { Common = 0, Rare = 0, Epic = 0, Legendary = 0 }
		for _, id in IDS do
			local s = Species.ById[id]
			T.eq(s.baseProduction, RARITY_PRODUCTION[s.rarity], id)
			counts[s.rarity] += 1
		end
		T.deepEq(counts, RARITY_COUNT)
		T.eq(Species.ById.mossling.element, "Nature")
		T.eq(Species.ById.cindertail.element, "Fire")
		T.eq(Species.ById.abyssfin.element, "Water")
		T.eq(Species.ById.stonecrown.element, "Earth")
		T.eq(Species.ById.worldroot.rarity, "Legendary")
		T.eq(Species.ById.solarex.element, "Fire")
	end)

	T.test("especies: skillIds apontam para ataque basico e especial existentes", function()
		for _, id in IDS do
			local s = Species.ById[id]
			T.eq(#s.skillIds, 2, id)
			T.eq(Skills.ById[s.skillIds[1]].kind, "basic", id)
			T.eq(Skills.ById[s.skillIds[2]].kind, "special", id)
		end
	end)

	T.test("especies: raridade maior tem atributos-base maiores no total", function()
		local function total(s)
			return s.baseStats.hp + s.baseStats.attack * 3 + s.baseStats.defense * 3 + s.baseStats.speed * 3
		end
		local order = { "Common", "Rare", "Epic", "Legendary" }
		local minimum = {}
		local maximum = {}
		for _, s in Species.List do
			local value = total(s)
			minimum[s.rarity] = math.min(minimum[s.rarity] or value, value)
			maximum[s.rarity] = math.max(maximum[s.rarity] or value, value)
		end
		for i = 2, #order do
			T.ok(minimum[order[i]] > maximum[order[i - 1]], order[i])
		end
	end)

	T.test("habilidades: guard e universal e ataques tem poder", function()
		T.eq(Skills.ById[Skills.GuardId].kind, "guard")
		for _, skill in Skills.List do
			if skill.kind == "basic" or skill.kind == "special" then
				T.ok(skill.power > 0, skill.id)
			end
			if skill.element ~= nil then
				T.ok(table.find(Elements.Order, skill.element) ~= nil, skill.id)
			end
		end
	end)
end
