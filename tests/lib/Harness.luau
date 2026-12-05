-- Roda modulos do jogo fora do Roblox Studio, usando o mesmo require por instancia.
-- A arvore virtual vem de default.project.json, entao os testes enxergam o mapeamento real do Rojo.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")

local GuiInstance = require("./GuiInstance")

local Harness = {}

-- Sinal -------------------------------------------------------------------------------------------

local handlerErrors: { string } = {}

-- Devolve e limpa os erros acontecidos dentro de handlers.
function Harness.takeHandlerErrors(): { string }
	local errors = handlerErrors
	handlerErrors = {}
	return errors
end

local function newSignal()
	local signal = { _handlers = {} }

	function signal:Connect(handler)
		table.insert(self._handlers, handler)
		local connection = { Connected = true }
		function connection.Disconnect()
			connection.Connected = false
			local index = table.find(signal._handlers, handler)
			if index then
				table.remove(signal._handlers, index)
			end
		end
		return connection
	end

	function signal:Once(handler)
		local connection
		connection = self:Connect(function(...)
			connection.Disconnect()
			handler(...)
		end)
		return connection
	end

	-- Como no Roblox, cada handler roda na propria thread: quem dispara nao espera o handler ceder.
	-- O erro nao volta para quem disparou, entao fica registrado para reprovar a execucao.
	function signal:Fire(...)
		for _, handler in table.clone(self._handlers) do
			task.spawn(function(...)
				local ok, err = xpcall(handler, debug.traceback, ...)
				if not ok then
					table.insert(handlerErrors, tostring(err))
				end
			end, ...)
		end
	end

	return signal
end

Harness.newSignal = newSignal

-- Espera tempo real. O sandbox do Lune so avanca o relogio quando o teste dispara o
-- coracao do RunService, entao as animacoes que dependem de tempo real precisam desta espera.
function Harness.wait(seconds: number)
	local deadline = os.clock() + seconds
	while os.clock() < deadline do
		local _ = os.clock()
	end
end

-- Arvore virtual ----------------------------------------------------------------------------------

local Node = {}
Node.__index = function(self, key)
	local method = rawget(Node, key)
	if method ~= nil then
		return method
	end
	local child = rawget(self, "_children")[key]
	if child then
		return child
	end
	error(`{key} is not a valid member of {rawget(self, "Name")}`, 2)
end

local function newNode(name: string, className: string, parent)
	local node = setmetatable({ Name = name, ClassName = className, Parent = parent, _children = {} }, Node)
	if parent then
		rawget(parent, "_children")[name] = node
	end
	return node
end

function Node:FindFirstChild(name: string)
	return rawget(self, "_children")[name]
end

function Node:WaitForChild(name: string)
	return self:FindFirstChild(name) or error(`Infinite yield on {name}`)
end

function Node:GetChildren()
	local children = {}
	for _, child in rawget(self, "_children") do
		table.insert(children, child)
	end
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)
	return children
end

function Node:IsA(className: string): boolean
	return rawget(self, "ClassName") == className
end

function Node:GetFullName(): string
	local parent = rawget(self, "Parent")
	if parent then
		return `{parent:GetFullName()}.{rawget(self, "Name")}`
	end
	return rawget(self, "Name")
end

local SCRIPT_SUFFIXES = { ".server.luau", ".client.luau", ".luau" }

local function stripSuffix(fileName: string): (string?, string?)
	for _, suffix in SCRIPT_SUFFIXES do
		if string.sub(fileName, -#suffix) == suffix then
			local className = "ModuleScript"
			if suffix == ".server.luau" then
				className = "Script"
			elseif suffix == ".client.luau" then
				className = "LocalScript"
			end
			return string.sub(fileName, 1, -#suffix - 1), className
		end
	end
	return nil, nil
end

local function mountDirectory(node, directory: string)
	local entries = fs.readDir(directory)
	table.sort(entries)
	for _, entry in entries do
		local path = `{directory}/{entry}`
		if fs.isDir(path) then
			mountDirectory(newNode(entry, "Folder", node), path)
		else
			local baseName, className = stripSuffix(entry)
			if baseName == "init" then
				rawset(node, "ClassName", className)
				rawset(node, "_file", path)
			elseif baseName then
				rawset(newNode(baseName, className :: string, node), "_file", path)
			end
		end
	end
end

local function mountProjectTree(projectNode, instance)
	local path = projectNode["$path"]
	if path then
		mountDirectory(instance, path)
	end
	for key, child in projectNode do
		if type(child) == "table" and string.sub(key, 1, 1) ~= "$" then
			local existing = instance:FindFirstChild(key)
			mountProjectTree(child, existing or newNode(key, child["$className"] or "Folder", instance))
		end
	end
end

-- Falsos do Roblox --------------------------------------------------------------------------------

local function newRandomShim()
	local Random = {}
	Random.__index = Random

	function Random.new(seed: number?)
		return setmetatable({ _state = (seed or 1) % 2147483647 + 1 }, Random)
	end

	local function step(self): number
		self._state = (self._state * 48271) % 2147483647
		return self._state / 2147483647
	end

	function Random:NextNumber(min: number?, max: number?): number
		local low, high = min or 0, max or 1
		return low + step(self) * (high - low)
	end

	function Random:NextInteger(min: number, max: number): number
		return min + math.floor(step(self) * (max - min + 1))
	end

	return Random
end

-- Backend compartilhavel: passe o mesmo em dois sandboxes para simular dois servidores.
function Harness.newDataStoreBackend()
	return { stores = {}, failures = {}, failuresAfterWrite = {}, conflicts = {}, writes = 0 }
end

local function newDataStore(backend, name: string, ordered: boolean)
	backend.stores[name] = backend.stores[name] or {}
	local records = backend.stores[name]
	local store = {}

	-- Como no Roblox, valores passam por JSON e toda operacao cede. Isso expoe mutacao sem
	-- save, valor que nao serializa e corridas entre requisicoes.
	local function encode(value): string
		if ordered and (type(value) ~= "number" or value % 1 ~= 0) then
			error("104: OrderedDataStore only accepts integer values")
		end
		return serde.encode("json", { value = value })
	end

	local function decode(encoded: string?)
		if encoded == nil then
			return nil
		end
		return serde.decode("json", encoded).value
	end

	local function consume(counters, operation: string): boolean
		local remaining = counters[operation] or 0
		if remaining > 0 then
			counters[operation] = remaining - 1
			return true
		end
		return false
	end

	local function begin(operation: string)
		task.wait()
		if consume(backend.failures, operation) then
			error(`503: DataStore {operation} failed`)
		end
	end

	-- A documentacao avisa que uma chamada com erro pode ter sido aplicada no backend.
	local function finishWrite(operation: string)
		backend.writes += 1
		if consume(backend.failuresAfterWrite, operation) then
			error(`503: DataStore {operation} failed after being applied`)
		end
	end

	function store:GetAsync(key: string)
		begin("GetAsync")
		return decode(records[key])
	end

	function store:SetAsync(key: string, value)
		begin("SetAsync")
		records[key] = encode(value)
		finishWrite("SetAsync")
	end

	function store:UpdateAsync(key: string, transform)
		begin("UpdateAsync")
		if consume(backend.conflicts, "UpdateAsync") then
			transform(decode(records[key]), nil)
		end
		local nextValue = transform(decode(records[key]), nil)
		if nextValue ~= nil then
			records[key] = encode(nextValue)
			finishWrite("UpdateAsync")
		end
		return decode(records[key])
	end

	function store:RemoveAsync(key: string)
		begin("RemoveAsync")
		local previous = decode(records[key])
		records[key] = nil
		return previous
	end

	function store:GetSortedAsync(ascending: boolean, pageSize: number)
		begin("GetSortedAsync")
		local rows = {}
		for key, value in records do
			table.insert(rows, { key = key, value = decode(value) })
		end
		table.sort(rows, function(a, b)
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		local page = {}
		for index = 1, math.min(pageSize, #rows) do
			page[index] = rows[index]
		end
		return {
			IsFinished = true,
			GetCurrentPage = function()
				return page
			end,
		}
	end

	return store
end

local function newFakeInstance()
	local FakeInstance = {}
	local gui = GuiInstance.newFactory(newSignal)

	function FakeInstance.new(className: string, parent)
		if not GuiInstance.classExists(className) then
			error(`{className} is not a valid Roblox class`, 2)
		end
		if GuiInstance.usesRealApi(className) then
			return gui.new(className, parent)
		end

		local instance = { ClassName = className, Name = className, Parent = parent, fired = {}, _children = {} }

		if className == "RemoteEvent" then
			instance.OnServerEvent = newSignal()
			instance.OnClientEvent = newSignal()
			function instance:FireClient(player, ...)
				table.insert(self.fired, { player = player, args = { ... } })
			end
			function instance:FireAllClients(...)
				table.insert(self.fired, { player = nil, args = { ... } })
			end
			function instance:FireServer(...)
				table.insert(self.fired, { player = nil, args = { ... } })
				self.OnServerEvent:Fire(...)
			end
		end

		function instance:FindFirstChild(name: string)
			return self._children[name]
		end

		function instance:WaitForChild(name: string)
			return self._children[name] or error(`Infinite yield on {name}`)
		end

		function instance:Destroy() end

		return setmetatable(instance, {
			__newindex = function(self, key, value)
				rawset(self, key, value)
				if key == "Parent" and value ~= nil and rawget(value, "_children") then
					rawget(value, "_children")[rawget(self, "Name")] = self
				end
			end,
		})
	end

	return FakeInstance
end

-- Sandbox -----------------------------------------------------------------------------------------

function Harness.new(
	options: {
		dataStoreBackend: any?,
		now: number?,
		studio: boolean?,
		dataStoreUnavailable: boolean?,
		-- Monta o sandbox com cara de cliente: LocalPlayer com PlayerGui e a pasta Remotes.
		client: boolean?,
	}?
)
	local opts = options or {}
	local sandbox = {
		now = opts.now or 1800000000,
		dataStoreBackend = opts.dataStoreBackend or Harness.newDataStoreBackend(),
		players = {},
		studio = opts.studio == true,
		jobId = `job-{math.random(1, 1000000)}`,
	}

	function sandbox:advance(seconds: number)
		self.now += seconds
	end

	local project = serde.decode("json", fs.readFile("default.project.json"))
	local dataModel = newNode("game", "DataModel", nil)
	rawset(dataModel, "JobId", sandbox.jobId)
	rawset(dataModel, "PlaceId", 1)
	mountProjectTree(project.tree, dataModel)

	local replicatedStorage = dataModel:FindFirstChild("ReplicatedStorage")
	local workspaceNode = dataModel:FindFirstChild("Workspace") or newNode("Workspace", "Workspace", dataModel)
	rawset(workspaceNode, "GetServerTimeNow", function()
		return sandbox.now
	end)

	local fakePlayers = {
		PlayerAdded = newSignal(),
		PlayerRemoving = newSignal(),
		MaxPlayers = 8,
	}
	function fakePlayers:GetPlayers()
		return table.clone(sandbox.players)
	end

	local counter = 0
	local fakes = {
		Players = fakePlayers,
		RunService = {
			Heartbeat = newSignal(),
			IsStudio = function()
				return sandbox.studio
			end,
			IsServer = function()
				return true
			end,
			IsClient = function()
				return false
			end,
		},
		TweenService = GuiInstance.newTweenService(newSignal),
		UserInputService = {
			TouchEnabled = false,
			KeyboardEnabled = true,
			MouseEnabled = true,
			GamepadEnabled = false,
			InputBegan = newSignal(),
			InputEnded = newSignal(),
			InputChanged = newSignal(),
		},
		HttpService = {
			GenerateGUID = function()
				counter += 1
				return string.format("00000000-0000-4000-8000-%012d", counter)
			end,
			JSONEncode = function(_, value)
				return serde.encode("json", value)
			end,
			JSONDecode = function(_, value)
				return serde.decode("json", value)
			end,
		},
		DataStoreService = {
			GetDataStore = function(_, name: string)
				if opts.dataStoreUnavailable then
					error("You must publish this place to the web to access DataStore.")
				end
				return newDataStore(sandbox.dataStoreBackend, name, false)
			end,
			GetOrderedDataStore = function(_, name: string)
				return newDataStore(sandbox.dataStoreBackend, `ordered:{name}`, true)
			end,
		},
	}
	sandbox.fakes = fakes

	rawset(dataModel, "GetService", function(_, name: string)
		return fakes[name] or dataModel:FindFirstChild(name) or error(`Service {name} is not faked in the harness`)
	end)
	rawset(dataModel, "BindToClose", function(_, handler)
		sandbox.closeHandler = handler
	end)

	local FakeInstance = newFakeInstance()
	local Random = newRandomShim()
	local cache = {}
	local loading = {}
	local requireNode

	local function environmentFor(node)
		return {
			script = node,
			require = requireNode,
			game = dataModel,
			workspace = workspaceNode,
			task = task,
			Instance = FakeInstance,
			Random = Random,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			UDim = roblox.UDim,
			UDim2 = roblox.UDim2,
			Vector2 = roblox.Vector2,
			Rect = roblox.Rect,
			Font = roblox.Font,
			BrickColor = roblox.BrickColor,
			ColorSequence = roblox.ColorSequence,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberSequence = roblox.NumberSequence,
			NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
			NumberRange = roblox.NumberRange,
			TweenInfo = {
				new = function(...)
					return table.freeze({ ... })
				end,
			},
			Enum = roblox.Enum,
			os = {
				time = function()
					return sandbox.now
				end,
				clock = os.clock,
				date = os.date,
			},
		}
	end

	requireNode = function(node)
		local file = rawget(node, "_file")
		if not file then
			error(`{node:GetFullName()} is not a ModuleScript`)
		end
		if cache[node] ~= nil then
			return cache[node]
		end
		if loading[node] then
			error(`Circular require at {node:GetFullName()}`)
		end
		loading[node] = true
		local chunk = luau.load(fs.readFile(file), { debugName = file, environment = environmentFor(node) })
		local result = chunk()
		loading[node] = nil
		if result == nil then
			error(`{node:GetFullName()} did not return a value`)
		end
		cache[node] = result
		return result
	end

	-- Caminho no estilo "ReplicatedStorage/Shared/Modules/Xp".
	-- Com fresh = true, roda o modulo de novo, sem o cache: serve para testar idempotencia.
	function sandbox.require(path: string, request: { fresh: boolean }?)
		local node = dataModel
		for _, segment in string.split(path, "/") do
			node = node:FindFirstChild(segment) or error(`Harness path not found: {path} (at {segment})`)
		end
		if request ~= nil and request.fresh == true then
			local file = rawget(node, "_file")
			if not file then
				error(`{node:GetFullName()} is not a ModuleScript`)
			end
			local chunk = luau.load(fs.readFile(file), { debugName = file, environment = environmentFor(node) })
			return chunk()
		end
		return requireNode(node)
	end

	function sandbox.addPlayer(userId: number, name: string?)
		local player = { UserId = userId, Name = name or `Player{userId}`, kicked = nil }
		function player:Kick(reason: string?)
			self.kicked = reason or true
		end
		table.insert(sandbox.players, player)
		return player
	end

	-- Sandbox com cara de cliente: o jogador local com PlayerGui e a pasta Remotes, como no Studio.
	if opts.client == true then
		local playerGui = FakeInstance.new("Folder", nil)
		playerGui.Name = "PlayerGui"
		local localPlayer = {
			Name = "Player",
			UserId = 1,
			WaitForChild = function(_self, name: string)
				if name == "PlayerGui" then
					return playerGui
				end
				error(`Infinite yield on {name}`)
			end,
		}
		rawset(fakePlayers, "LocalPlayer", localPlayer)
		sandbox.playerGui = playerGui
		-- A pasta Remotes e criada pelo mesmo modulo que o servidor usa.
		local remotesModule = sandbox.require("ServerScriptService/Server/Net/Remotes")
		remotesModule.Setup(replicatedStorage)
	end

	sandbox.game = dataModel
	-- Mesmas globais que os modulos enxergam, para specs montarem instancias e valores.
	sandbox.environment = environmentFor(nil)
	sandbox.workspace = workspaceNode
	sandbox.replicatedStorage = replicatedStorage
	return sandbox
end

return Harness
