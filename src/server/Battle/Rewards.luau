--!strict
-- Calculo de recompensas a partir do resultado do motor. Nao concede nada: gameplay concede via
-- EconomyService.Grant(player, Rewards.grantId(battleId), rewards), que e unico por grantId.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local BattleConfig = require(ReplicatedStorage.Shared.Config.Battle)
local Npcs = require(ReplicatedStorage.Shared.Config.Npcs)
local BattleTypes = require(script.Parent.BattleTypes)

local Rewards = {}

function Rewards.grantId(battleId: string): string
	return `battle:{battleId}`
end

-- playerSide: lado do jogador. npc: definicao do NPC (nil = sem Coins/Food, ex.: PvP futuro ou treino).
function Rewards.compute(outcome: BattleTypes.Outcome, playerSide: BattleTypes.Side, npc: Npcs.Npc?): Types.BattleResult
	local won = outcome.winnerSide == playerSide

	local participants: { string } = {}
	local defeated: { { speciesId: string, level: number } } = {}
	local xp = 0
	for _, unit in outcome.units do
		if unit.side == playerSide then
			if unit.dinoId ~= nil then
				table.insert(participants, unit.dinoId)
			end
		elseif not unit.alive then
			table.insert(defeated, { speciesId = unit.speciesId, level = unit.level })
			xp += BattleConfig.Rewards.XpPerEnemyLevel * unit.level
		end
	end

	if not won then
		xp = math.floor(xp * BattleConfig.Rewards.LossXpFraction)
	end
	xp = math.min(xp, BattleConfig.Rewards.MaxXpPerDino)

	-- So entra dinossauro com XP maior que zero: uma derrota sem inimigo derrotado gera
	-- XP 0, e um mapa com valores 0 e rejeitado na validacao da concessao (tudo ou nada).
	local dinoXp: { [string]: number } = {}
	if xp > 0 then
		for _, dinoId in participants do
			dinoXp[dinoId] = xp
		end
	end

	local coins, food = 0, 0
	if won and npc ~= nil then
		coins, food = npc.rewards.coins, npc.rewards.food
	end

	return {
		battleId = outcome.battleId,
		winnerSide = outcome.winnerSide,
		participantDinoIds = participants,
		defeatedEnemies = defeated,
		rewards = { coins = coins, food = food, dinoXp = dinoXp },
	}
end

return Rewards
