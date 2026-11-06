local task = require("@lune/task")

return function(T, Harness)
	T.test("harness: Fire nao espera o handler ceder, como no Roblox", function()
		local signal = Harness.newSignal()
		local order = {}
		signal:Connect(function()
			table.insert(order, "handler comecou")
			task.wait()
			table.insert(order, "handler terminou")
		end)
		signal:Fire()
		table.insert(order, "depois do Fire")
		task.wait(0.02)
		T.deepEq(order, { "handler comecou", "depois do Fire", "handler terminou" })
	end)

	T.test("harness: erro em handler fica registrado, nao some", function()
		local signal = Harness.newSignal()
		signal:Connect(function()
			error("falha no handler")
		end)
		signal:Fire()
		local errors = Harness.takeHandlerErrors()
		T.eq(#errors, 1)
		T.ok(string.find(errors[1], "falha no handler", 1, true))
	end)

	T.test("harness: DataStore indisponivel lanca erro ja em GetDataStore", function()
		local sandbox = Harness.new({ dataStoreUnavailable = true })
		T.throws(function()
			sandbox.game:GetService("DataStoreService"):GetDataStore("PlayerData")
		end, "must publish this place")
	end)

	T.test("gui: instancia destruida pode ser lida e escrita, mas nao reparentada", function()
		local sandbox = Harness.new()
		local g = sandbox.environment
		local parent = g.Instance.new("Frame")
		local child = g.Instance.new("Frame")
		child.Parent = parent
		child.BackgroundTransparency = 0.5
		child:Destroy()
		T.eq(child.BackgroundTransparency, 0.5)
		child.Visible = false
		T.eq(child.Parent, nil)
		T.eq(#parent:GetChildren(), 0)
		T.throws(function()
			child.Parent = parent
		end, "locked")
	end)

	T.test("gui: Destroy alcanca os descendentes", function()
		local sandbox = Harness.new()
		local g = sandbox.environment
		local parent = g.Instance.new("Frame")
		local child = g.Instance.new("Frame")
		child.Parent = parent
		parent:Destroy()
		T.throws(function()
			child.Parent = parent
		end, "locked")
	end)
end
