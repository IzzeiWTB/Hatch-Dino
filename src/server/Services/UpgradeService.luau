--!strict
-- Melhorias: compra de niveis com Coins. Dono: gameplay.
--   * Valida tudo (existe, nao maxed, saldo) antes de mudar.
--   * Para producao: limpa o acumulo dos ninhos antes de subir o nivel.
--   * Para incubadora: atualiza o numero de vagas (sempre crescente).
--   * RequestSave apos a compra.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local ProductionService = require(script.Parent.ProductionService)

local UpgradeService = {}
UpgradeService.Name = "UpgradeService"

-- Sobe um nivel de uma melhoria. Devolve (ok, code, data?) onde data = { upgradeId, newLevel }.
function UpgradeService.BuyUpgrade(player: Player, upgradeId: string): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end

	local def = Upgrades.ById[upgradeId]
	if def == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end

	local currentLevel = data.upgrades[upgradeId] or 0
	if currentLevel >= def.maxLevel then
		return false, ErrorCodes.UPGRADE_MAXED, nil
	end

	local cost = Upgrades.costForNext(upgradeId, currentLevel)
	if cost == nil then
		return false, ErrorCodes.UPGRADE_MAXED, nil
	end

	if data.wallet.coins < cost then
		return false, ErrorCodes.INSUFFICIENT_COINS, nil
	end

	-- Para producao: limpa o acumulo dos ninhos para a taxa nova entrar limpa.
	if upgradeId == "production" then
		ProductionService.SettleAll(player)
	end

	if not EconomyService.Spend(player, "coins", cost, `upgrade:{upgradeId}`) then
		return false, ErrorCodes.INSUFFICIENT_COINS, nil
	end

	local newLevel = currentLevel + 1
	data.upgrades[upgradeId] = newLevel
	DataService.MarkDirty(player, "upgrades")

	-- Para incubadora: atualiza o numero de vagas disponiveis.
	if upgradeId == "incubator" then
		data.island.incubatorSlots = math.min(
			Island.MaxIncubatorSlots,
			Island.StartingIncubatorSlots + newLevel
		)
		DataService.MarkDirty(player, "island")
	end

	DataService.RequestSave(player)
	return true, ErrorCodes.OK, { upgradeId = upgradeId, newLevel = newLevel }
end

function UpgradeService.Init()
	ActionRouter.Register(
		Actions.BuyUpgrade,
		Schema.object({ upgradeId = Schema.id() }),
		function(player, payload)
			local ok, code, result = UpgradeService.BuyUpgrade(player, payload.upgradeId)
			return ok, code, result
		end
	)
end

return UpgradeService
