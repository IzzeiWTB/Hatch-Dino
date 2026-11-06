--!strict
-- Sinal simples para eventos internos. Um ouvinte com erro nao afeta os demais.

export type Connection = { Disconnect: (self: Connection) -> () }

local Signal = {}
Signal.__index = Signal

export type Signal = typeof(setmetatable({} :: { _handlers: { (...any) -> () } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal.Connect(self: Signal, handler: (...any) -> ()): Connection
	table.insert(self._handlers, handler)
	local connection = {}
	function connection.Disconnect(_: Connection)
		local index = table.find(self._handlers, handler)
		if index then
			table.remove(self._handlers, index)
		end
	end
	return connection :: any
end

function Signal.Fire(self: Signal, ...: any)
	for _, handler in table.clone(self._handlers) do
		task.spawn(function(...: any)
			local ok, err = pcall(handler :: (...any) -> any, ...)
			if not ok then
				warn(`Signal handler failed: {err}`)
			end
		end, ...)
	end
end

return Signal
