local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Island = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Island")
		ctx.Builder = ctx.sandbox.require("ServerScriptService/Server/World/IslandBuilder")
		ctx.NestView = ctx.sandbox.require("ServerScriptService/Server/World/NestView")
		ctx.islands = function()
			return ctx.sandbox.workspace:FindFirstChild("Islands")
		end
		return ctx
	end

	local function valid(ctx, player)
		local ok, reason = ctx.PlayerData.validate(ctx.data(player))
		T.ok(ok, `invariantes: {reason}`)
	end

	local function newDino(ctx, player, speciesId)
		local dino = ctx.svc.DinoService.Create(player, speciesId or "mossling")
		return dino.id
	end

	local function fakeFactory(ctx, calls)
		local g = ctx.sandbox.environment
		return function(speciesId)
			table.insert(calls, speciesId)
			local model = g.Instance.new("Model")
			model.Name = `fake_{speciesId}`
			local part = g.Instance.new("Part")
			part.Name = "Body"
			part.Parent = model
			model.PrimaryPart = part
			return model
		end
	end

	-- Ilha e slots ----------------------------------------------------------------------------------

	T.test("ilha: o jogador recebe Island_1 com terreno, areas, 6 ninhos e estrutura principal", function()
		local ctx = setup()
		local player = ctx.join(1)
		local island = ctx.islands():FindFirstChild("Island_1")
		T.ok(island ~= nil, "Workspace.Islands.Island_1")
		T.eq(island:GetAttribute("Slot"), 1)
		T.eq(island:GetAttribute("OwnerUserId"), 1)
		for _, name in { "Terrain", "BuildArea", "UpgradeArea", "MainStructure", "IncubationArea", "Spawn" } do
			T.ok(island:FindFirstChild(name) ~= nil, name)
		end
		for _, nestId in ctx.Island.NestIds do
			local nest = island:FindFirstChild(nestId)
			T.ok(nest ~= nil, nestId)
			T.eq(nest:GetAttribute("NestId"), nestId)
			T.eq(nest:GetAttribute("OwnerUserId"), 1)
			local prompt = nest:FindFirstChild("Base"):FindFirstChild("Prompt")
			T.ok(prompt ~= nil and prompt:IsA("ProximityPrompt"), "ProximityPrompt")
			T.eq(prompt:GetAttribute("NestId"), nestId)
			T.eq(prompt:GetAttribute("OwnerUserId"), 1)
		end
		T.eq(ctx.svc.IslandService.GetSlot(player), 1)
		T.eq(ctx.svc.IslandService.GetIsland(player), island)
	end)

	T.test("ilha: ninhos abertos e bloqueados seguem os dados do jogador", function()
		local ctx = setup()
		local player = ctx.join(1)
		local island = ctx.islands():FindFirstChild("Island_1")
		for index, nestId in ctx.Island.NestIds do
			T.eq(island:FindFirstChild(nestId):GetAttribute("Unlocked"), index <= ctx.Island.StartingUnlockedNests)
			T.eq(island:FindFirstChild(nestId):GetAttribute("Occupied"), false)
		end
		valid(ctx, player)
	end)

	T.test("ilha: o personagem e levado para a ilha e o respawn tambem", function()
		local ctx = setup()
		local player = ctx.join(1)
		local island = ctx.islands():FindFirstChild("Island_1")
		T.eq(player.RespawnLocation, island:FindFirstChild("Spawn"))
		local anchor = ctx.svc.IslandService.GetAnchor(player)
		T.eq(player.Character:GetPivot(), anchor)
		local center = ctx.Builder.positionFor(1)
		T.ok((anchor.Position - center).Magnitude < ctx.Island.Layout.Size / 2, "dentro da ilha")

		-- Personagem novo (respawn) tambem vai para la.
		local fresh = ctx.newCharacter()
		player.Character = fresh
		player.CharacterAdded:Fire(fresh)
		Support.settle(2)
		T.eq(fresh:GetPivot(), anchor)
	end)

	T.test("ilha: jogador sem personagem ainda nao quebra, e o primeiro personagem vai para a ilha", function()
		local ctx = setup()
		local player = ctx.join(1, { noCharacter = true })
		T.ok(ctx.islands():FindFirstChild("Island_1") ~= nil)
		local fresh = ctx.newCharacter()
		player.Character = fresh
		player.CharacterAdded:Fire(fresh)
		Support.settle(2)
		T.eq(fresh:GetPivot(), ctx.svc.IslandService.GetAnchor(player))
	end)

	T.test("ilha: dois jogadores tem slots, ilhas e dados separados", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		local service = ctx.svc.IslandService
		T.eq(service.GetSlot(alice), 1)
		T.eq(service.GetSlot(bob), 2)
		local islandA = ctx.islands():FindFirstChild("Island_1")
		local islandB = ctx.islands():FindFirstChild("Island_2")
		T.ok(islandA ~= islandB)
		T.eq(islandA:GetAttribute("OwnerUserId"), 1)
		T.eq(islandB:GetAttribute("OwnerUserId"), 2)
		T.eq(islandB:FindFirstChild("nest_1"):GetAttribute("OwnerUserId"), 2)
		T.ok(
			(service.GetAnchor(alice).Position - service.GetAnchor(bob).Position).Magnitude > ctx.Island.Layout.Size,
			"ilhas longe uma da outra"
		)
		T.ok(alice.RespawnLocation ~= bob.RespawnLocation)
		T.ok(ctx.data(alice) ~= ctx.data(bob))

		-- Colocar um dinossauro na ilha de um nao aparece na do outro.
		local dinoId = newDino(ctx, alice)
		T.eq(ctx.request(alice, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" }).code, "OK")
		T.eq(islandA:FindFirstChild("nest_1"):GetAttribute("Occupied"), true)
		T.eq(islandB:FindFirstChild("nest_1"):GetAttribute("Occupied"), false)
		T.eq(ctx.data(bob).island.nests.nest_1.dinoId, nil)
	end)

	T.test("ilha: o slot e liberado na saida, a ilha some e o proximo jogador o reaproveita", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		ctx.leave(alice)
		T.eq(ctx.islands():FindFirstChild("Island_1"), nil)
		T.ok(ctx.islands():FindFirstChild("Island_2") ~= nil, "a do outro continua")
		T.eq(ctx.svc.IslandService.GetSlot(bob), 2)
		T.eq(ctx.svc.IslandService.GetSlot(alice), nil)
		local carol = ctx.join(3)
		T.eq(ctx.svc.IslandService.GetSlot(carol), 1)
		T.eq(ctx.islands():FindFirstChild("Island_1"):GetAttribute("OwnerUserId"), 3)
		local again = ctx.join(1)
		T.eq(ctx.svc.IslandService.GetSlot(again), 3)
	end)

	T.test("ilha: o slot nunca e salvo", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.DataService.SaveNow(player)
		local encoded = string.lower(serde.encode("json", ctx.stored(1)))
		T.no(string.find(encoded, "slot", 1, true) ~= nil and string.find(encoded, "island_", 1, true) ~= nil)
		T.eq(ctx.data(player).island.slot, nil)
		T.eq(ctx.stored(1).data.island.slot, nil)
	end)

	T.test("ilha: sem slot livre o jogador entra sem ilha e sem erro", function()
		local ctx = setup()
		local service = ctx.svc.IslandService
		local count = ctx.Island.MaxIslands
		local players = {}
		for userId = 1, count do
			table.insert(players, ctx.joinNoWait(userId, { noCharacter = true }))
		end
		Support.settle(count * 2 + 20)
		T.eq(service.GetSlot(players[count]), count)
		local extra = ctx.join(count + 1)
		T.ok(ctx.data(extra) ~= nil)
		T.eq(service.GetSlot(extra), nil)
		T.eq(ctx.islands():FindFirstChild(`Island_{count + 1}`), nil)
	end)

	T.test("ilha: MaxIslands cobre Players.MaxPlayers e as ilhas nao se tocam nem tocam o Baseplate", function()
		local ctx = setup()
		T.ok(ctx.Island.MaxIslands >= ctx.sandbox.fakes.Players.MaxPlayers)
		T.ok(ctx.Island.MaxIslands >= 100, "cobre o maximo comum de um servidor Roblox")
		local project = serde.decode("json", fs.readFile("default.project.json"))
		local base = project.tree.Workspace.Baseplate["$properties"]
		local half = ctx.Island.Layout.Size / 2
		local boxes = {}
		for slot = 1, ctx.Island.MaxIslands do
			local center = ctx.Builder.positionFor(slot)
			table.insert(
				boxes,
				{ minX = center.X - half, maxX = center.X + half, minZ = center.Z - half, maxZ = center.Z + half }
			)
		end
		local baseBox = {
			minX = base.Position[1] - base.Size[1] / 2,
			maxX = base.Position[1] + base.Size[1] / 2,
			minZ = base.Position[3] - base.Size[3] / 2,
			maxZ = base.Position[3] + base.Size[3] / 2,
		}
		local function overlaps(a, b)
			return a.minX < b.maxX and a.maxX > b.minX and a.minZ < b.maxZ and a.maxZ > b.minZ
		end
		for first = 1, #boxes do
			T.no(overlaps(boxes[first], baseBox), `ilha {first} sobre o Baseplate`)
			for second = first + 1, #boxes do
				T.no(overlaps(boxes[first], boxes[second]), `ilhas {first} e {second}`)
			end
		end
	end)

	-- IslandBuilder ----------------------------------------------------------------------------------

	T.test("builder: gera a ilha inteira com tudo ancorado e dentro do terreno", function()
		local ctx = setup()
		local built = ctx.Builder.build(5, 77, nil, nil)
		local model = built.model
		T.eq(model.Name, "Island_5")
		T.eq(model.PrimaryPart, model:FindFirstChild("Terrain"))
		local terrain = model:FindFirstChild("Terrain")
		local half = ctx.Island.Layout.Size / 2
		local center = ctx.Builder.positionFor(5)
		local parts = 0
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				parts += 1
				T.eq(part.Anchored, true, part.Name)
				if part ~= terrain then
					T.ok(math.abs(part.CFrame.Position.X - center.X) < half, `{part.Name} fora em x`)
					T.ok(math.abs(part.CFrame.Position.Z - center.Z) < half, `{part.Name} fora em z`)
					T.ok(part.CFrame.Position.Y > -0.01, `{part.Name} abaixo do chao`)
				end
			end
		end
		T.ok(parts > 20, "ilha completa")
		local count = 0
		for _ in built.nests do
			count += 1
		end
		T.eq(count, ctx.Island.NestCount)
		T.eq(built.spawn.ClassName, "SpawnLocation")
		T.eq(built.anchor.Position.Y > 0, true)
	end)

	T.test("builder: ninhos e areas nao se sobrepoem", function()
		local ctx = setup()
		local built = ctx.Builder.build(1, 1, nil, nil)
		local center = ctx.Builder.positionFor(1)
		local boxes = {}
		local function add(name, part, diameter)
			local sizeX = diameter or part.Size.X
			local sizeZ = diameter or part.Size.Z
			table.insert(boxes, {
				name = name,
				minX = part.CFrame.Position.X - sizeX / 2,
				maxX = part.CFrame.Position.X + sizeX / 2,
				minZ = part.CFrame.Position.Z - sizeZ / 2,
				maxZ = part.CFrame.Position.Z + sizeZ / 2,
			})
		end
		local model = built.model
		add("BuildArea", model:FindFirstChild("BuildArea"))
		add("UpgradeArea", model:FindFirstChild("UpgradeArea"))
		add("Pad", model:FindFirstChild("IncubationArea"):FindFirstChild("Pad"))
		add("Floor", model:FindFirstChild("MainStructure"):FindFirstChild("Floor"))
		add("Spawn", model:FindFirstChild("Spawn"))
		for nestId, nest in built.nests do
			add(nestId, nest:FindFirstChild("Base"), nest:FindFirstChild("Base").Size.Y)
		end
		for first = 1, #boxes do
			for second = first + 1, #boxes do
				local a, b = boxes[first], boxes[second]
				local overlap = a.minX < b.maxX and a.maxX > b.minX and a.minZ < b.maxZ and a.maxZ > b.minZ
				T.no(overlap, `{a.name} e {b.name} se sobrepoem`)
			end
		end
		T.ok(center.X > 0)
	end)

	T.test("builder: unlocked controla a cor e o atributo, e o texto do prompt entra", function()
		local ctx = setup()
		local built = ctx.Builder.build(
			1,
			9,
			{ nest_1 = true, nest_2 = false },
			{ actionText = "Open", objectText = "Nest" }
		)
		T.eq(built.nests.nest_1:GetAttribute("Unlocked"), true)
		T.eq(built.nests.nest_2:GetAttribute("Unlocked"), false)
		T.ok(built.nests.nest_1:FindFirstChild("Base").Color ~= built.nests.nest_2:FindFirstChild("Base").Color)
		local prompt = built.nests.nest_1:FindFirstChild("Base"):FindFirstChild("Prompt")
		T.eq(prompt.ActionText, "Open")
		T.eq(prompt.ObjectText, "Nest")
		T.eq(prompt.MaxActivationDistance, 12)
	end)

	T.test("builder: destruir a ilha remove tudo", function()
		local ctx = setup()
		local built = ctx.Builder.build(1, 1, nil, nil)
		local folder = ctx.sandbox.environment.Instance.new("Folder")
		built.model.Parent = folder
		T.ok(folder:FindFirstChild("Island_1") ~= nil)
		built.model:Destroy()
		T.eq(folder:FindFirstChild("Island_1"), nil)
	end)

	-- NestView -----------------------------------------------------------------------------------------

	T.test("ninho: setDino mostra o modelo, ancora as partes e troca ao mudar", function()
		local ctx = setup()
		local calls = {}
		local build = fakeFactory(ctx, calls)
		local nest = ctx.NestView.build("nest_1", 5, ctx.sandbox.environment.CFrame.new(0, 0, 0), true, nil)
		ctx.NestView.setDino(nest, "mossling", build)
		local dino = nest:FindFirstChild("Dino")
		T.ok(dino ~= nil)
		T.eq(nest:GetAttribute("Occupied"), true)
		T.eq(dino:FindFirstChild("Body").Anchored, true)
		T.eq(dino:FindFirstChild("Body").CanCollide, false)
		T.ok(dino:GetPivot().Position.Y > 0, "em cima da base")

		ctx.NestView.setDino(nest, "cindertail", build)
		T.deepEq(calls, { "mossling", "cindertail" })
		T.eq(nest:FindFirstChild("Dino").Name, "Dino")
		T.ok(nest:FindFirstChild("Dino") ~= dino, "o antigo foi destruido")

		ctx.NestView.setDino(nest, nil, build)
		T.eq(nest:FindFirstChild("Dino"), nil)
		T.eq(nest:GetAttribute("Occupied"), false)
	end)

	T.test("ninho: modelo provisorio e prompt de texto", function()
		local ctx = setup()
		local nest = ctx.NestView.build("nest_2", 5, ctx.sandbox.environment.CFrame.new(10, 0, 10), false, nil)
		T.eq(nest:GetAttribute("Unlocked"), false)
		ctx.NestView.setUnlocked(nest, true)
		T.eq(nest:GetAttribute("Unlocked"), true)
		ctx.NestView.setPromptText(nest, "Open nest", "Nest")
		T.eq(nest:FindFirstChild("Base"):FindFirstChild("Prompt").ActionText, "Open nest")
		local placeholder = ctx.NestView.placeholderModel("mossling", "Nature")
		T.ok(placeholder.PrimaryPart ~= nil)
		ctx.NestView.setDino(nest, "mossling", function(speciesId)
			return ctx.NestView.placeholderModel(speciesId, "Nature")
		end)
		T.ok(nest:FindFirstChild("Dino") ~= nil)
	end)

	-- Acoes de ninho ------------------------------------------------------------------------------------

	T.test("ninho: AssignNest liga dino e ninho, mostra o modelo e mantem as invariantes", function()
		local ctx = setup()
		local calls = {}
		ctx.svc.IslandService.SetModelBuilder(fakeFactory(ctx, calls))
		local player = ctx.join(1)
		local dinoId = newDino(ctx, player, "cindertail")
		local now = ctx.sandbox.now
		ctx.advance(5)
		local result = ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" })
		T.eq(result.code, "OK")
		local data = ctx.data(player)
		T.eq(data.dinos[dinoId].nestId, "nest_1")
		T.eq(data.island.nests.nest_1.dinoId, dinoId)
		T.eq(data.island.nests.nest_1.lastCollectedAt, now + 5, "a contagem comeca ao colocar")
		T.deepEq(calls, { "cindertail" })
		local nest = ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_1")
		T.ok(nest:FindFirstChild("Dino") ~= nil)
		valid(ctx, player)
	end)

	T.test("ninho: o dinossauro fica em no maximo um ninho", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dinoId = newDino(ctx, player)
		ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" })
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_2" }).code, "DINO_IN_NEST")
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" }).code, "NEST_OCCUPIED")
		T.eq(ctx.data(player).island.nests.nest_2.dinoId, nil)
		local other = newDino(ctx, player)
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = other, nestId = "nest_1" }).code, "NEST_OCCUPIED")
		T.eq(ctx.data(player).dinos[other].nestId, nil)
		valid(ctx, player)
	end)

	T.test("ninho: bloqueado, inexistente e dinossauro de outro jogador", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		local mine = newDino(ctx, alice)
		local theirs = newDino(ctx, bob)
		T.eq(ctx.request(alice, ctx.Actions.AssignNest, { dinoId = mine, nestId = "nest_3" }).code, "NEST_LOCKED")
		T.eq(ctx.request(alice, ctx.Actions.AssignNest, { dinoId = mine, nestId = "nest_99" }).code, "NOT_FOUND")
		T.eq(ctx.request(alice, ctx.Actions.AssignNest, { dinoId = theirs, nestId = "nest_1" }).code, "NOT_FOUND")
		T.eq(ctx.request(alice, ctx.Actions.AssignNest, { dinoId = "x y", nestId = "nest_1" }).code, "INVALID_PAYLOAD")
		T.eq(ctx.data(alice).island.nests.nest_1.dinoId, nil)
		T.eq(ctx.data(bob).dinos[theirs].nestId, nil)
		T.eq(ctx.request(alice, ctx.Actions.UnassignNest, { nestId = "nest_1" }).code, "NEST_EMPTY")
		T.eq(ctx.request(alice, ctx.Actions.UnassignNest, { nestId = "nest_99" }).code, "NOT_FOUND")
		valid(ctx, alice)
		valid(ctx, bob)
	end)

	T.test("ninho: UnassignNest devolve o dinossauro, paga o acumulado e esvazia a vista", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dinoId = newDino(ctx, player)
		ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" })
		ctx.advance(100)
		local result = ctx.request(player, ctx.Actions.UnassignNest, { nestId = "nest_1" })
		T.eq(result.code, "OK")
		T.eq(result.data.coins, 100)
		T.eq(ctx.data(player).wallet.coins, 250)
		T.eq(ctx.data(player).dinos[dinoId].nestId, nil)
		T.eq(ctx.data(player).island.nests.nest_1.dinoId, nil)
		T.eq(ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_1"):FindFirstChild("Dino"), nil)
		-- Pode ir para outro ninho.
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_2" }).code, "OK")
		valid(ctx, player)
	end)

	T.test("ninho: o dinossauro volta ao ninho depois de sair e entrar", function()
		local ctx = setup()
		local calls = {}
		ctx.svc.IslandService.SetModelBuilder(fakeFactory(ctx, calls))
		local player = ctx.join(1)
		local dinoId = newDino(ctx, player, "pebbletop")
		ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_2" })
		ctx.leave(player)
		T.eq(ctx.islands():FindFirstChild("Island_1"), nil)
		local again = ctx.join(1)
		T.eq(ctx.data(again).island.nests.nest_2.dinoId, dinoId)
		local nest = ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_2")
		T.ok(nest:FindFirstChild("Dino") ~= nil, "a vista foi refeita")
		T.eq(calls[#calls], "pebbletop")
		valid(ctx, again)
	end)

	T.test("ninho: UnlockNest cobra o preco uma vez, respeita a ordem e salva", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 600
		T.eq(ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_4" }).code, "PREREQUISITE_MISSING")
		T.eq(ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_1" }).code, "ALREADY_OWNED")
		T.eq(ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_99" }).code, "NOT_FOUND")
		local first = ctx.send(player, ctx.Actions.UnlockNest, { nestId = "nest_3" })
		local second = ctx.send(player, ctx.Actions.UnlockNest, { nestId = "nest_3" })
		Support.settle()
		local codes = { ctx.resultOf(first).code, ctx.resultOf(second).code }
		table.sort(codes)
		T.deepEq(codes, { "ALREADY_OWNED", "OK" })
		T.eq(ctx.data(player).wallet.coins, 100)
		T.eq(ctx.data(player).island.nests.nest_3.unlocked, true)
		T.eq(ctx.stored(1).data.island.nests.nest_3.unlocked, true, "compra de ninho salva na hora")
		T.eq(ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_3"):GetAttribute("Unlocked"), true)
		T.eq(ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_4" }).code, "INSUFFICIENT_COINS")
		T.eq(ctx.data(player).wallet.coins, 100)
		T.eq(ctx.data(player).island.nests.nest_4.unlocked, false)
		valid(ctx, player)
	end)

	T.test("ninho: o ninho aberto aceita dinossauro", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.data(player).wallet.coins = 5000
		ctx.request(player, ctx.Actions.UnlockNest, { nestId = "nest_3" })
		local dinoId = newDino(ctx, player)
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_3" }).code, "OK")
	end)

	T.test("ninho: usa o DinoModelFactory de Shared/Visual sem configuracao e apoia o modelo na base", function()
		local ctx = setup()
		local player = ctx.join(1)
		local dinoId = newDino(ctx, player, "solarex")
		T.eq(ctx.request(player, ctx.Actions.AssignNest, { dinoId = dinoId, nestId = "nest_1" }).code, "OK")
		local nest = ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_1")
		local dino = nest:FindFirstChild("Dino")
		T.ok(dino ~= nil)
		local parts = 0
		for _, part in dino:GetDescendants() do
			if part:IsA("BasePart") then
				parts += 1
				T.eq(part.Anchored, true)
				T.eq(part.CanCollide, false)
			end
		end
		T.ok(parts >= 2, "modelo de verdade, nao o provisorio")
		local top = nest:FindFirstChild("Base").CFrame.Position.Y + 0.6
		T.ok(math.abs(dino:GetPivot().Position.Y - (top + dino:GetAttribute("GroundOffset"))) < 1e-6)
	end)

	T.test("ninho: o dono aciona o prompt e so ele recebe openNest", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		local nest = ctx.islands():FindFirstChild("Island_1"):FindFirstChild("nest_2")
		local prompt = nest:FindFirstChild("Base"):FindFirstChild("Prompt")
		prompt.Triggered:Fire(alice)
		Support.settle(2)
		local events = ctx.events(alice, "openNest")
		T.eq(#events, 1)
		T.deepEq(events[1].payload, { nestId = "nest_2" })
		T.eq(#ctx.events(bob, "openNest"), 0)
	end)

	T.test("ninho: quem nao e dono aciona o prompt e nada acontece", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		local prompt = ctx.islands()
			:FindFirstChild("Island_1")
			:FindFirstChild("nest_1")
			:FindFirstChild("Base")
			:FindFirstChild("Prompt")
		prompt.Triggered:Fire(bob)
		Support.settle(2)
		T.eq(#ctx.events(bob, "openNest"), 0)
		T.eq(#ctx.events(alice, "openNest"), 0)
		T.eq(#ctx.remote("GameEvent").fired, 0)
	end)
end
