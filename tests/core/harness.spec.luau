return function(T, Harness)
	T.test("harness: modulo do servidor exige modulo compartilhado por instancia", function()
		local sandbox = Harness.new()
		local Bootstrap = sandbox.require("ServerScriptService/Server/Bootstrap")
		T.eq(type(Bootstrap.Run), "function")
		T.eq(Bootstrap.ActionCount > 0, true)
	end)

	T.test("harness: script.Parent resolve irmaos no mesmo modulo", function()
		local sandbox = Harness.new()
		local Schema = sandbox.require("ReplicatedStorage/Shared/Modules/Schema")
		T.eq(type(Schema.check), "function")
	end)

	T.test("harness: cada sandbox tem estado de modulo proprio", function()
		local first = Harness.new().require("ReplicatedStorage/Shared/Constants/Actions")
		local second = Harness.new().require("ReplicatedStorage/Shared/Constants/Actions")
		T.ok(first ~= second)
	end)

	T.test("harness: mesma instancia de modulo dentro do sandbox", function()
		local sandbox = Harness.new()
		T.eq(
			sandbox.require("ReplicatedStorage/Shared/Constants/Actions"),
			sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
		)
	end)

	T.test("harness: dois servidores compartilham o backend do DataStore", function()
		local backend = Harness.newDataStoreBackend()
		local serverA = Harness.new({ dataStoreBackend = backend })
		local serverB = Harness.new({ dataStoreBackend = backend })
		local DataStoreA = serverA.game:GetService("DataStoreService"):GetDataStore("PlayerData")
		local DataStoreB = serverB.game:GetService("DataStoreService"):GetDataStore("PlayerData")
		DataStoreA:SetAsync("key", 42)
		T.eq(DataStoreB:GetAsync("key"), 42)
	end)

	T.test("harness: falhas de DataStore podem ser injetadas", function()
		local sandbox = Harness.new()
		local store = sandbox.game:GetService("DataStoreService"):GetDataStore("PlayerData")
		sandbox.dataStoreBackend.failures.GetAsync = 1
		T.throws(function()
			store:GetAsync("key")
		end, "503")
		T.eq(store:GetAsync("key"), nil)
	end)

	T.test("harness: relogio controlado vale para os.time e GetServerTimeNow", function()
		local sandbox = Harness.new({ now = 1000 })
		sandbox:advance(50)
		T.eq(sandbox.workspace:GetServerTimeNow(), 1050)
	end)
end
