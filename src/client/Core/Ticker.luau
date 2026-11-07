--!strict
-- Chama uma funcao a cada N segundos pelo Heartbeat (sem threads em espera). Devolve a funcao que para.
-- Usado para contagens regressivas e acumulo de Coins, que mudam com o tempo sem nenhum patch do servidor.

local RunService = game:GetService("RunService")

local Ticker = {}

function Ticker.every(seconds: number, fn: () -> ()): () -> ()
	local elapsed = 0
	local connection: RBXScriptConnection? = nil
	connection = RunService.Heartbeat:Connect(function(dt: number?)
		elapsed += dt or 0
		if elapsed >= seconds then
			elapsed = 0
			fn()
		end
	end)
	return function()
		local active = connection
		if active then
			active:Disconnect()
			connection = nil
		end
	end
end

return Ticker
