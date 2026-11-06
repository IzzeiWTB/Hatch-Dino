local task = require("@lune/task")

return function(T, Harness)
	local function newStore(sandbox)
		return sandbox.game:GetService("DataStoreService"):GetDataStore("PlayerData")
	end

	T.test("datastore falso: mutar o valor lido nao altera o que esta salvo", function()
		local store = newStore(Harness.new())
		store:SetAsync("key", { coins = 10 })
		local loaded = store:GetAsync("key")
		loaded.coins = 999
		T.eq(store:GetAsync("key").coins, 10)
	end)

	T.test("datastore falso: mutar a tabela original depois de salvar nao altera o save", function()
		local store = newStore(Harness.new())
		local value = { coins = 10 }
		store:SetAsync("key", value)
		value.coins = 999
		T.eq(store:GetAsync("key").coins, 10)
	end)

	T.test("datastore falso: operacoes cedem, como no Roblox", function()
		local store = newStore(Harness.new())
		local order = {}
		task.spawn(function()
			store:GetAsync("key")
			table.insert(order, "leitura")
		end)
		table.insert(order, "depois do spawn")
		task.wait(0.05)
		T.deepEq(order, { "depois do spawn", "leitura" })
	end)

	T.test("datastore falso: UpdateAsync pode reexecutar a transformacao", function()
		local sandbox = Harness.new()
		local store = newStore(sandbox)
		sandbox.dataStoreBackend.conflicts.UpdateAsync = 1
		local calls = 0
		store:UpdateAsync("key", function(current)
			calls += 1
			return (current or 0) + 1
		end)
		T.eq(calls, 2)
		T.eq(store:GetAsync("key"), 1)
	end)

	T.test("datastore falso: escrita pode falhar depois de aplicada", function()
		local sandbox = Harness.new()
		local store = newStore(sandbox)
		sandbox.dataStoreBackend.failuresAfterWrite.UpdateAsync = 1
		T.throws(function()
			store:UpdateAsync("key", function()
				return 7
			end)
		end, "503")
		T.eq(store:GetAsync("key"), 7)
	end)

	T.test("datastore falso: OrderedDataStore recusa valor nao inteiro", function()
		local sandbox = Harness.new()
		local ordered = sandbox.game:GetService("DataStoreService"):GetOrderedDataStore("Ranking")
		T.throws(function()
			ordered:SetAsync("key", 1.5)
		end, "integer")
	end)

	T.test("datastore falso: valor que o JSON nao representa falha ao salvar", function()
		local store = newStore(Harness.new())
		T.throws(function()
			store:SetAsync("key", { fn = function() end })
		end)
	end)
end
