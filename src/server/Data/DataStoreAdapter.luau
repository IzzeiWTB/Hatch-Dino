--!strict
-- Acesso ao DataStore com lock de sessao, retry e escrita sempre via UpdateAsync.
-- Todo registro e um envelope { session = { jobId, lockedAt }?, data = PlayerData? }.
-- Regras (docs/ARCHITECTURE.md secao 5):
--   * Falha de leitura nunca cria nem grava perfil: o chamador recebe "error" e nao escreve nada.
--   * Um servidor so grava se ainda for dono do lock; senao a escrita e recusada ("lost_lock").
--   * O lock expira em `lockExpiry` segundos e e renovado a cada Save.
--   * Operacoes na mesma chave rodam em fila (uma por vez).
-- Dono: gameplay.

export type Options = {
	store: any, -- GlobalDataStore (ou falso de teste) com UpdateAsync
	jobId: string,
	now: () -> number,
	wait: (seconds: number) -> (),
	lockExpiry: number?,
	maxAttempts: number?,
	baseDelay: number?,
	maxDelay: number?,
	-- Em Studio sem acesso as APIs, cai para memoria e avisa no Output. Fora do Studio nunca acontece.
	studioMemoryFallback: boolean?,
	warn: ((message: string) -> ())?,
}

export type LoadResult = {
	status: "ok" | "new" | "locked" | "error",
	data: any?,
	reason: string?,
}

export type SaveResult = { ok: boolean, reason: string? }

local DataStoreAdapter = {}
DataStoreAdapter.__index = DataStoreAdapter

export type Adapter = typeof(setmetatable(
	{} :: {
		_store: any,
		_jobId: string,
		_now: () -> number,
		_wait: (number) -> (),
		_lockExpiry: number,
		_maxAttempts: number,
		_baseDelay: number,
		_maxDelay: number,
		_fallback: boolean,
		_warn: (string) -> (),
		_usingMemory: boolean,
		_queues: { [string]: { thread } },
	},
	DataStoreAdapter
))

DataStoreAdapter.DEFAULT_LOCK_EXPIRY = 420

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- Armazenamento em memoria com a mesma interface de UpdateAsync.
local function newMemoryStore()
	local records: { [string]: any } = {}
	local store = {}
	function store.UpdateAsync(_: any, key: string, transform: (any, any?) -> any?)
		local nextValue = transform(deepCopy(records[key]), nil)
		if nextValue ~= nil then
			records[key] = deepCopy(nextValue)
		end
		return deepCopy(records[key])
	end
	return store
end

function DataStoreAdapter.new(options: Options): Adapter
	return setmetatable({
		_store = options.store,
		_jobId = options.jobId,
		_now = options.now,
		_wait = options.wait,
		_lockExpiry = options.lockExpiry or DataStoreAdapter.DEFAULT_LOCK_EXPIRY,
		_maxAttempts = options.maxAttempts or 5,
		_baseDelay = options.baseDelay or 1,
		_maxDelay = options.maxDelay or 8,
		_fallback = options.studioMemoryFallback == true,
		_warn = options.warn or function(message: string)
			warn(message)
		end,
		_usingMemory = false,
		_queues = {},
	}, DataStoreAdapter)
end

-- Fila por chave -------------------------------------------------------------------------------------

local function acquire(self: Adapter, key: string)
	local queue = self._queues[key]
	if queue == nil then
		self._queues[key] = {}
		return
	end
	table.insert(queue, coroutine.running())
	coroutine.yield()
end

local function releaseQueue(self: Adapter, key: string)
	local queue = self._queues[key]
	local nextThread = table.remove(queue, 1)
	if nextThread then
		task.spawn(nextThread)
	else
		self._queues[key] = nil
	end
end

local function withKey(self: Adapter, key: string, fn: () -> any): any
	acquire(self, key)
	local results = table.pack(pcall(fn))
	releaseQueue(self, key)
	if not results[1] then
		error(results[2], 0)
	end
	return results[2]
end

-- Retry ----------------------------------------------------------------------------------------------

-- Reconhece o erro de Studio sem acesso as APIs sem depender da frase inteira (a mensagem muda entre
-- versoes). Exemplo real: "403: Cannot write to DataStore from studio if API access is not enabled."
local function isStudioApiError(message: string): boolean
	local text = string.lower(message)
	local function has(fragment: string): boolean
		return string.find(text, fragment, 1, true) ~= nil
	end
	if has("studioaccesstoapisnotallowed") or has("studio access to apis") or has("must publish this place") then
		return true
	end
	return has("studio") and (has("api access") or has("403:"))
end

-- Roda UpdateAsync com backoff exponencial. Devolve true ou false e o ultimo erro.
local function update(self: Adapter, key: string, transform: (any, any?) -> any?): (boolean, string?)
	local lastError = "unknown"
	for attempt = 1, self._maxAttempts do
		local ok, err = pcall(function()
			return self._store:UpdateAsync(key, transform)
		end)
		if ok then
			return true, nil
		end
		lastError = tostring(err)
		if self._fallback and not self._usingMemory and isStudioApiError(lastError) then
			self._usingMemory = true
			self._store = newMemoryStore()
			self._warn("DataStore API access is off in Studio; using in-memory storage. Progress will NOT persist.")
			-- Nao conta como tentativa: repete de imediato com o armazenamento em memoria.
			local retryOk, retryErr = pcall(function()
				return self._store:UpdateAsync(key, transform)
			end)
			if retryOk then
				return true, nil
			end
			lastError = tostring(retryErr)
		end
		if attempt < self._maxAttempts then
			local delay = math.min(self._maxDelay, self._baseDelay * 2 ^ (attempt - 1))
			self._wait(delay)
		end
	end
	return false, lastError
end

local ENVELOPE_KEYS = { session = true, data = true }

local function isEnvelope(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for key in value do
		if ENVELOPE_KEYS[key] == nil then
			return false
		end
	end
	if value.session ~= nil then
		local session = value.session
		if type(session) ~= "table" or type(session.jobId) ~= "string" or type(session.lockedAt) ~= "number" then
			return false
		end
	end
	return value.data == nil or type(value.data) == "table"
end

-- API ------------------------------------------------------------------------------------------------

-- Abre o perfil e toma o lock. "new" = chave sem dados (o chamador cria o perfil padrao).
function DataStoreAdapter.Load(self: Adapter, key: string): LoadResult
	return withKey(self, key, function(): LoadResult
		local outcome: LoadResult? = nil
		local function transform(current: any): any?
			outcome = nil
			local now = self._now()
			local mine = { jobId = self._jobId, lockedAt = now }
			if current == nil then
				outcome = { status = "new" }
				return { session = mine }
			end
			if not isEnvelope(current) then
				outcome = { status = "error", reason = "corrupt record" }
				return nil
			end
			local session = current.session
			if session ~= nil and session.jobId ~= self._jobId then
				local age = now - session.lockedAt
				if age < self._lockExpiry and age > -self._lockExpiry then
					outcome = { status = "locked" }
					return nil
				end
			end
			local result = deepCopy(current)
			result.session = mine
			outcome = { status = if current.data ~= nil then "ok" else "new", data = deepCopy(current.data) }
			return result
		end

		local ok, err = update(self, key, transform)
		if not ok then
			return { status = "error", reason = err }
		end
		if outcome == nil then
			return { status = "error", reason = "no result" }
		end
		return outcome :: LoadResult
	end)
end

-- Grava `data` se este servidor ainda tem o lock. `release = true` libera o lock junto.
function DataStoreAdapter.Save(self: Adapter, key: string, data: any, release: boolean?): SaveResult
	return withKey(self, key, function(): SaveResult
		local outcome: SaveResult? = nil
		local function transform(current: any): any?
			outcome = nil
			if release == true and isEnvelope(current) and current.session == nil and deepEqual(current.data, data) then
				-- Uma tentativa anterior com release ja foi aplicada (resultado desconhecido): nada a fazer.
				outcome = { ok = true }
				return nil
			end
			if not isEnvelope(current) or current.session == nil or current.session.jobId ~= self._jobId then
				outcome = { ok = false, reason = "lost_lock" }
				return nil
			end
			local storedData = current.data
			if
				type(storedData) == "table"
				and type(storedData.schemaVersion) == "number"
				and type(data.schemaVersion) == "number"
				and storedData.schemaVersion > data.schemaVersion
			then
				outcome = { ok = false, reason = "newer_schema" }
				return nil
			end
			outcome = { ok = true }
			local envelope: { [string]: any } = { data = deepCopy(data) }
			if not release then
				envelope.session = { jobId = self._jobId, lockedAt = self._now() }
			end
			return envelope
		end

		local ok, err = update(self, key, transform)
		if not ok then
			return { ok = false, reason = err }
		end
		return outcome or { ok = false, reason = "no result" }
	end)
end

-- Libera o lock sem alterar os dados (perfil recusado, jogador que saiu durante a carga).
function DataStoreAdapter.Release(self: Adapter, key: string): SaveResult
	return withKey(self, key, function(): SaveResult
		local outcome: SaveResult? = nil
		local function transform(current: any): any?
			outcome = nil
			if not isEnvelope(current) or current.session == nil or current.session.jobId ~= self._jobId then
				outcome = { ok = true, reason = "not_owner" }
				return nil
			end
			outcome = { ok = true }
			return { data = deepCopy(current.data) }
		end

		local ok, err = update(self, key, transform)
		if not ok then
			return { ok = false, reason = err }
		end
		return outcome or { ok = false, reason = "no result" }
	end)
end

function DataStoreAdapter.NewMemoryStore(): any
	return newMemoryStore()
end

return DataStoreAdapter
