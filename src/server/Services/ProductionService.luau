--!strict
-- Producao de Coins dos ninhos: coleta e recompensa offline. Dono: gameplay.
-- Nada e somado por tick: acumulo = Production.rate x min(agora - lastCollectedAt, teto).
-- A coleta credita por EconomyService.Add (nao por Grant, para nao encher o historico) e avanca lastCollectedAt na mesma passada, sem yield; repetir a coleta
-- encontra o acumulo zerado. O relogio do servidor e DataService.Now().
-- Contrato: docs/ARCHITECTURE.md secao 7 (Etapa 3) e secao 8.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Production = require(ReplicatedStorage.Shared.Modules.Production)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local Remotes = require(script.Parent.Parent.Net.Remotes)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)

local ProductionService = {}
ProductionService.Name = "ProductionService"

local remotes: { [string]: RemoteEvent } = {}
-- Recompensa offline esperando o primeiro snapshot: o cliente so escuta eventos depois de iniciar.
local pendingReward: { [Player]: { coins: number, seconds: number } } = {}

local function productionLevel(data: Types.PlayerData): number
	return data.upgrades.production or 0
end

local function rateOf(data: Types.PlayerData, nest: Types.NestRecord): number
	if nest.dinoId == nil then
		return 0
	end
	local dino = data.dinos[nest.dinoId]
	if dino == nil then
		return 0
	end
	return Production.rate(dino.speciesId, dino.level, productionLevel(data))
end

-- Coins por segundo do ninho (0 se vazio ou inexistente).
function ProductionService.RateFor(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	return rateOf(data, nest)
end

-- Coins acumulados e ainda nao coletados no ninho.
function ProductionService.Pending(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	return Production.pending(rateOf(data, nest), nest.lastCollectedAt, DataService.Now())
end

-- Paga o acumulo do ninho e reinicia a contagem. Devolve os Coins pagos (0 se nada a pagar).
-- Sem yield: credito e lastCollectedAt entram juntos no mesmo registro.
function ProductionService.Settle(player: Player, nestId: string): number
	local data = DataService.Get(player)
	local nest = if data ~= nil then data.island.nests[nestId] else nil
	if data == nil or nest == nil then
		return 0
	end
	local now = DataService.Now()
	local amount = Production.pending(rateOf(data, nest), nest.lastCollectedAt, now)
	if amount < 1 then
		return 0
	end
	-- Add (nao Grant): coleta e frequente e encheria o historico de grantIds. A protecao contra
	-- pagamento duplo e avancar lastCollectedAt na mesma passada, sem yield.
	if not EconomyService.Add(player, "coins", amount, `collect:{nestId}`) then
		return 0
	end
	nest.lastCollectedAt = now
	DataService.MarkDirty(player, "island")
	return amount
end

-- Paga o acumulo de todos os ninhos. Devolve o total de Coins coletados.
function ProductionService.SettleAll(player: Player): number
	return ProductionService._collectAll(player, false)
end

function ProductionService.CollectAll(player: Player): (boolean, string, { [string]: any }?)
	return ProductionService._collectAll(player, true)
end

-- Shared accumulation logic used by SettleAll (upgrade path) and CollectAll (action path).
-- Returns total coins collected. When `returnResult` is true, returns (ok, code, data) tuple.
local function _collectAll(player: Player, returnResult: boolean): (number, string?, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		if returnResult then
			return 0, ErrorCodes.NOT_LOADED, nil
		end
		return 0
	end
	local now = DataService.Now()
	local total = 0
	local due: { string } = {}
	for _, nestId in Island.NestIds do
		local nest = data.island.nests[nestId]
		if nest ~= nil and nest.unlocked then
			local amount = Production.pending(rateOf(data, nest), nest.lastCollectedAt, now)
			if amount >= 1 then
				total += amount
				table.insert(due, nestId)
			end
		end
	end
	if total < 1 then
		if returnResult then
			return 0, ErrorCodes.NOTHING_TO_COLLECT, nil
		end
		return 0
	end
	if not EconomyService.Add(player, "coins", total, "collect:all") then
		if returnResult then
			return 0, ErrorCodes.NOTHING_TO_COLLECT, nil
		end
		return 0
	end
	for _, nestId in due do
		data.island.nests[nestId].lastCollectedAt = now
	end
	DataService.MarkDirty(player, "island")
	if returnResult then
		return true, ErrorCodes.OK, { coins = total }
	end
	return total
end

function ProductionService.Collect(player: Player, nestId: string): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local nest = data.island.nests[nestId]
	if nest == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	if not nest.unlocked then
		return false, ErrorCodes.NEST_LOCKED, nil
	end
	if nest.dinoId == nil then
		return false, ErrorCodes.NEST_EMPTY, nil
	end
	local paid = ProductionService.Settle(player, nestId)
	if paid < 1 then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	return true, ErrorCodes.OK, { coins = paid }
end

function ProductionService.CollectAll(player: Player): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local now = DataService.Now()
	local total = 0
	local due: { string } = {}
	for _, nestId in Island.NestIds do
		local nest = data.island.nests[nestId]
		if nest ~= nil and nest.unlocked then
			local amount = Production.pending(rateOf(data, nest), nest.lastCollectedAt, now)
			if amount >= 1 then
				total += amount
				table.insert(due, nestId)
			end
		end
	end
	if total < 1 then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	if not EconomyService.Add(player, "coins", total, "collect:all") then
		return false, ErrorCodes.NOTHING_TO_COLLECT, nil
	end
	for _, nestId in due do
		data.island.nests[nestId].lastCollectedAt = now
	end
	DataService.MarkDirty(player, "island")
	return true, ErrorCodes.OK, { coins = total }
end

-- Recompensa da volta. `lastSeenAt` e o meta.lastSeenAt lido na carga. Por ninho com dinossauro paga
-- (1) o que estava acumulado ate a saida, a 100% e com o teto normal, e (2) o periodo fora, a 50% e com
-- teto de horas. Tudo em um Grant `offline:<lastSeenAt>` e a contagem recomeca agora. Devolve
-- { coins, seconds } ou nil. Relogio para tras: o periodo fora rende 0, o acumulado ate a saida
-- continua valendo e lastCollectedAt nunca fica no futuro.
function ProductionService.ApplyOffline(player: Player, lastSeenAt: number): { coins: number, seconds: number }?
	local data = DataService.Get(player)
	if data == nil then
		return nil
	end
	local now = DataService.Now()

	local total = 0
	for _, nest in data.island.nests do
		if nest.unlocked and nest.dinoId ~= nil then
			local rate = rateOf(data, nest)
			total += Production.pending(rate, nest.lastCollectedAt, lastSeenAt)
			total += Production.offline(rate, lastSeenAt, now)
		end
		if nest.dinoId ~= nil or nest.lastCollectedAt > now then
			nest.lastCollectedAt = now
		end
	end
	DataService.MarkDirty(player, "island")
	if total < 1 then
		return nil
	end
	if not EconomyService.Grant(player, `offline:{lastSeenAt}`, { coins = total }) then
		return nil
	end
	return { coins = total, seconds = math.clamp(now - lastSeenAt, 0, Economy.OfflineCapSeconds) }
end

local function sendPendingReward(player: Player)
	local reward = pendingReward[player]
	if reward == nil then
		return
	end
	pendingReward[player] = nil
	local remote = remotes[RemoteNames.GameEvent]
	if remote then
		remote:FireClient(
			player,
			{ kind = "offlineReward", payload = { coins = reward.coins, seconds = reward.seconds } }
		)
	end
end

function ProductionService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)

	ActionRouter.Register(Actions.CollectNest, Schema.object({ nestId = Schema.id() }), function(player, payload)
		return ProductionService.Collect(player, payload.nestId)
	end)
	ActionRouter.Register(Actions.CollectAll, Schema.object({}), function(player)
		return ProductionService.CollectAll(player)
	end)

	DataService.PlayerLoaded:Connect(function(player: Player, _data: any, info: any)
		if info.isNew then
			return
		end
		local reward = ProductionService.ApplyOffline(player, info.previousSeenAt)
		if reward ~= nil then
			pendingReward[player] = reward
		end
	end)
	-- O evento so sai depois do primeiro snapshot: o cliente ja tem estado e ouvintes prontos.
	DataService.SnapshotSent:Connect(sendPendingReward)
	DataService.PlayerLeaving:Connect(function(player: Player)
		pendingReward[player] = nil
	end)
end

return ProductionService
