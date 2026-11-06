--!strict
-- Sinal simples para eventos internos. Um ouvinte com erro nao afeta os demais.

export type Connection = { Disconnect: (self: Connection) -> () }

type Entry = { handler: (...any) -> () }

local Signal = {}
Signal.__index = Signal

export type Signal = typeof(setmetatable({} :: { _entries: { Entry } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _entries = {} }, Signal)
end

function Signal.Connect(self: Signal, handler: (...any) -> ()): Connection
	local entry: Entry = { handler = handler }
	table.insert(self._entries, entry)
	local connection = {}
	function connection.Disconnect(_: Connection)
		local index = table.find(self._entries, entry)
		if index then
			table.remove(self._entries, index)
		end
	end
	return connection :: any
end

function Signal.Fire(self: Signal, ...: any)
	for _, entry in table.clone(self._entries) do
		task.spawn(function(...: any)
			local ok, err = pcall(entry.handler :: (...any) -> any, ...)
			if not ok then
				warn(`Signal handler failed: {err}`)
			end
		end, ...)
	end
end

return Signal
