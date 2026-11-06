-- Instancias para testes, apoiadas nas instancias reais do Lune: interface, partes, modelos e prompts.
-- propriedade, tipo do valor e enum sao conferidos contra a API do Roblox, algo que o verificador
-- de tipos nao faz quando as propriedades passam por um dicionario. O Lune nao implementa eventos
-- nem propriedades calculadas pelo motor; essas ficam aqui, e nada e desenhado de verdade.

local roblox = require("@lune/roblox")

local GuiInstance = {}

local database = roblox.getReflectionDatabase()

-- Estas continuam no falso do servidor: o Lune nao implementa rede, e os testes inspecionam `fired`.
local SERVER_FAKE_CLASSES = {
	BindableEvent = true,
	BindableFunction = true,
	Folder = true,
	RemoteEvent = true,
	RemoteFunction = true,
	UnreliableRemoteEvent = true,
}

local EVENTS = {
	Activated = true,
	AncestryChanged = true,
	AttributeChanged = true,
	Changed = true,
	ChildAdded = true,
	ChildRemoved = true,
	DescendantAdded = true,
	DescendantRemoving = true,
	Destroying = true,
	FocusLost = true,
	Focused = true,
	InputBegan = true,
	InputChanged = true,
	InputEnded = true,
	MouseButton1Click = true,
	MouseButton1Down = true,
	MouseButton1Up = true,
	MouseButton2Click = true,
	MouseEnter = true,
	MouseLeave = true,
	MouseMoved = true,
	PromptButtonHoldBegan = true,
	PromptButtonHoldEnded = true,
	PromptHidden = true,
	PromptShown = true,
	TouchEnded = true,
	TouchTap = true,
	Touched = true,
	TriggerEnded = true,
	Triggered = true,
}

-- Calculadas pelo motor: o Lune nao tem valor para elas.
local COMPUTED = {
	AbsolutePosition = function()
		return roblox.Vector2.new(0, 0)
	end,
	AbsoluteSize = function()
		return roblox.Vector2.new(800, 600)
	end,
	AbsoluteContentSize = function()
		return roblox.Vector2.new(0, 0)
	end,
	AbsoluteRotation = function()
		return 0
	end,
	TextBounds = function()
		return roblox.Vector2.new(0, 0)
	end,
	TextFits = function()
		return true
	end,
}

local function findProperty(className: string, name: string)
	local class = database:FindClass(className)
	while class do
		if class.Properties[name] then
			return class.Properties[name]
		end
		class = class.Superclass and database:FindClass(class.Superclass)
	end
	return nil
end

function GuiInstance.usesRealApi(className: string): boolean
	return SERVER_FAKE_CLASSES[className] ~= true
end

function GuiInstance.classExists(className: string): boolean
	return database:FindClass(className) ~= nil
end

function GuiInstance.newFactory(newSignal: () -> any)
	local proxies = {}
	local nextId = 0
	local factory = {}
	local proxyMeta = {}

	local function isProxy(value): boolean
		return type(value) == "table" and getmetatable(value) == proxyMeta
	end

	local function unwrap(value)
		if isProxy(value) then
			return rawget(value, "_real")
		end
		return value
	end

	local function wrap(value)
		if typeof(value) ~= "Instance" then
			return value
		end
		return proxies[value:GetAttribute("HarnessProxyId")] or value
	end

	local function wrapList(value)
		if type(value) ~= "table" then
			return wrap(value)
		end
		local list = {}
		for index, item in value do
			list[index] = wrap(item)
		end
		return list
	end

	-- Pai que nao e proxy (Folder falso, no virtual): a hierarquia fica registrada aqui.
	local function setFakeParent(proxy, parent)
		local members = rawget(proxy, "_members")
		local previous = members.Parent
		if previous ~= nil and rawget(previous, "_children") then
			rawget(previous, "_children")[rawget(proxy, "_real").Name] = nil
		end
		members.Parent = parent
		if parent ~= nil and rawget(parent, "_children") then
			rawget(parent, "_children")[rawget(proxy, "_real").Name] = proxy
		end
	end

	-- Como no Roblox, a instancia destruida continua legivel e so o Parent trava. Por isso a
	-- instancia real do Lune nao e destruida: ela apenas sai da arvore.
	local function destroyProxy(proxy)
		if rawget(proxy, "_destroyed") then
			return
		end
		rawset(proxy, "_destroyed", true)
		local real = rawget(proxy, "_real")
		for _, child in real:GetChildren() do
			destroyProxy(wrap(child))
		end
		local destroying = rawget(proxy, "_members").Destroying
		if destroying then
			destroying:Fire()
		end
		setFakeParent(proxy, nil)
		real.Parent = nil
	end

	-- O Lune nao implementa estes metodos do motor.
	local ENGINE_METHODS = {
		PivotTo = function(proxy, target)
			rawset(proxy, "_pivot", target)
			if findProperty(rawget(proxy, "ClassName"), "CFrame") then
				rawget(proxy, "_real").CFrame = target
			end
		end,
		GetPivot = function(proxy)
			local pivot = rawget(proxy, "_pivot")
			if pivot then
				return pivot
			end
			if findProperty(rawget(proxy, "ClassName"), "CFrame") then
				return rawget(proxy, "_real").CFrame
			end
			return roblox.CFrame.new()
		end,
	}

	proxyMeta.__index = function(self, key)
		if ENGINE_METHODS[key] then
			return ENGINE_METHODS[key]
		end
		if key == "Destroy" then
			return function(proxy)
				destroyProxy(proxy)
			end
		end
		if key == "ClearAllChildren" then
			return function(proxy)
				for _, child in rawget(proxy, "_real"):GetChildren() do
					destroyProxy(wrap(child))
				end
			end
		end
		local members = rawget(self, "_members")
		if members[key] ~= nil then
			return members[key]
		end
		local className = rawget(self, "ClassName")
		if EVENTS[key] then
			members[key] = newSignal()
			return members[key]
		end
		if COMPUTED[key] and findProperty(className, key) then
			return COMPUTED[key]()
		end
		if key == "GetPropertyChangedSignal" then
			return function(_, name: string)
				if findProperty(className, name) == nil then
					error(`{className}.{name} is not a valid property`, 2)
				end
				local signals = rawget(self, "_propertySignals")
				signals[name] = signals[name] or newSignal()
				return signals[name]
			end
		end

		local real = rawget(self, "_real")
		local ok, value = pcall(function()
			return real[key]
		end)
		if not ok then
			error(`{className}.{key} is not a valid member`, 2)
		end
		if type(value) == "function" then
			return function(_, ...)
				local arguments = table.pack(...)
				for index = 1, arguments.n do
					arguments[index] = unwrap(arguments[index])
				end
				return wrapList(value(real, table.unpack(arguments, 1, arguments.n)))
			end
		end
		return wrap(value)
	end

	proxyMeta.__newindex = function(self, key, value)
		local className = rawget(self, "ClassName")
		local members = rawget(self, "_members")
		if key == "Parent" and rawget(self, "_destroyed") then
			error(`The Parent property of {className} is locked`, 2)
		end
		if key == "Parent" and value ~= nil and not isProxy(value) then
			rawget(self, "_real").Parent = nil
			setFakeParent(self, value)
			return
		end
		if key == "Parent" then
			setFakeParent(self, nil)
		end
		local ok, err = pcall(function()
			rawget(self, "_real")[key] = unwrap(value)
		end)
		if not ok then
			error(`Cannot set {className}.{key}: {err}`, 2)
		end
		local signal = rawget(self, "_propertySignals")[key]
		if signal then
			signal:Fire()
		end
	end

	proxyMeta.__tostring = function(self)
		return `GuiInstance<{rawget(self, "ClassName")}>`
	end

	function factory.new(className: string, parent)
		local real = roblox.Instance.new(className)
		nextId += 1
		real:SetAttribute("HarnessProxyId", nextId)
		local proxy = setmetatable({
			ClassName = className,
			_real = real,
			_members = {},
			_propertySignals = {},
		}, proxyMeta)
		proxies[nextId] = proxy
		if parent ~= nil then
			proxy.Parent = parent
		end
		return proxy
	end

	return factory
end

function GuiInstance.newTweenService(newSignal: () -> any)
	local service = {}

	function service:Create(instance, _info, goal)
		for property in goal do
			local _ = instance[property]
		end
		local tween = { Completed = newSignal(), PlaybackState = roblox.Enum.PlaybackState.Begin }

		function tween:Play()
			for property, value in goal do
				instance[property] = value
			end
			self.PlaybackState = roblox.Enum.PlaybackState.Completed
			self.Completed:Fire(self.PlaybackState)
		end

		function tween:Cancel() end
		function tween:Pause() end
		function tween:Destroy() end

		return tween
	end

	return service
end

return GuiInstance
