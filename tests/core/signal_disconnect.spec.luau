return function(T, Harness)
	local Signal = Harness.new().require("ReplicatedStorage/Shared/Modules/Signal")
	local task = require("@lune/task")

	T.test("signal: desconectar duas vezes nao remove outra conexao do mesmo handler", function()
		local signal = Signal.new()
		local calls = 0
		local function handler()
			calls += 1
		end
		local first = signal:Connect(handler)
		signal:Connect(handler)
		first:Disconnect()
		first:Disconnect()
		signal:Fire()
		task.wait()
		T.eq(calls, 1)
	end)
end
