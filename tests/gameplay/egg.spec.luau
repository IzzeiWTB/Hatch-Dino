local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Egg = ctx.svc.EggService
		ctx.Eggs = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Eggs")
		ctx.Species = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Species")
		ctx.Economy = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Economy")
		ctx.StatFormula = ctx.sandbox.require("ReplicatedStorage/Shared/Config/StatFormula")
		return ctx
	end

	local function valid(ctx, player)
		local ok, reason = ctx.PlayerData.validate(ctx.data(player))
		T.ok(ok, `invariantes: {reason}`)
	end

	local function onlyEgg(ctx, player)
		for id, egg in ctx.data(player).eggs do
			return id, egg
		end
		return nil, nil
	end

	local function count(map)
		local total = 0
		for _ in map do
			total += 1
		end
		return total
	end

	T.test("ovo: perfil novo nasce com 1 Basic Egg guardado e isso e salvo", function()
		local ctx = setup()
		local player = ctx.join(1)
		T.eq(count(ctx.data(player).eggs), 1)
		local id, egg = onlyEgg(ctx, player)
		T.eq(egg.id, id)
		T.eq(egg.eggTypeId, "basic_egg")
		T.eq(egg.state, "stored")
		valid(ctx, player)
		ctx.leave(player)
		local again = ctx.join(1)
		T.eq(count(ctx.data(again).eggs), 1, "voltar nao da outro ovo")
		T.eq(onlyEgg(ctx, again), id)
	end)

	T.test("ovo: sorteio respeita as chances de cada ovo com milhares de amostras", function()
		local ctx = setup()
		local g = ctx.sandbox.environment
		local samples = 30000
		for _, egg in ctx.Eggs.List do
			local random = g.Random.new(4242)
			local seen = {}
			for _ = 1, samples do
				local speciesId = ctx.Egg.Roll(egg.id, random)
				seen[speciesId] = (seen[speciesId] or 0) + 1
			end
			for _, drop in egg.drops do
				local p = drop.chanceBp / ctx.Eggs.TotalBp
				local expected = samples * p
				local tolerance = 5 * math.sqrt(samples * p * (1 - p)) + 1
				local got = seen[drop.speciesId] or 0
				T.ok(
					math.abs(got - expected) <= tolerance,
					`{egg.id}/{drop.speciesId}: {got} vs {expected} +-{tolerance}`
				)
				seen[drop.speciesId] = nil
			end
			T.eq(next(seen), nil, "so sai especie da tabela")
		end
	end)

	T.test("ovo: sorteio nas bordas da tabela (determinismo com gerador injetado)", function()
		local ctx = setup()
		local function stub(values)
			return {
				NextInteger = function(_, low, high)
					local value = table.remove(values, 1)
					T.ok(value >= low and value <= high, "gerador chamado fora do intervalo")
					return value
				end,
			}
		end
		local drops = ctx.Eggs.ById.basic_egg.drops
		local first = ctx.Egg.Roll("basic_egg", stub({ 1, 0, 0, 0, 0 }))
		T.eq(first, drops[1].speciesId)
		local last = ctx.Egg.Roll("basic_egg", stub({ 10000, 0, 0, 0, 0 }))
		T.eq(last, drops[#drops].speciesId)
		-- 2000 e o ultimo ponto da primeira especie; 2001 ja e a segunda.
		T.eq(ctx.Egg.Roll("basic_egg", stub({ 2000, 0, 0, 0, 0 })), drops[1].speciesId)
		T.eq(ctx.Egg.Roll("basic_egg", stub({ 2001, 0, 0, 0, 0 })), drops[2].speciesId)
	end)

	T.test("ovo: individual fica entre 0 e IndividualMax e cobre os extremos", function()
		local ctx = setup()
		local random = ctx.sandbox.environment.Random.new(7)
		local max = ctx.StatFormula.IndividualMax
		local seen = {}
		for _ = 1, 4000 do
			local _, individual = ctx.Egg.Roll("basic_egg", random)
			for _, stat in { "hp", "attack", "defense", "speed" } do
				local value = individual[stat]
				T.ok(value >= 0 and value <= max and value % 1 == 0, `{stat}={value}`)
				seen[value] = (seen[value] or 0) + 1
			end
		end
		T.ok(seen[0] and seen[max], "0 e o maximo aparecem")
		for value = 0, max do
			local got = seen[value] or 0
			local expected = 16000 / (max + 1)
			T.ok(math.abs(got - expected) < expected * 0.2, `valor {value}: {got}`)
		end
	end)

	T.test("ovo: Roll com ovo desconhecido falha", function()
		local ctx = setup()
		T.throws(function()
			ctx.Egg.Roll("nao_existe", ctx.sandbox.environment.Random.new(1))
		end)
	end)

	T.test("ovo: StartIncubation grava horarios e slot", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		local now = ctx.sandbox.now
		local result = ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		T.eq(result.code, "OK")
		local egg = ctx.data(player).eggs[id]
		T.eq(egg.state, "incubating")
		T.eq(egg.incubatorSlot, 1)
		T.eq(egg.startedAt, now)
		T.eq(egg.hatchAt, now + ctx.Eggs.ById.basic_egg.incubationSeconds)
		valid(ctx, player)
	end)

	T.test("ovo: nao incuba duas vezes, nem em slot ocupado ou bloqueado", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		local before = ctx.data(player).eggs[id].startedAt
		ctx.advance(10)
		T.eq(ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 }).code, "EGG_BUSY")
		T.eq(ctx.data(player).eggs[id].startedAt, before, "o relogio da incubacao nao reinicia")

		local other = ctx.svc.EggService.Create(player, "basic_egg")
		T.eq(ctx.request(player, ctx.Actions.StartIncubation, { eggId = other.id, slot = 1 }).code, "INCUBATOR_FULL")
		T.eq(
			ctx.request(player, ctx.Actions.StartIncubation, { eggId = other.id, slot = 2 }).code,
			"PREREQUISITE_MISSING"
		)
		T.eq(ctx.request(player, ctx.Actions.StartIncubation, { eggId = other.id, slot = 0 }).code, "INVALID_PAYLOAD")
		T.eq(ctx.data(player).eggs[other.id].state, "stored")
		valid(ctx, player)
	end)

	T.test("ovo: duas incubacoes simultaneas do mesmo ovo aceitam so uma", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		local first = ctx.send(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		local second = ctx.send(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		Support.settle()
		local codes = { ctx.resultOf(first).code, ctx.resultOf(second).code }
		table.sort(codes)
		T.deepEq(codes, { "EGG_BUSY", "OK" })
	end)

	T.test("ovo: ovo de outro jogador devolve NOT_FOUND e nao muda nada", function()
		local ctx = setup()
		local alice, bob = ctx.join(1), ctx.join(2)
		local bobEgg = onlyEgg(ctx, bob)
		T.eq(ctx.request(alice, ctx.Actions.StartIncubation, { eggId = bobEgg, slot = 1 }).code, "NOT_FOUND")
		T.eq(ctx.request(alice, ctx.Actions.HatchEgg, { eggId = bobEgg }).code, "NOT_FOUND")
		T.eq(ctx.data(bob).eggs[bobEgg].state, "stored")
		T.eq(count(ctx.data(alice).dinos), 0)
	end)

	T.test("ovo: nao choca antes da hora nem sem ter incubado", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		T.eq(ctx.request(player, ctx.Actions.HatchEgg, { eggId = id }).code, "EGG_NOT_READY")
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.advance(29)
		T.eq(ctx.request(player, ctx.Actions.HatchEgg, { eggId = id }).code, "EGG_NOT_READY")
		T.eq(count(ctx.data(player).dinos), 0)
		T.ok(ctx.data(player).eggs[id] ~= nil)
		T.eq(ctx.data(player).stats.eggsHatched, 0)
		valid(ctx, player)
	end)

	T.test("ovo: choca na hora, entrega dinossauro e devolve dinoId e speciesId", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.advance(30)
		local result = ctx.request(player, ctx.Actions.HatchEgg, { eggId = id })
		T.eq(result.ok, true)
		T.eq(result.code, "OK")
		local dino = ctx.data(player).dinos[result.data.dinoId]
		T.ok(dino ~= nil)
		T.eq(dino.speciesId, result.data.speciesId)
		T.ok(ctx.Species.ById[dino.speciesId] ~= nil)
		T.deepEq(dino.skillIds, ctx.Species.ById[dino.speciesId].skillIds)
		T.eq(dino.level, 1)
		T.eq(ctx.data(player).eggs[id], nil, "o ovo some")
		T.eq(ctx.data(player).stats.eggsHatched, 1)
		Support.settle()
		T.eq(ctx.stored(1).data.dinos[dino.id].speciesId, dino.speciesId, "a eclosao pediu o save e ele foi gravado")
		T.eq(ctx.stored(1).data.eggs[id], nil)
		valid(ctx, player)
	end)

	T.test("ovo: SetRandom torna a eclosao deterministica", function()
		local ctx = setup()
		local player = ctx.join(1)
		local values = { 10000, 10, 0, 5, 10 }
		ctx.Egg.SetRandom({
			NextInteger = function()
				return table.remove(values, 1)
			end,
		})
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.advance(30)
		local result = ctx.request(player, ctx.Actions.HatchEgg, { eggId = id })
		T.eq(result.data.speciesId, "stonecrown")
		T.deepEq(
			ctx.data(player).dinos[result.data.dinoId].individual,
			{ hp = 10, attack = 0, defense = 5, speed = 10 }
		)
	end)

	T.test("ovo: requisicoes simultaneas de eclosao criam um unico dinossauro", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.advance(30)
		local ids = {}
		for _ = 1, 5 do
			table.insert(ids, ctx.send(player, ctx.Actions.HatchEgg, { eggId = id }))
		end
		Support.settle(80)
		local ok, notFound = 0, 0
		for _, requestId in ids do
			local code = ctx.resultOf(requestId).code
			if code == "OK" then
				ok += 1
			elseif code == "NOT_FOUND" then
				notFound += 1
			end
		end
		T.eq(ok, 1)
		T.eq(notFound, 4)
		T.eq(count(ctx.data(player).dinos), 1)
		T.eq(ctx.data(player).stats.eggsHatched, 1)
	end)

	T.test("ovo: chamadas diretas simultaneas ao servico tambem criam um so dinossauro", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		ctx.Egg.StartIncubation(player, id, 1)
		ctx.advance(30)
		local results = {}
		for _ = 1, 3 do
			task.spawn(function()
				local ok, code = ctx.Egg.Hatch(player, id)
				table.insert(results, { ok = ok, code = code })
			end)
		end
		Support.settle()
		T.eq(count(ctx.data(player).dinos), 1)
		T.eq(#results, 3)
	end)

	T.test("ovo: inventario cheio recusa a eclosao e preserva o ovo", function()
		local ctx = setup()
		local player = ctx.join(1)
		for _ = 1, ctx.Economy.MaxDinos do
			ctx.svc.DinoService.Create(player, "mossling")
		end
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.advance(30)
		local result = ctx.request(player, ctx.Actions.HatchEgg, { eggId = id })
		T.eq(result.code, "INVENTORY_FULL")
		T.eq(ctx.data(player).eggs[id].state, "incubating")
		T.eq(count(ctx.data(player).dinos), ctx.Economy.MaxDinos)
		T.eq(ctx.data(player).stats.eggsHatched, 0)
		-- Liberando espaco, a eclosao funciona.
		ctx.data(player).dinos[next(ctx.data(player).dinos)] = nil
		T.eq(ctx.request(player, ctx.Actions.HatchEgg, { eggId = id }).code, "OK")
	end)

	T.test("ovo: Create respeita MaxStoredEggs com INVENTORY_FULL", function()
		local ctx = setup()
		local player = ctx.join(1)
		for _ = 1, ctx.Economy.MaxStoredEggs - 1 do
			local egg, code = ctx.Egg.Create(player, "basic_egg")
			T.eq(code, "OK")
			T.ok(egg ~= nil)
		end
		T.eq(count(ctx.data(player).eggs), ctx.Economy.MaxStoredEggs)
		local egg, code = ctx.Egg.Create(player, "basic_egg")
		T.eq(egg, nil)
		T.eq(code, "INVENTORY_FULL")
		T.eq(count(ctx.data(player).eggs), ctx.Economy.MaxStoredEggs)
		local _, unknown = ctx.Egg.Create(player, "nao_existe")
		T.eq(unknown, "NOT_FOUND")
		valid(ctx, player)
	end)

	T.test("ovo: incubacao e eclosao sobrevivem a sair e voltar", function()
		local ctx = setup()
		local player = ctx.join(1)
		local id = onlyEgg(ctx, player)
		ctx.request(player, ctx.Actions.StartIncubation, { eggId = id, slot = 1 })
		ctx.leave(player)
		ctx.advance(60)
		local again = ctx.join(1)
		T.eq(ctx.data(again).eggs[id].state, "incubating")
		T.eq(ctx.request(again, ctx.Actions.HatchEgg, { eggId = id }).code, "OK")
	end)
end
