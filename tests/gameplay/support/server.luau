-- Servidor de teste: monta todos os servicos reais, com relogio unico controlado pelo sandbox.
-- Carregado pelos specs de tests/gameplay (nao e um spec). Cada chamada a `new` e um servidor.
local task = require("@lune/task")

local Support = {}

-- Deixa as tarefas pendentes terminarem (cada operacao do DataStore falso cede).
function Support.settle(ticks: number?)
	for _ = 1, ticks or 40 do
		task.wait()
	end
end

-- options: backend, jobId, overrides (para DataService.Configure), limited (liga o limite de frequencia).
function Support.new(Harness, options)
	options = options or {}
	local sandbox = Harness.new({ dataStoreBackend = options.backend, studio = options.studio })
	rawset(sandbox.game, "JobId", options.jobId or "A")
	local ctx = { sandbox = sandbox, nextRequest = 0, svc = {}, delayed = {} }
	local g = sandbox.environment

	ctx.Bootstrap = sandbox.require("ServerScriptService/Server/Bootstrap")
	local folder =
		sandbox.game:FindFirstChild("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
	local services = ctx.Bootstrap.Collect(folder)
	for _, service in services do
		ctx.svc[service.Name] = service
	end
	ctx.DataService = ctx.svc.DataService
	ctx.PlayerData = sandbox.require("ServerScriptService/Server/Data/PlayerData")
	ctx.ErrorCodes = sandbox.require("ReplicatedStorage/Shared/Constants/ErrorCodes")
	ctx.Actions = sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
	ctx.ActionRouter = sandbox.require("ServerScriptService/Server/Net/ActionRouter")

	local config = {
		now = function()
			return sandbox.now
		end,
		wait = function(seconds)
			sandbox.now += seconds
			task.wait()
		end,
		delay = function(seconds, callback)
			-- Nada agendado dispara sozinho (patches, RequestSave): o teste chama runDelayed.
			table.insert(ctx.delayed, { seconds = seconds, callback = callback })
		end,
		autosaveTick = 1e9,
		lockedRetries = 2,
		lockedRetryDelay = 3,
	}
	for name, value in options.overrides or {} do
		config[name] = value
	end
	ctx.DataService.Configure(config)
	-- O timeout de turno da batalha usa o mesmo relogio: o teste dispara com runDelayed.
	local battleService = ctx.svc.BattleService
	if battleService ~= nil then
		battleService.Configure({
			delay = function(seconds, callback)
				table.insert(ctx.delayed, { seconds = seconds, callback = callback })
			end,
		})
	end
	ctx.Bootstrap.Run(services)

	if not options.limited then
		local dataService = ctx.DataService
		local remotes = {}
		local remoteNames = {
			"ActionRequest",
			"ActionResult",
			"StateSnapshot",
			"StatePatch",
			"GameEvent",
			"BattleStart",
			"BattleEvent",
		}
		for _, name in remoteNames do
			remotes[name] = sandbox.replicatedStorage:FindFirstChild("Remotes"):FindFirstChild(name)
		end
		ctx.ActionRouter.Default():Configure({
			remotes = remotes,
			isLoaded = function(player)
				return dataService.Get(player) ~= nil
			end,
			rateLimiter = {
				Allow = function()
					return true
				end,
				Clear = function() end,
			},
			warn = function() end,
		})
	end

	function ctx.remote(name)
		return sandbox.replicatedStorage:FindFirstChild("Remotes"):FindFirstChild(name)
	end

	function ctx.newCharacter()
		local character = g.Instance.new("Model")
		character.Name = "Character"
		local root = g.Instance.new("Part")
		root.Name = "HumanoidRootPart"
		root.Parent = character
		character.PrimaryPart = root
		return character
	end

	function ctx.joinNoWait(userId, joinOptions)
		local player = sandbox.addPlayer(userId)
		player.CharacterAdded = Harness.newSignal()
		if not (joinOptions and joinOptions.noCharacter) then
			player.Character = ctx.newCharacter()
		end
		sandbox.fakes.Players.PlayerAdded:Fire(player)
		return player
	end

	-- Entra e espera a carga terminar (carregado ou expulso) e os servicos reagirem.
	function ctx.join(userId, joinOptions)
		local player = ctx.joinNoWait(userId, joinOptions)
		for _ = 1, 400 do
			if ctx.DataService.Get(player) ~= nil or player.kicked ~= nil then
				break
			end
			task.wait()
		end
		Support.settle(4)
		return player
	end

	function ctx.leaveNoWait(player)
		local index = table.find(sandbox.players, player)
		if index then
			table.remove(sandbox.players, index)
		end
		sandbox.fakes.Players.PlayerRemoving:Fire(player)
	end

	function ctx.leave(player)
		ctx.leaveNoWait(player)
		Support.settle()
	end

	-- Executa (e esquece) tudo que foi agendado com DataService delay.
	function ctx.runDelayed()
		local pending = ctx.delayed
		ctx.delayed = {}
		for _, entry in pending do
			task.spawn(entry.callback)
		end
		Support.settle()
	end

	function ctx.data(player)
		return ctx.DataService.Get(player)
	end

	function ctx.advance(seconds)
		sandbox:advance(seconds)
	end

	-- Envia uma acao pelo RemoteEvent como o cliente faria; devolve o requestId.
	function ctx.send(player, action, payload)
		ctx.nextRequest += 1
		local requestId = `req-{player.UserId}-{ctx.nextRequest}`
		ctx.remote("ActionRequest").OnServerEvent:Fire(player, action, requestId, payload)
		return requestId
	end

	function ctx.resultOf(requestId)
		for _, entry in ctx.remote("ActionResult").fired do
			if entry.args[1].requestId == requestId then
				return entry.args[1]
			end
		end
		return nil
	end

	-- Envia e espera o ActionResult (nil se nao chegou).
	function ctx.request(player, action, payload)
		local requestId = ctx.send(player, action, payload)
		for _ = 1, 200 do
			local result = ctx.resultOf(requestId)
			if result then
				return result
			end
			task.wait()
		end
		return nil
	end

	-- Eventos GameEvent enviados a um jogador, em ordem.
	function ctx.events(player, kind)
		local found = {}
		for _, entry in ctx.remote("GameEvent").fired do
			local event = entry.args[1]
			if entry.player == player and (kind == nil or event.kind == kind) then
				table.insert(found, event)
			end
		end
		return found
	end

	-- Registro salvo no DataStore falso.
	function ctx.stored(userId)
		local store = sandbox.fakes.DataStoreService:GetDataStore("PlayerData_v1")
		return store:GetAsync(`Player_{userId}`)
	end

	-- Pede o snapshot (o cliente faz isso ao iniciar).
	function ctx.snapshot(player)
		return ctx.request(player, ctx.Actions.RequestSnapshot, {})
	end

	return ctx
end

return Support
