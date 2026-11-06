--!strict
-- Curva de XP e aplicacao de XP a um dinossauro. Modulo puro. Dono: gameplay.

local Economy = require(script.Parent.Parent.Config.Economy)

local Xp = {}

-- XP necessario para subir do nivel `level` para o proximo. Nivel invalido devolve 0.
function Xp.forLevel(level: number): number
	if level < 1 or level % 1 ~= 0 then
		return 0
	end
	local n = level
	local curve = Economy.Xp
	return curve.Base + curve.Step * (n - 1) + curve.Curve * (n - 1) * (n - 2) / 2
end

export type Applied = { level: number, xp: number, levelsGained: number, xpUsed: number }

-- Soma `amount` de XP. No nivel maximo o XP nao acumula. `xpUsed` e o que foi de fato absorvido.
function Xp.apply(level: number, xp: number, amount: number): Applied
	local maxLevel = Economy.MaxLevel
	local currentLevel = math.clamp(math.floor(level), 1, maxLevel)
	local currentXp = math.max(0, xp)
	if currentLevel >= maxLevel then
		return { level = currentLevel, xp = 0, levelsGained = 0, xpUsed = 0 }
	end
	if amount <= 0 then
		return { level = currentLevel, xp = currentXp, levelsGained = 0, xpUsed = 0 }
	end

	local remaining = amount
	local gained = 0
	local used = 0
	while remaining > 0 and currentLevel < maxLevel do
		local needed = Xp.forLevel(currentLevel) - currentXp
		if remaining >= needed then
			remaining -= needed
			used += needed
			currentLevel += 1
			currentXp = 0
			gained += 1
		else
			currentXp += remaining
			used += remaining
			remaining = 0
		end
	end
	return { level = currentLevel, xp = currentXp, levelsGained = gained, xpUsed = used }
end

return Xp
