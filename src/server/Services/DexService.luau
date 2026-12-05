--!strict
-- DinoDex: descoberta, avaliacao de recompensas, resgate.
-- Dono: gameplay. Servidor-authoritative: o cliente nunca decide recompensas.
--
-- Fluxo:
--   1. PlayerLoaded -> backfill + avalia recompensas pendentes
--   2. Nova descoberta (eclosao/batalha) -> marca descoberta -> avalia recompensas
--   3. Cliente solicita resgate -> valida -> EconomyService.Grant -> marca resgatada

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local DexConfig = require(ReplicatedStorage.Shared.Config.DexConfig)
local DexEntry = require(ReplicatedStorage.Shared.Modules.DexEntry)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Types = require(ReplicatedStorage.Shared.Types)
local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EggService = require(script.Parent.EggService)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

local DexService = {}
DexService.Name = "DexService"

-- Sinal disparado quando uma especie e descoberta.
-- (player, speciesId)
DexService.Discovery = Signal.new()

-- Descobre uma especie para o jogador. Idempotente: nao duplica.
local function discover(player: Player, speciesId: string): boolean
	local data = DataService.Get(player)
	if data == nil then
		return false
	end
	if data.dex.discovered[speciesId] == true then
		return false
	end
	if Species.ById[speciesId] == nil then
		return false
	end
	data.dex.discovered[speciesId] = true
	DataService.MarkDirty(player, "dex")

	-- Avalia recompensas pendentes.
	local unlocked = DexEntry.evaluateRewards(data.dex.discovered)
	for requirement, _ in unlocked do
		if data.dex.unlocked[requirement] == nil then
			data.dex.unlocked[requirement] = true
		end
	end
	DataService.MarkDirty(player, "dex")
	DexService.Discovery:Fire(player, speciesId)
	return true
end

-- Garante que todas as recompensas atendidas estao marcadas como unlocked.
-- Chamado no carregamento dos dados para backfill correto.
local function syncUnlocked(player: Player): boolean
	local data = DataService.Get(player)
	if data == nil then
		return false
	end
	local unlocked = DexEntry.evaluateRewards(data.dex.discovered)
	local changed = false
	for requirement, _ in unlocked do
		if data.dex.unlocked[requirement] == nil then
			data.dex.unlocked[requirement] = true
			changed = true
		end
	end
	if changed then
		DataService.MarkDirty(player, "dex")
	end
	return true
end

-- Resgata uma recompensa. So funciona se o requisito foi atendido e ainda nao foi resgatada.
function DexService.Claim(player: Player, requirement: string): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	-- Valida que a recompensa existe no catalogo.
	local def = DexConfig.RequirementById[requirement]
	if def == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	-- Valida que foi desbloqueada.
	if data.dex.unlocked[requirement] ~= true then
		return false, ErrorCodes.REWARD_NOT_UNLOCKED
	end
	-- Valida que ainda nao foi resgatada.
	if data.dex.rewardsClaimed[requirement] == true then
		return false, ErrorCodes.REWARD_ALREADY_CLAIMED
	end
	-- Valida que o requisito ainda e atendido (seguranca extra).
	if not DexEntry.requirementMet(requirement, data.dex.discovered) then
		return false, ErrorCodes.REWARD_REQUIREMENT_NOT_MET
	end
	-- Concede a recompensa via EconomyService (idempotente por grantId).
	local grantId = `dex:{requirement}`
	local rewards: Types.Rewards
	if def.kind == "coins" then
		rewards = { coins = def.amount }
	elseif def.kind == "gems" then
		rewards = { gems = def.amount }
	else
		rewards = { food = def.amount }
	end
	local ok = EconomyService.Grant(player, grantId, rewards)
	if not ok then
		return false, ErrorCodes.INTERNAL_ERROR
	end
	-- Marca como resgatada.
	data.dex.rewardsClaimed[requirement] = true
	DataService.MarkDirty(player, "dex")
	return true, ErrorCodes.OK
end

-- Publica o estado DinoDex para o cliente.
function DexService.State(player: Player): Types.DexState?
	local data = DataService.Get(player)
	if data == nil then
		return nil
	end
	return {
		discovered = table.clone(data.dex.discovered),
		unlocked = table.clone(data.dex.unlocked),
		rewardsClaimed = table.clone(data.dex.rewardsClaimed),
	}
end

-- Alias publico.
DexService.PublicState = DexService.State

function DexService.Init()
	-- Backfill + avalia recompensas quando os dados do jogador sao carregados.
	DataService.PlayerLoaded:Connect(function(player: Player, _data: Types.PlayerData, _loadInfo: any)
		syncUnlocked(player)
	end)

	-- Escuta eclosao de ovos para novas descobertas.
	EggService.Hatched:Connect(function(player: Player, speciesId: string)
		discover(player, speciesId)
	end)

	-- Escuta fim de batalha para novas descobertas.
	-- BattleService pode nao estar disponivel em todos os contextos de teste.
	local ok, BattleService = pcall(function()
		return require(script.Parent.BattleService)
	end)
	if ok and BattleService ~= nil then
		BattleService.Ended:Connect(function(player: Player, result: any)
			if result ~= nil and result.defeatedEnemies ~= nil then
				DexService.FromBattle(player, result.defeatedEnemies)
			end
		end)
	end

	-- Acoes do cliente.
	ActionRouter.Register(Actions.GetDexState, Schema.object({}), function(player: Player, _payload: any)
		local state = DexService.State(player)
		if state == nil then
			return false, ErrorCodes.NOT_LOADED, { discovered = {}, unlocked = {}, rewardsClaimed = {} }
		end
		return true, ErrorCodes.OK, state
	end)
	ActionRouter.Register(
		Actions.ClaimDexReward,
		Schema.object({ requirement = Schema.string() }),
		function(player: Player, payload: any)
			local claimOk, claimCode = DexService.Claim(player, payload.requirement)
			return claimOk, claimCode
		end
	)
end

-- Metodos publicos para integracao com outros servicos.
function DexService.DiscoverSpecies(player: Player, speciesId: string): boolean
	return discover(player, speciesId)
end

function DexService.FromBattle(player: Player, defeatedEnemies: { { speciesId: string, level: number } })
	if defeatedEnemies == nil then
		return
	end
	for _, enemy in defeatedEnemies do
		if enemy.speciesId ~= nil then
			discover(player, enemy.speciesId)
		end
	end
end

function DexService.FromHatch(player: Player, speciesId: string)
	if speciesId ~= nil then
		discover(player, speciesId)
	end
end

return DexService
