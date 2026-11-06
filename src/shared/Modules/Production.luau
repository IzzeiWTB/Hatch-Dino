--!strict
-- Producao de Coins. Modulo puro: o servidor calcula e credita, o cliente so exibe. Dono: gameplay.

local Economy = require(script.Parent.Parent.Config.Economy)
local Species = require(script.Parent.Parent.Config.Species)
local Upgrades = require(script.Parent.Parent.Config.Upgrades)

local Production = {}

-- Coins por segundo: baseProduction da especie x bonus de nivel x bonus de melhoria.
function Production.rate(speciesId: string, level: number, productionUpgradeLevel: number): number
	local species = Species.ById[speciesId]
	if species == nil then
		return 0
	end
	local clampedLevel = math.clamp(math.floor(level), 1, Economy.MaxLevel)
	local levelFactor = 1 + Economy.LevelProductionBonus * (clampedLevel - 1)
	local def = Upgrades.ById.production
	local upgradeLevel = math.clamp(math.floor(productionUpgradeLevel), 0, def.maxLevel)
	local upgradeFactor = 1 + def.effectPerLevel * upgradeLevel
	return species.baseProduction * levelFactor * upgradeFactor
end

-- Moedas acumuladas e ainda nao coletadas, com teto de acumulo. Relogio para tras conta como zero.
function Production.pending(rate: number, lastCollectedAt: number, now: number): number
	if rate <= 0 then
		return 0
	end
	local elapsed = math.clamp(now - lastCollectedAt, 0, Economy.NestAccumulationSeconds)
	return math.floor(rate * elapsed)
end

-- Recompensa do tempo em que o jogador esteve fora: fracao da taxa, com teto de horas.
function Production.offline(rate: number, lastSeenAt: number, now: number): number
	if rate <= 0 then
		return 0
	end
	local away = math.clamp(now - lastSeenAt, 0, Economy.OfflineCapSeconds)
	return math.floor(rate * Economy.OfflineRate * away)
end

return Production
