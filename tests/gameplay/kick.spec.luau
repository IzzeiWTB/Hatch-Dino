local fs = require("@lune/fs")
local luau = require("@lune/luau")

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function strings(ctx)
		return ctx.sandbox.require("ReplicatedStorage/Shared/Config/Strings")
	end

	T.test("expulsao: dados em uso em outro servidor usa Strings.Kick.Locked", function()
		local backend = Harness.newDataStoreBackend()
		local serverA = Support.new(Harness, { backend = backend, jobId = "A" })
		local serverB = Support.new(Harness, { backend = backend, jobId = "B" })
		serverA.join(1)
		local blocked = serverB.join(1)
		T.eq(blocked.kicked, strings(serverB).Kick.Locked)
	end)

	T.test("expulsao: falha de leitura usa Strings.Kick.LoadFailed", function()
		local backend = Harness.newDataStoreBackend()
		local server = Support.new(Harness, { backend = backend })
		backend.failures.UpdateAsync = 1000
		local player = server.join(1)
		T.eq(player.kicked, strings(server).Kick.LoadFailed)
	end)

	T.test("expulsao: save de versao futura usa Strings.Kick.Refused", function()
		local backend = Harness.newDataStoreBackend()
		local first = Support.new(Harness, { backend = backend })
		first.leave(first.join(1))
		local store = first.sandbox.fakes.DataStoreService:GetDataStore("PlayerData_v1")
		local record = store:GetAsync("Player_1")
		record.data.schemaVersion = 99
		store:SetAsync("Player_1", record)
		local server = Support.new(Harness, { backend = backend, jobId = "B" })
		local player = server.join(1)
		T.eq(player.kicked, strings(server).Kick.Refused)
	end)

	T.test("expulsao: perder o lock usa Strings.Kick.LostLock", function()
		local backend = Harness.newDataStoreBackend()
		local serverA = Support.new(Harness, { backend = backend, jobId = "A" })
		local serverB = Support.new(Harness, { backend = backend, jobId = "B" })
		local onA = serverA.join(1)
		serverB.advance(421)
		local onB = serverB.join(1)
		T.ok(serverB.data(onB) ~= nil, "o lock expirou e B assumiu")
		serverA.DataService.SaveNow(onA)
		T.eq(onA.kicked, strings(serverA).Kick.LostLock)
	end)

	local REAL_ERROR = "403: Cannot write to DataStore from studio if API access is not enabled."

	local function breakStore(ctx)
		local service = ctx.sandbox.fakes.DataStoreService
		service.GetDataStore = function()
			return {
				UpdateAsync = function()
					error(REAL_ERROR, 0)
				end,
			}
		end
	end

	T.test("studio: erro 403 de API desligada carrega em memoria e nao expulsa", function()
		local ctx = Support.new(Harness, { studio = true })
		breakStore(ctx)
		local player = ctx.join(1)
		T.eq(player.kicked, nil)
		T.ok(ctx.data(player) ~= nil)
		ctx.data(player).wallet.coins = 321
		ctx.leave(player)
		local again = ctx.join(1)
		T.eq(again.kicked, nil)
		T.eq(ctx.data(again).wallet.coins, 321, "a memoria guardou durante o servidor")
	end)

	T.test("studio: o mesmo erro fora do Studio expulsa com LoadFailed e nao grava", function()
		local backend = Harness.newDataStoreBackend()
		local ctx = Support.new(Harness, { studio = false, backend = backend })
		breakStore(ctx)
		local player = ctx.join(1)
		T.eq(player.kicked, strings(ctx).Kick.LoadFailed)
		T.eq(backend.writes, 0)
	end)
end
