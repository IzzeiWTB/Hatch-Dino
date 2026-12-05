local fs = require("@lune/fs")
local luau = require("@lune/luau")
local task = require("@lune/task")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function setup()
		local ctx = Support.new(Harness)
		ctx.Dex = ctx.svc.DexService
		ctx.DexEntry = ctx.sandbox.require("ReplicatedStorage/Shared/Modules/DexEntry")
		ctx.DexConfig = ctx.sandbox.require("ReplicatedStorage/Shared/Config/DexConfig")
		ctx.Species = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Species")
		return ctx
	end

	T.test("dex: novo jogador nao tem descobertas", function()
		local ctx = setup()
		local player = ctx.join(1)
		local state = ctx.Dex.State(player)
		T.eq(type(state), "table")
		T.deepEq(state.discovered, {})
		T.deepEq(state.unlocked, {})
		T.deepEq(state.rewardsClaimed, {})
	end)

	T.test("dex: descobrir uma especie marca como descoberta", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ok, _ = ctx.Dex.DiscoverSpecies(player, "mossling")
		T.ok(ok)
		local state = ctx.Dex.State(player)
		T.eq(state.discovered.mossling, true)
	end)

	T.test("dex: descobrir a mesma especie duas vezes e idempotente", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ok1, _ = ctx.Dex.DiscoverSpecies(player, "mossling")
		local ok2, _ = ctx.Dex.DiscoverSpecies(player, "mossling")
		T.ok(ok1)
		T.ok(not ok2)
		local state = ctx.Dex.State(player)
		T.eq(state.discovered.mossling, true)
	end)

	T.test("dex: especie inexistente nao e descoberta", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ok, _ = ctx.Dex.DiscoverSpecies(player, "nonexistent")
		T.ok(not ok)
		local state = ctx.Dex.State(player)
		T.eq(state.discovered.nonexistent, nil)
	end)

	T.test("dex: descobrir uma especie desbloqueia recompensa first_", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		local state = ctx.Dex.State(player)
		T.eq(state.unlocked["first_mossling"], true)
	end)

	T.test("dex: backfill avalia recompensas pendentes", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		ctx.Dex.DiscoverSpecies(player, "pebbletop")
		local data = ctx.data(player)
		data.dex.unlocked = {}
		ctx.DataService.MarkDirty(player, "dex")
		ctx.Dex.DiscoverSpecies(player, "puddlesnout")
		local state = ctx.Dex.State(player)
		T.eq(state.unlocked["first_mossling"], true)
		T.eq(state.unlocked["first_pebbletop"], true)
		T.eq(state.unlocked["first_puddlesnout"], true)
	end)

	T.test("dex: resgatar recompensa disponivel funciona", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		local state = ctx.Dex.State(player)
		T.eq(state.unlocked["first_mossling"], true)
		local ok, code = ctx.Dex.Claim(player, "first_mossling")
		T.ok(ok)
		T.eq(code, "OK")
		state = ctx.Dex.State(player)
		T.eq(state.rewardsClaimed["first_mossling"], true)
	end)

	T.test("dex: resgatar recompensa inexistente retorna NOT_FOUND", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ok, code = ctx.Dex.Claim(player, "nonexistent_reward")
		T.ok(not ok)
		T.eq(code, "NOT_FOUND")
	end)

	T.test("dex: resgatar recompensa bloqueada retorna REWARD_NOT_UNLOCKED", function()
		local ctx = setup()
		local player = ctx.join(1)
		local ok, code = ctx.Dex.Claim(player, "first_mossling")
		T.ok(not ok)
		T.eq(code, "REWARD_NOT_UNLOCKED")
	end)

	T.test("dex: resgatar recompensa ja resgatada retorna REWARD_ALREADY_CLAIMED", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		ctx.Dex.Claim(player, "first_mossling")
		local ok, code = ctx.Dex.Claim(player, "first_mossling")
		T.ok(not ok)
		T.eq(code, "REWARD_ALREADY_CLAIMED")
	end)

	T.test("dex: FromBattle descobre especies vencidas", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.FromBattle(player, {
			{ speciesId = "mossling", level = 5 },
			{ speciesId = "pebbletop", level = 3 },
		})
		local state = ctx.Dex.State(player)
		T.eq(state.discovered.mossling, true)
		T.eq(state.discovered.pebbletop, true)
	end)

	T.test("dex: FromBattle nao descobre especies nao derrotadas", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.FromBattle(player, {})
		local state = ctx.Dex.State(player)
		T.deepEq(state.discovered, {})
	end)

	T.test("dex: FromHatch descobre especie", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.FromHatch(player, "mossling")
		local state = ctx.Dex.State(player)
		T.eq(state.discovered.mossling, true)
	end)

	T.test("dex: DexConfig tem 26 rewards first_", function()
		local ctx = setup()
		local firstRewards = ctx.DexConfig.Rewards.first
		T.eq(#firstRewards, #ctx.Species.List)
	end)

	T.test("dex: DexConfig.TotalCount retorna numero correto", function()
		local ctx = setup()
		local total = ctx.DexConfig.TotalCount()
		local allRewards = ctx.DexConfig.AllRewards()
		T.eq(total, #allRewards)
	end)

	T.test("dex: evaluateRewards retorna recompensas corretas para especie descoberta", function()
		local ctx = setup()
		local discovered = { mossling = true }
		local unlocked = ctx.DexEntry.evaluateRewards(discovered)
		T.eq(unlocked["first_mossling"], true)
	end)

	T.test("dex: evaluateRewards retorna recompensas first_ para todas as especies descobertas", function()
		local ctx = setup()
		local discovered = {}
		for _, species in ctx.Species.List do
			discovered[species.id] = true
		end
		local unlocked = ctx.DexEntry.evaluateRewards(discovered)
		for _, species in ctx.Species.List do
			T.eq(unlocked[`first_{species.id}`], true, `missing first_{species.id}`)
		end
	end)

	T.test("dex: DexEntry.progress calcula totais corretos", function()
		local ctx = setup()
		local discovered = {}
		for _, species in ctx.Species.List do
			discovered[species.id] = true
		end
		local prog = ctx.DexEntry.progress(discovered)
		T.eq(prog.total, #ctx.Species.List)
		T.eq(prog.discovered, #ctx.Species.List)
	end)

	T.test("dex: PublicState retorna estado", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		local state = ctx.Dex.PublicState(player)
		T.ok(type(state) == "table")
		T.eq(state.discovered.mossling, true)
	end)

	T.test("dex: Claim funciona diretamente", function()
		local ctx = setup()
		local player = ctx.join(1)
		ctx.Dex.DiscoverSpecies(player, "mossling")
		local ok, code = ctx.Dex.Claim(player, "first_mossling")
		T.ok(ok)
		T.eq(code, "OK")
		local state = ctx.Dex.State(player)
		T.eq(state.rewardsClaimed["first_mossling"], true)
	end)
end
