--!strict
-- Melhorias compradas com Coins. Valores provisorios. Dono: gameplay.

export type UpgradeDef = {
	id: string,
	maxLevel: number,
	baseCost: number,
	costMultiplier: number,
	-- Efeito por nivel (0,10 = +10%).
	effectPerLevel: number,
}

local upgrades: { [string]: UpgradeDef } = {
	production = {
		id = "production",
		maxLevel = 20,
		baseCost = 250,
		costMultiplier = 1.6,
		effectPerLevel = 0.10,
	},
	incubator = {
		id = "incubator",
		maxLevel = 2,
		baseCost = 300,
		costMultiplier = 2.0,
		effectPerLevel = 0,
	},
}

local Upgrades = {
	ById = upgrades,
}

-- Custo para ir do nivel atual para o proximo; nil se ja esta no maximo ou o id nao existe.
function Upgrades.costForNext(upgradeId: string, currentLevel: number): number?
	local def = upgrades[upgradeId]
	if def == nil or currentLevel < 0 or currentLevel >= def.maxLevel then
		return nil
	end
	return math.floor(def.baseCost * def.costMultiplier ^ currentLevel + 0.5)
end

-- Lista de ids em ordem de exibicao.
function Upgrades.List(): { string }
	return { "production", "incubator" }
end

return table.freeze(Upgrades)
