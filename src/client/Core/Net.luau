--!strict
-- Cliente de rede. Toda acao do jogador sai por aqui como ActionRequest(action, requestId, payload) e
-- volta como ActionResult {requestId, ok, code, data?}. O resultado e casado por requestId; sem resposta
-- dentro do prazo a acao termina com CLIENT_TIMEOUT, entao nenhum botao fica preso esperando.
-- O cliente nunca assume sucesso: o estado novo chega por Store (snapshot ou patch).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

export type Result = { requestId: string, ok: boolean, code: string, data: { [string]: any }? }
export type Callback = (Result) -> ()

export type Config = {
	actionRequest: any, -- RemoteEvent (FireServer)
	actionResult: any, -- RemoteEvent (OnClientEvent)
	newId: (() -> string)?,
	-- schedule(segundos, fn) agenda fn e devolve uma funcao que cancela. Injetavel para testes.
	schedule: ((number, () -> ()) -> () -> ())?,
	timeout: number?,
}

type Pending = { action: string, callback: Callback?, cancel: () -> () }

local DEFAULT_TIMEOUT = 10

local function defaultSchedule(seconds: number, fn: () -> ()): () -> ()
	local thread = task.delay(seconds, fn)
	return function()
		pcall(task.cancel, thread)
	end
end

-- pcall com dois retornos explicitos (o tipo nativo de pcall nao expoe o erro para funcoes sem retorno).
local function protect(fn: () -> ()): (boolean, any)
	return (pcall :: any)(fn)
end

local Net = {}
Net.__index = Net

Net.TIMEOUT_CODE = "CLIENT_TIMEOUT"
Net.SEND_FAILED_CODE = "CLIENT_SEND_FAILED"

export type Net = typeof(setmetatable(
	{} :: {
		_request: any,
		_pending: { [string]: Pending },
		_busy: { [string]: number },
		_newId: () -> string,
		_schedule: (number, () -> ()) -> () -> (),
		_timeout: number,
		_connection: Signal.Connection?,
		-- Completed(action, result): disparado uma vez por pedido, inclusive em timeout.
		Completed: Signal.Signal,
	},
	Net
))

function Net.new(config: Config): Net
	local self: Net = setmetatable({
		_request = config.actionRequest,
		_pending = {},
		_busy = {},
		_newId = config.newId or Guid.new,
		_schedule = config.schedule or defaultSchedule,
		_timeout = config.timeout or DEFAULT_TIMEOUT,
		_connection = nil,
		Completed = Signal.new(),
	}, Net)
	self._connection = config.actionResult.OnClientEvent:Connect(function(result: any)
		self:_resolve(result)
	end)
	return self
end

function Net._finish(self: Net, requestId: string, result: Result)
	local entry = self._pending[requestId]
	if entry == nil then
		return
	end
	self._pending[requestId] = nil
	local remaining = (self._busy[entry.action] or 1) - 1
	if remaining > 0 then
		self._busy[entry.action] = remaining
	else
		self._busy[entry.action] = nil
	end
	entry.cancel()

	local callback = entry.callback
	if callback then
		local ok, err = protect(function()
			callback(result)
		end)
		if not ok then
			warn(`Net callback for {entry.action} failed: {err}`)
		end
	end
	self.Completed:Fire(entry.action, result)
end

function Net._resolve(self: Net, raw: any)
	if type(raw) ~= "table" or type(raw.requestId) ~= "string" then
		return
	end
	local requestId: string = raw.requestId
	if self._pending[requestId] == nil then
		return -- resposta tardia (depois do timeout), repetida ou de outro cliente de rede
	end
	local data = if type(raw.data) == "table" then raw.data else nil
	self:_finish(requestId, {
		requestId = requestId,
		ok = raw.ok == true,
		code = if type(raw.code) == "string" then raw.code else "INTERNAL_ERROR",
		data = data,
	})
end

-- Envia uma acao. O callback roda uma unica vez, com a resposta do servidor ou com um codigo de cliente.
function Net.Request(self: Net, action: string, payload: { [string]: any }?, callback: Callback?): string
	local requestId = self._newId()
	local cancel = self._schedule(self._timeout, function()
		self:_finish(requestId, { requestId = requestId, ok = false, code = Net.TIMEOUT_CODE })
	end)
	self._pending[requestId] = { action = action, callback = callback, cancel = cancel }
	self._busy[action] = (self._busy[action] or 0) + 1

	local sent, err = protect(function()
		self._request:FireServer(action, requestId, payload or {})
	end)
	if not sent then
		warn(`Net failed to send {action}: {err}`)
		self:_finish(requestId, { requestId = requestId, ok = false, code = Net.SEND_FAILED_CODE })
	end
	return requestId
end

-- Ha pedido em andamento? Sem argumento, de qualquer acao.
function Net.IsBusy(self: Net, action: string?): boolean
	if action == nil then
		return next(self._pending) ~= nil
	end
	return self._busy[action] ~= nil
end

function Net.Destroy(self: Net)
	local connection = self._connection
	if connection then
		connection:Disconnect()
		self._connection = nil
	end
	for requestId, entry in table.clone(self._pending) do
		self._pending[requestId] = nil
		entry.cancel()
	end
	self._busy = {}
end

return Net
