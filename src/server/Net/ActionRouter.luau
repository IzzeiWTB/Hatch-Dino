--!strict
-- Porta unica de entrada das acoes do cliente (docs/ARCHITECTURE.md secao 7). Dono: gameplay.
--
-- Ordem de validacao: limite global -> acao conhecida -> requestId (formato e repeticao) -> limite
-- da acao -> schema do payload -> dados carregados -> execucao em fila por jogador.
-- O cliente so recebe um codigo do enum ErrorCodes; mensagens de erro reais ficam no log do servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)

local Limits = require(ReplicatedStorage.Shared.Config.Economy).RateLimits
local RateLimiter = require(script.Parent.RateLimiter)

export type Handler = (player: Player, payload: any) -> (boolean, string?, { [string]: any }?)

export type Deps = {
	-- RemoteEvents (ver Remotes.Setup): precisa de ActionRequest e ActionResult.
	remotes: { [string]: any },
	isLoaded: (player: Player) -> boolean,
	rateLimiter: RateLimiter.RateLimiter?,
	clock: (() -> number)?,
	warn: ((message: string) -> ())?,
}

type PlayerState = {
	seen: { [string]: boolean },
	ring: { string },
	position: number,
	queue: { () -> () },
	running: boolean,
	-- Threads esperando o jogador ficar ocioso (ver WaitIdle).
	idleWaiters: { () -> () },
}

type Registered = { schema: Schema.Validator, handler: Handler }

local validCodes: { [string]: boolean } = {}
for _, code in ErrorCodes :: { [string]: string } do
	validCodes[code] = true
end

local Router = {}
Router.__index = Router

export type Router = typeof(setmetatable(
	{} :: {
		_registered: { [string]: Registered },
		_players: { [number]: PlayerState },
		-- Quem saiu com acao em andamento: WaitIdle precisa achar o estado.
		_draining: { [number]: PlayerState },
		_deps: Deps?,
		_limiter: RateLimiter.RateLimiter?,
		_connection: { Disconnect: (any) -> () }?,
	},
	Router
))

function Router.new(deps: Deps?): Router
	local self = setmetatable({
		_registered = {},
		_players = {},
		_draining = {},
		_deps = nil,
		_limiter = nil,
		_connection = nil,
	}, Router)
	if deps then
		Router.Configure(self, deps)
	end
	return self
end

function Router.Configure(self: Router, deps: Deps)
	self._deps = deps
	if deps.rateLimiter then
		self._limiter = deps.rateLimiter
		return
	end
	local rules = table.clone(Limits.Rules)
	rules["*"] = Limits.Global
	self._limiter = RateLimiter.new({ default = Limits.Default, rules = rules }, deps.clock or os.clock)
end

function Router.Register(self: Router, action: string, schema: Schema.Validator, handler: Handler)
	if (Actions :: { [string]: string })[action] ~= action then
		error(`ActionRouter: unknown action "{action}"`, 2)
	end
	if self._registered[action] ~= nil then
		error(`ActionRouter: action "{action}" is already registered`, 2)
	end
	self._registered[action] = { schema = schema, handler = handler }
end

local function logWarning(self: Router, message: string)
	local deps = self._deps
	if deps and deps.warn then
		deps.warn(message)
	else
		warn(message)
	end
end

local requestIdValidator = Schema.id()

local function isValidRequestId(requestId: any): boolean
	return (requestIdValidator(requestId))
end

local function respond(
	self: Router,
	player: Player,
	requestId: any,
	ok: boolean,
	code: string,
	data: { [string]: any }?
)
	if not isValidRequestId(requestId) then
		return
	end
	local deps = self._deps
	if deps == nil then
		return
	end
	local remote = deps.remotes[RemoteNames.ActionResult]
	if remote then
		remote:FireClient(player, { requestId = requestId, ok = ok, code = code, data = data })
	end
end

local function stateFor(self: Router, player: Player): PlayerState
	local state = self._players[player.UserId]
	if state == nil then
		state = { seen = {}, ring = {}, position = 1, queue = {}, running = false, idleWaiters = {} }
		self._players[player.UserId] = state
	end
	return state :: PlayerState
end

-- Registra o id e descarta o mais antigo quando a janela enche. Devolve false se ja foi usado.
local function rememberRequestId(state: PlayerState, requestId: string): boolean
	if state.seen[requestId] then
		return false
	end
	local limit = Limits.RecentRequestIds
	local evicted = state.ring[state.position]
	if evicted ~= nil then
		state.seen[evicted] = nil
	end
	state.ring[state.position] = requestId
	state.seen[requestId] = true
	state.position = state.position % limit + 1
	return true
end

local function execute(self: Router, player: Player, requestId: string, registered: Registered, payload: any): string
	local deps = self._deps :: Deps
	if not deps.isLoaded(player) then
		respond(self, player, requestId, false, ErrorCodes.NOT_LOADED, nil)
		return ErrorCodes.NOT_LOADED
	end

	local success, ok, code, data = pcall(registered.handler, player, payload)
	if not success then
		logWarning(self, `ActionRouter: handler failed for {player.UserId}: {tostring(ok)}`)
		respond(self, player, requestId, false, ErrorCodes.INTERNAL_ERROR, nil)
		return ErrorCodes.INTERNAL_ERROR
	end

	local finalCode = code
	if ok == true and finalCode == nil then
		finalCode = ErrorCodes.OK
	end
	if
		type(ok) ~= "boolean"
		or type(finalCode) ~= "string"
		or not validCodes[finalCode]
		or (data ~= nil and type(data) ~= "table")
	then
		logWarning(self, "ActionRouter: handler returned an invalid result")
		respond(self, player, requestId, false, ErrorCodes.INTERNAL_ERROR, nil)
		return ErrorCodes.INTERNAL_ERROR
	end

	respond(self, player, requestId, ok, finalCode, data)
	return finalCode
end

-- Processa um pedido. Devolve o codigo final (usado em teste); "QUEUED" se esperou na fila e foi
-- executado depois, por outra chamada.
function Router.Handle(self: Router, player: Player, action: any, requestId: any, payload: any): string
	local deps = self._deps
	local limiter = self._limiter
	if deps == nil or limiter == nil then
		return ErrorCodes.INTERNAL_ERROR
	end
	local userId = player.UserId

	if not limiter:Allow(userId, "*") then
		respond(self, player, requestId, false, ErrorCodes.RATE_LIMITED, nil)
		return ErrorCodes.RATE_LIMITED
	end

	local registered = if type(action) == "string" then self._registered[action] else nil
	if registered == nil then
		respond(self, player, requestId, false, ErrorCodes.INVALID_ACTION, nil)
		return ErrorCodes.INVALID_ACTION
	end

	if not isValidRequestId(requestId) then
		return ErrorCodes.INVALID_PAYLOAD
	end
	local state = stateFor(self, player)
	if not rememberRequestId(state, requestId) then
		respond(self, player, requestId, false, ErrorCodes.DUPLICATE_REQUEST, nil)
		return ErrorCodes.DUPLICATE_REQUEST
	end

	if not limiter:Allow(userId, action) then
		respond(self, player, requestId, false, ErrorCodes.RATE_LIMITED, nil)
		return ErrorCodes.RATE_LIMITED
	end

	local schemaOk = Schema.check(registered.schema, payload)
	if not schemaOk then
		respond(self, player, requestId, false, ErrorCodes.INVALID_PAYLOAD, nil)
		return ErrorCodes.INVALID_PAYLOAD
	end

	-- Fila por jogador: uma acao por vez, na ordem de chegada, mesmo que o handler espere (DataStore).
	local finalCode = "QUEUED"
	local executedHere = false
	table.insert(state.queue, function()
		-- O jogador pode ter saido enquanto esperava na fila.
		if self._players[userId] ~= state then
			return
		end
		local result = execute(self, player, requestId, registered, payload)
		if not executedHere then
			finalCode = result
		end
	end)
	if state.running then
		executedHere = true
		return finalCode
	end

	state.running = true
	while true do
		local job = table.remove(state.queue, 1)
		if job == nil then
			break
		end
		local jobOk, jobError = pcall(job :: () -> any)
		if not jobOk then
			logWarning(self, `ActionRouter: queued action failed: {tostring(jobError)}`)
		end
	end
	state.running = false
	if self._draining[userId] == state then
		self._draining[userId] = nil
	end
	local waiters = state.idleWaiters
	state.idleWaiters = {}
	for _, wake in waiters do
		wake()
	end
	return finalCode
end

local function isIdleState(state: PlayerState?): boolean
	return state == nil or (not state.running and #state.queue == 0)
end

local function stateOf(self: Router, player: Player): PlayerState?
	return self._players[player.UserId] or self._draining[player.UserId]
end

-- True quando o jogador nao tem acao em andamento nem na fila.
function Router.IsIdle(self: Router, player: Player): boolean
	return isIdleState(stateOf(self, player))
end

-- Cede ate o jogador ficar ocioso. Devolve false se `timeout` (segundos) acabou antes.
-- Chamar de dentro de um handler do proprio jogador espera para sempre (ate o timeout).
function Router.WaitIdle(self: Router, player: Player, timeout: number?): boolean
	local state = stateOf(self, player)
	if state == nil or isIdleState(state) then
		return true
	end
	local thread = coroutine.running()
	local result: boolean? = nil
	local timer: thread? = nil
	local function finish(idle: boolean)
		if result ~= nil then
			return
		end
		result = idle
		if timer ~= nil and idle then
			task.cancel(timer)
		end
		task.spawn(thread)
	end
	table.insert(state.idleWaiters, function()
		finish(true)
	end)
	if timeout ~= nil then
		timer = task.delay(timeout, function()
			finish(false)
		end)
	end
	coroutine.yield()
	return result == true
end

function Router.Connect(self: Router)
	local deps = self._deps
	if deps == nil then
		error("ActionRouter: Configure must run before Connect", 2)
	end
	local remote = deps.remotes[RemoteNames.ActionRequest]
	self._connection = remote.OnServerEvent:Connect(function(player: Player, action: any, requestId: any, payload: any)
		self:Handle(player, action, requestId, payload)
	end)
end

function Router.PlayerRemoving(self: Router, player: Player)
	local state = self._players[player.UserId]
	if state ~= nil and state.running then
		self._draining[player.UserId] = state
	end
	self._players[player.UserId] = nil
	local limiter = self._limiter
	if limiter then
		limiter:Clear(player.UserId)
	end
end

-- Instancia unica usada pelos servicos ----------------------------------------------------------------

local ActionRouter = {}

ActionRouter.new = Router.new

local default = Router.new()

function ActionRouter.Register(action: string, schema: Schema.Validator, handler: Handler)
	default:Register(action, schema, handler)
end

function ActionRouter.Start(deps: Deps)
	default:Configure(deps)
	default:Connect()
end

function ActionRouter.PlayerRemoving(player: Player)
	default:PlayerRemoving(player)
end

function ActionRouter.IsIdle(player: Player): boolean
	return default:IsIdle(player)
end

function ActionRouter.WaitIdle(player: Player, timeout: number?): boolean
	return default:WaitIdle(player, timeout)
end

function ActionRouter.Default(): Router
	return default
end

return ActionRouter
