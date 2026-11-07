return function(T, Harness)
	local function load()
		local sandbox = Harness.new()
		return sandbox.require("ReplicatedStorage/Shared/Visual/DinoModelFactory"),
			sandbox.require("ReplicatedStorage/Shared/Config/Species"),
			sandbox.require("ReplicatedStorage/Shared/Visual/Rarity")
	end

	T.test("dino model: toda especie gera um modelo dentro do limite de partes", function()
		local Factory, Species = load()
		for _, species in Species.List do
			local model = Factory.build(species.id)
			local count = 0
			for _, child in model:GetChildren() do
				T.eq(child.ClassName, "Part", `{species.id}.{child.Name} nao e Part`)
				count += 1
			end
			T.ok(count >= 8 and count <= Factory.MAX_PARTS, `{species.id} tem {count} partes`)
			T.eq(model.PrimaryPart.Name, "Body")
			T.eq(model.Name, species.name)
		end
	end)

	T.test("dino model: partes ancoradas, sem colisao e com nomes unicos", function()
		local Factory, Species = load()
		for _, species in Species.List do
			local names = {}
			for _, part in Factory.build(species.id):GetChildren() do
				T.eq(part.Anchored, true)
				T.eq(part.CanCollide, false)
				T.eq(part.CanQuery, false)
				T.no(names[part.Name], `nome repetido {part.Name}`)
				names[part.Name] = true
			end
		end
	end)

	T.test("dino model: atributos de especie, elemento, raridade e distancia do chao", function()
		local Factory, Species, Rarity = load()
		for _, species in Species.List do
			local model = Factory.build(species.id)
			T.eq(model:GetAttribute("SpeciesId"), species.id)
			T.eq(model:GetAttribute("Element"), species.element)
			T.eq(model:GetAttribute("Rarity"), species.rarity)
			T.eq(model:GetAttribute("GroundOffset"), 1.9 * Rarity.get(species.rarity).modelScale)
		end
	end)

	T.test("dino model: raridade maior fica maior e epic/legendary tem gema", function()
		local Factory = load()
		local common = Factory.build("mossling")
		local legendary = Factory.build("worldroot")
		T.ok(legendary.PrimaryPart.Size.X > common.PrimaryPart.Size.X)
		T.no(common:FindFirstChild("Gem"))
		T.ok(legendary:FindFirstChild("Gem"))
		T.ok(Factory.build("abyssfin"):FindFirstChild("Gem"))
		T.no(Factory.build("thornback"):FindFirstChild("Gem"))
	end)

	T.test("dino model: elementos diferentes tem detalhes diferentes", function()
		local Factory = load()
		T.ok(Factory.build("cindertail"):FindFirstChild("Flame"))
		T.ok(Factory.build("puddlesnout"):FindFirstChild("HeadFin"))
		T.ok(Factory.build("mossling"):FindFirstChild("LeafLeft"))
		T.ok(Factory.build("pebbletop"):FindFirstChild("SpikeFront"))
	end)

	T.test("dino model: especies do mesmo elemento nao sao identicas", function()
		local Factory = load()
		local a = Factory.build("mossling")
		local b = Factory.build("thornback")
		local differs = a.Head.Size ~= b.Head.Size or a.Body.Color ~= b.Body.Color or a.Tail.Position ~= b.Tail.Position
		T.ok(differs)
	end)

	T.test("dino model: mesma especie gera sempre o mesmo modelo", function()
		local Factory = load()
		local a = Factory.build("cragjaw")
		local b = Factory.build("cragjaw")
		T.eq(a.Head.Size, b.Head.Size)
		T.eq(a.Body.Color, b.Body.Color)
		T.ok(a ~= b)
	end)

	T.test("dino model: especie desconhecida devolve modelo neutro sem quebrar", function()
		local Factory = load()
		local model = Factory.build("nao_existe")
		T.eq(model.Name, "Unknown")
		T.ok(#model:GetChildren() <= Factory.MAX_PARTS)
	end)

	T.test("visual rarity: ordem, posicao e fallback", function()
		local _, _, Rarity = load()
		T.eq(Rarity.rank("Common"), 1)
		T.eq(Rarity.rank("Legendary"), 4)
		T.eq(Rarity.rank("x"), 0)
		T.eq(Rarity.get("x"), Rarity.Styles.Common)
	end)
end
