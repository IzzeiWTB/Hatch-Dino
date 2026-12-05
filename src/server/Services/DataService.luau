--!strict
-- Copia em memoria do save de cada jogador: carga com lock de sessao, autosave, salvamento na saida e
-- no BindToClose, e replicacao do estado publico (StateSnapshot / StatePatch).
-- Contrato: docs/ARCHITECTURE.md secoes 5 e 7. Dono: gameplay.
--
-- Regras principais:
--   * Se a carga falha, o jogador sai com uma mensagem e NADA e gravado (nunca cria perfil por cima).
--   * O autosave tambem roda sem mudancas: ele renova o lock e o lastSeenAt.
--   * Servico que muda dados chama MarkDirty(player, chave) para o cliente receber o patch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local DataStoreAdapter = require(script.Parent.Parent.Data.DataStoreAdapter)
local Migrations = require(script.Parent.Parent.Data.Migrations)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local Remotes = require(script.Parent.Parent.Net.Remotes)

type Session = {
	player: Player,
	key: string,
	state: "loading" | "active" | "leaving" | "closed",
	data: Types.PlayerData?,
	version: number,
	patchKeys: { [string]: boolean },
	patchScheduled: boolean,
	nextSaveAt: number,
	saving: boolean,
	-- RequestSave: quando foi a ultima escrita pedida e se ha pedido esperando o fim do intervalo.
	lastRequestedSaveAt: number?,
	saveRequested: boolean,
	saveScheduled: boolean,
	-- Quantos saves desta sessao estao em andamento (saida, autosave, SaveNow).
	inflight: number,
	lockLost: boolean,
}

export type LoadInfo = { isNew: boolean, previousSeenAt: number }

local DataService = {}
DataService.Name = "DataService"

-- Disparado depois que o save do jogador esta em memoria e pronto para uso.
DataService.PlayerLoaded = Signal.new()
-- Disparado quando o jogador comecou a sair, antes do salvamento final.
DataService.PlayerLeaving = Signal.new()
-- Disparado depois de cada StateSnapshot enviado ao cliente (o cliente ja esta pronto para eventos).
DataService.SnapshotSent = Signal.new()

local DATASTORE_NAME = "PlayerData_v1"

local config = {
	autosaveInterval = 180,
	autosaveTick = 5,
	lockedRetries = 5,
	lockedRetryDelay = 3,
	patchInterval = 0.2,
	closeWaitSteps = 250,
	closeWaitStep = 0.1,
	-- Quanto o save final espera a acao em andamento do jogador (segundos).
	idleWaitTimeout = 30,
	-- Injetaveis para teste.
	wait = task.wait,
	delay = task.delay,
	now = os.time,
}

local sessions: { [Player]: Session } = {}
local adapter: DataStoreAdapter.Adapter? = nil
local random = Random.new()
local remotes: { [string]: RemoteEvent } = {}

-- Apenas para teste: troca os valores de `config` antes de Start.
function DataService.Configure(overrides: { [string]: any })
	for name, value in overrides do
		(config :: any)[name] = value
	end
	adapter = nil
end

local function getAdapter(): DataStoreAdapter.Adapter
	if adapter == nil then
		local jobId = game.JobId
		local found, store = pcall(function()
			return DataStoreService:GetDataStore(DATASTORE_NAME)
		end)
		local maxAttempts = nil
		if not found then
			if RunService:IsStudio() then
				warn(
					"DataService: DataStore is unavailable in Studio (publish the place and enable API access). Using in-memory storage: progress will NOT persist."
				)
				store = DataStoreAdapter.NewMemoryStore()
			else
				warn(`DataService: DataStore is unavailable: {tostring(store)}`)
				store = {
					UpdateAsync = function()
						error("DataStore is unavailable", 0)
					end,
				}
				maxAttempts = 1
			end
		end
		adapter = DataStoreAdapter.new({
			store = store,
			maxAttempts = maxAttempts,
			jobId = if jobId ~= "" then jobId else Guid.new(),
			now = config.now,
			wait = config.wait,
			studioMemoryFallback = RunService:IsStudio(),
		})
	end
	return adapter :: DataStoreAdapter.Adapter
end

local function keyFor(player: Player): string
	return `Player_{player.UserId}`
end

local isPublicKey: { [string]: boolean } = {}
for _, key in PlayerData.PUBLIC_KEYS do
	isPublicKey[key] = true
end

-- API ------------------------------------------------------------------------------------------------

function DataService.Get(player: Player): Types.PlayerData?
	local session = sessions[player]
	if session and session.state == "active" then
		return session.data
	end
	return nil
end

local function sendPatch(session: Session)
	session.patchScheduled = false
	if session.state ~= "active" or session.data == nil or next(session.patchKeys) == nil then
		return
	end
	local patch: { [string]: any } = {}
	for key in session.patchKeys do
		patch[key] = PlayerData.deepCopy((session.data :: any)[key])
	end
	session.patchKeys = {}
	session.version += 1
	local remote = remotes[RemoteNames.StatePatch]
	if remote then
		remote:FireClient(
			session.player,
			{ version = session.version, serverNow = workspace:GetServerTimeNow(), patch = patch }
		)
	end
end

-- Horario do servidor em segundos (injetavel em teste). Todo servico usa este relogio.
function DataService.Now(): number
	return config.now()
end

-- Marca uma chave de PlayerData como alterada. Chaves publicas viram um StatePatch agrupado.
function DataService.MarkDirty(player: Player, key: string)
	local session = sessions[player]
	if session == nil or session.state ~= "active" then
		return
	end
	if isPublicKey[key] then
		session.patchKeys[key] = true
		if not session.patchScheduled then
			session.patchScheduled = true
			config.delay(config.patchInterval, function()
				sendPatch(session)
			end)
		end
	end
end

-- Envia agora os patches pendentes (usado por teste e antes de eventos importantes).
function DataService.FlushPatches(player: Player)
	local session = sessions[player]
	if session then
		sendPatch(session)
	end
end

local function sendSnapshot(session: Session)
	if session.state ~= "active" or session.data == nil then
		return
	end
	session.patchKeys = {}
	session.version += 1
	local remote = remotes[RemoteNames.StateSnapshot]
	if remote then
		remote:FireClient(session.player, {
			version = session.version,
			serverNow = workspace:GetServerTimeNow(),
			state = PlayerData.toPublic(session.data),
		})
	end
	DataService.SnapshotSent:Fire(session.player)
end

local function kick(player: Player, message: string)
	local ok = pcall(function()
		player:Kick(message)
	end)
	if not ok then
		warn("DataService: could not kick player")
	end
end

-- Grava o save. Com `release` solta o lock junto. Nunca lanca erro.
local function persist(session: Session, release: boolean): boolean
	local data = session.data
	if data == nil or session.lockLost then
		return false
	end
	local now = config.now()
	data.meta.lastSavedAt = now
	data.meta.lastSeenAt = now
	session.inflight += 1
	local called, result = pcall(function()
		return getAdapter():Save(session.key, data, release)
	end)
	session.inflight -= 1
	if not called then
		warn(`DataService: save raised for {session.key}: {tostring(result)}`)
		return false
	end
	if result.ok then
		return true
	end
	warn(`DataService: save failed for {session.key}: {tostring(result.reason)}`)
	if result.reason == "lost_lock" or result.reason == "newer_schema" then
		-- Outro servidor e o dono do perfil: parar de gravar e tirar o jogador daqui.
		session.lockLost = true
		if session.state == "active" then
			kick(session.player, Strings.Kick.LostLock)
		end
	end
	return false
end

-- Salva agora, mantendo o lock. Use em pontos criticos (eclosao, compra de ninho, fim de batalha).
function DataService.SaveNow(player: Player): boolean
	local session = sessions[player]
	if session == nil or session.state ~= "active" then
		return false
	end
	return persist(session, false)
end

-- Pede um save sem ceder e sem estourar o orcamento do DataStore: no maximo uma escrita por jogador a
-- cada Economy.SaveRequestInterval. Pedidos dentro do intervalo viram um so, gravado ao fim dele.
-- Nada roda depois da saida: o save final (e o BindToClose) cuidam do resto.
local function runRequestedSave(session: Session)
	session.saveScheduled = false
	if session.state ~= "active" or not session.saveRequested then
		return
	end
	session.saveRequested = false
	session.lastRequestedSaveAt = config.now()
	task.spawn(persist, session, false)
end

function DataService.RequestSave(player: Player)
	local session = sessions[player]
	if session == nil or session.state ~= "active" then
		return
	end
	session.saveRequested = true
	if session.saveScheduled then
		return
	end
	local last = session.lastRequestedSaveAt
	local wait = if last == nil then 0 else Economy.SaveRequestInterval - (config.now() - last)
	if wait <= 0 then
		runRequestedSave(session)
		return
	end
	session.saveScheduled = true
	config.delay(wait, function()
		runRequestedSave(session)
	end)
end

-- Carga -----------------------------------------------------------------------------------------------

local function refuse(session: Session, message: string, reason: string)
	warn(`DataService: refusing {session.key}: {reason}`)
	getAdapter():Release(session.key)
	session.state = "closed"
	sessions[session.player] = nil
	kick(session.player, message)
end

local function loadPlayer(player: Player)
	local session: Session = {
		player = player,
		key = keyFor(player),
		state = "loading",
		data = nil,
		version = 0,
		patchKeys = {},
		patchScheduled = false,
		nextSaveAt = 0,
		saving = false,
		lastRequestedSaveAt = nil,
		saveRequested = false,
		saveScheduled = false,
		inflight = 0,
		lockLost = false,
	}
	sessions[player] = session

	local result = getAdapter():Load(session.key)
	local attempts = 0
	while result.status == "locked" and attempts < config.lockedRetries and session.state == "loading" do
		attempts += 1
		config.wait(config.lockedRetryDelay)
		result = getAdapter():Load(session.key)
	end

	if session.state ~= "loading" then
		-- O jogador saiu durante a carga: devolve o lock sem alterar nada.
		if result.status == "ok" or result.status == "new" then
			getAdapter():Release(session.key)
		end
		sessions[player] = nil
		return
	end

	if result.status == "locked" then
		sessions[player] = nil
		session.state = "closed"
		kick(player, Strings.Kick.Locked)
		return
	elseif result.status == "error" then
		-- Nao grava nada. O lock, se foi tomado, expira sozinho.
		warn(`DataService: load failed for {session.key}: {tostring(result.reason)}`)
		sessions[player] = nil
		session.state = "closed"
		kick(player, Strings.Kick.LoadFailed)
		return
	end

	local now = config.now()
	local data: Types.PlayerData
	local isNew = result.status == "new"
	if isNew then
		data = PlayerData.new(now, Guid.new)
	else
		-- Migrar, completar e validar pode estourar erro com um save adulterado: sem o
		-- pcall, a thread do carregador morre e o jogador fica preso em "loading".
		local loaded = false
		local ok, loadError = pcall(function(): boolean
			local migrated = Migrations.run(result.data)
			if not migrated.ok then
				refuse(session, Strings.Kick.Refused, migrated.reason)
				return false
			end
			local reconciled = PlayerData.reconcile(migrated.data, now)
			local valid, reason = PlayerData.validate(reconciled)
			if not valid then
				refuse(session, Strings.Kick.Refused, reason or "invalid")
				return false
			end
			data = reconciled
			loaded = true
			return true
		end)
		if not ok then
			warn(`DataService: load failed for {session.key}: {tostring(loadError)}`)
			refuse(session, Strings.Kick.Refused, "invalid")
			return
		end
		if not loaded then
			return
		end
	end

	local previousSeenAt = data.meta.lastSeenAt
	session.data = data
	session.state = "active"
	session.nextSaveAt = now + config.autosaveInterval * (0.5 + 0.5 * random:NextNumber())
	DataService.PlayerLoaded:Fire(player, data, { isNew = isNew, previousSeenAt = previousSeenAt })
end

local function removePlayer(player: Player)
	local session = sessions[player]
	if session == nil then
		return
	end
	ActionRouter.PlayerRemoving(player)
	if session.state == "loading" then
		session.state = "leaving"
		return
	end
	if session.state ~= "active" then
		return
	end
	session.state = "leaving"
	DataService.PlayerLeaving:Fire(player, session.data)
	-- Uma acao que cedeu (ex.: SaveNow dentro do handler) ainda segura `data`; o save final espera.
	if not ActionRouter.WaitIdle(player, config.idleWaitTimeout) then
		warn(`DataService: action still running for {session.key}, saving anyway`)
	end
	persist(session, true)
	session.state = "closed"
	sessions[player] = nil
end

-- Autosave --------------------------------------------------------------------------------------------

-- Salva quem esta no horario. Chamado pelo laco de Start; publico para teste.
function DataService.Autosave()
	local now = config.now()
	for _, session in sessions do
		if session.state == "active" and now >= session.nextSaveAt and not session.saving then
			session.nextSaveAt = now + config.autosaveInterval
			session.saving = true
			task.spawn(function()
				persist(session, false)
				session.saving = false
			end)
		end
	end
end

-- Salva todos e libera os locks. Usado pelo BindToClose; publico para teste.
function DataService.SaveAllAndRelease()
	-- Espera TODO save em andamento, inclusive o de quem acabou de sair (state "leaving"): o ultimo
	-- jogador saindo e o Roblox fechando o servidor e o caso mais comum.
	local tracked: { Session } = {}
	for _, session in sessions do
		if session.data ~= nil and session.state ~= "closed" then
			table.insert(tracked, session)
		end
		if session.state == "active" then
			session.state = "leaving"
			task.spawn(function()
				ActionRouter.WaitIdle(session.player, config.idleWaitTimeout)
				persist(session, true)
				session.state = "closed"
			end)
		end
	end

	local function pendingCount(): number
		local count = 0
		for _, session in tracked do
			if session.state ~= "closed" or session.inflight > 0 then
				count += 1
			end
		end
		return count
	end

	for _ = 1, config.closeWaitSteps do
		if pendingCount() == 0 then
			break
		end
		config.wait(config.closeWaitStep)
	end
	local pending = pendingCount()
	if pending > 0 then
		warn(`DataService: {pending} save(s) did not finish before shutdown`)
	end
end

-- Ciclo de vida ---------------------------------------------------------------------------------------

function DataService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)

	ActionRouter.Register(Actions.RequestSnapshot, Schema.object({}), function(player)
		local session = sessions[player]
		if session == nil or session.state ~= "active" then
			return false, ErrorCodes.NOT_LOADED
		end
		sendSnapshot(session)
		return true, ErrorCodes.OK
	end)

	ActionRouter.Register(
		Actions.UpdateSettings,
		Schema.object({
			musicVolume = Schema.optional(Schema.number(0, 1)),
			sfxVolume = Schema.optional(Schema.number(0, 1)),
			fastHatch = Schema.optional(Schema.boolean()),
		}),
		function(player, payload)
			local data = DataService.Get(player)
			if data == nil then
				return false, ErrorCodes.NOT_LOADED
			end
			if payload.musicVolume ~= nil then
				data.settings.musicVolume = payload.musicVolume
			end
			if payload.sfxVolume ~= nil then
				data.settings.sfxVolume = payload.sfxVolume
			end
			if payload.fastHatch ~= nil then
				data.settings.fastHatch = payload.fastHatch
			end
			DataService.MarkDirty(player, "settings")
			return true, ErrorCodes.OK
		end
	)
end

function DataService.Start()
	Players.PlayerRemoving:Connect(removePlayer)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(loadPlayer, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end

	game:BindToClose(DataService.SaveAllAndRelease)

	task.spawn(function()
		while true do
			task.wait(config.autosaveTick)
			DataService.Autosave()
		end
	end)
end

return DataService
