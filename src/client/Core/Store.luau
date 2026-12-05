--!strict
-- Copia local, somente leitura, do estado publico do jogador. So o servidor altera o estado:
-- a interface le daqui e nunca escreve. Contrato: docs/ARCHITECTURE.md secao 7.
--
-- Versoes: StateSnapshot substitui tudo. StatePatch so entra se version == atual + 1.
-- Versao antiga e ignorada. Salto de versao marca o estado como dessincronizado, descarta patches
-- ate o proximo snapshot e pede RequestSnapshot (com intervalo minimo entre pedidos).
-- Um patch e um mapa chave de PublicState -> valor completo novo daquela chave.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

type PublicState = Types.PublicState

export type Config = {
	requestSnapshot: () -> (),
	clock: (() -> number)?,
	resyncCooldown: number?,
}

export type ApplyResult = "applied" | "stale" | "gap" | "desynced" | "waiting" | "invalid"

-- Intervalo entre pedidos de snapshot: o que o servidor aceita (Economy.RateLimits) mais 1 s de folga.
local SNAPSHOT_MARGIN = 1

local function snapshotInterval(): number
	local rule = Economy.RateLimits.Rules.RequestSnapshot
	return math.ceil(1 / rule.perSecond) + SNAPSHOT_MARGIN
end

local Store = {}
Store.__index = Store

-- Segundos entre pedidos de snapshot; usado tambem por quem insiste ate o primeiro snapshot chegar.
Store.snapshotInterval = snapshotInterval

export type Store = typeof(setmetatable(
	{} :: {
		_state: PublicState?,
		_version: number?,
		_desynced: boolean,
		_lastRequestAt: number?,
		_requestSnapshot: () -> (),
		_clock: () -> number,
		_cooldown: number,
		_keySignals: { [string]: Signal.Signal },
		Changed: Signal.Signal,
		Ready: Signal.Signal,
	},
	Store
))

function Store.new(config: Config): Store
	return setmetatable({
		_state = nil,
		_version = nil,
		_desynced = false,
		_lastRequestAt = nil,
		_requestSnapshot = config.requestSnapshot,
		_clock = config.clock or os.clock,
		_cooldown = config.resyncCooldown or snapshotInterval(),
		_keySignals = {},
		Changed = Signal.new(),
		Ready = Signal.new(),
	}, Store)
end

function Store.GetState(self: Store): PublicState?
	return self._state
end

function Store.GetVersion(self: Store): number?
	return self._version
end

function Store.IsReady(self: Store): boolean
	return self._state ~= nil and not self._desynced
end

-- Pede um snapshot novo, respeitando o intervalo minimo. Devolve true se o pedido saiu.
function Store.RequestSnapshot(self: Store): boolean
	local now = self._clock()
	local last = self._lastRequestAt
	if last ~= nil and now - last < self._cooldown then
		return false
	end
	self._lastRequestAt = now
	self._requestSnapshot()
	return true
end

-- Ouve uma chave de PublicState (ex.: "wallet"). handler(novoValor). Sem chave, ouve qualquer mudanca
-- e recebe a lista de chaves alteradas.
function Store.Subscribe(self: Store, key: string?, handler: (any) -> ()): Signal.Connection
	if key == nil then
		return self.Changed:Connect(handler)
	end
	local signal: Signal.Signal? = self._keySignals[key]
	if signal == nil then
		local created = Signal.new()
		self._keySignals[key] = created
		return created:Connect(handler)
	end
	return signal:Connect(handler)
end

function Store._notify(self: Store, keys: { string })
	local state = self._state :: any
	for _, key in keys do
		local signal = self._keySignals[key]
		if signal then
			signal:Fire(state[key])
		end
	end
	self.Changed:Fire(keys)
end

local function isSnapshot(snapshot: any): boolean
	return type(snapshot) == "table" and type(snapshot.version) == "number" and type(snapshot.state) == "table"
end

function Store.ApplySnapshot(self: Store, snapshot: any): ApplyResult
	if not isSnapshot(snapshot) then
		return "invalid"
	end
	local current = self._version
	if current ~= nil and not self._desynced and snapshot.version < current then
		-- Snapshot mais antigo que o estado atual: marcar dessincronizado, resetar
		-- cooldown e pedir snapshot atualizado.
		self._desynced = true
		self._lastRequestAt = nil
		-- Pede direto, sem rearme: RequestSnapshot marcaria o cooldown de novo e o
		-- proximo pedido sairia bloqueado. Aqui o cooldown fica zerado.
		self._requestSnapshot()
		return "stale"
	end
	local wasReady = self:IsReady()
	self._state = snapshot.state
	self._version = snapshot.version
	self._desynced = false
	self._lastRequestAt = nil

	local keys = {}
	for key in snapshot.state do
		table.insert(keys, key)
	end
	self:_notify(keys)
	if not wasReady then
		self.Ready:Fire()
	end
	return "applied"
end

function Store.ApplyPatch(self: Store, patch: any): ApplyResult
	if type(patch) ~= "table" or type(patch.version) ~= "number" or type(patch.patch) ~= "table" then
		return "invalid"
	end
	local state = self._state :: any
	local current = self._version
	if state == nil or current == nil then
		self:RequestSnapshot()
		return "waiting"
	end
	if self._desynced then
		-- Dessincronizado: respeitar cooldown e pedir snapshot se permitido.
		self:RequestSnapshot()
		return "desynced"
	end
	if patch.version <= current then
		return "stale"
	end
	if patch.version > current + 1 then
		-- Salto de versao: marcar dessincronizado, resetar cooldown e pedir snapshot.
		self._desynced = true
		self._lastRequestAt = nil
		self:RequestSnapshot()
		return "gap"
	end

	local keys = {}
	for key, value in patch.patch do
		state[key] = value
		table.insert(keys, key)
	end
	self._version = patch.version
	self:_notify(keys)
	return "applied"
end

-- Liga a Store aos RemoteEvents (StateSnapshot e StatePatch). Devolve uma funcao que desliga.
function Store.Attach(self: Store, snapshotEvent: any, patchEvent: any): () -> ()
	local snapshotConnection = snapshotEvent.OnClientEvent:Connect(function(snapshot: any)
		self:ApplySnapshot(snapshot)
	end)
	local patchConnection = patchEvent.OnClientEvent:Connect(function(patch: any)
		self:ApplyPatch(patch)
	end)
	return function()
		snapshotConnection:Disconnect()
		patchConnection:Disconnect()
	end
end

return Store
