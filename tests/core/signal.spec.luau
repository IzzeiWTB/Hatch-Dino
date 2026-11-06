return function(T, Harness)
	local Signal = Harness.new().require("ReplicatedStorage/Shared/Modules/Signal")

	T.test("signal: conecta, dispara com argumentos e desconecta", function()
		local signal = Signal.new()
		local received = {}
		local connection = signal:Connect(function(value)
			table.insert(received, value)
		end)
		signal:Fire(1)
		connection:Disconnect()
		signal:Fire(2)
		T.deepEq(received, { 1 })
	end)

	T.test("signal: erro em um ouvinte nao impede os demais", function()
		local signal = Signal.new()
		local reached = false
		signal:Connect(function()
			error("falha simulada")
		end)
		signal:Connect(function()
			reached = true
		end)
		signal:Fire()
		T.ok(reached)
	end)
end
