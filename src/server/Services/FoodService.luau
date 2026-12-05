--!strict
-- Alimenta dinossauros com Food. Dono: gameplay.
--   * Valida tudo (dino, comida, batalha, max nivel, saldo) antes de consumir.
--   * Consome exatamente o Food gasto: se o dino atinge max nivel antes, para de consumir.
--   * RequestSave apos alimentar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Food = require(ReplicatedStorage.Shared.Config.Food)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)
local DinoService = require(script.Parent.DinoService)
local EconomyService = require(script.Parent.EconomyService)

local FoodService = {}
FoodService.Name = "FoodService"

-- BattleService informa se o jogador esta em batalha.
local battleGate: ((player: Player) -> boolean) | nil = nil
function FoodService.SetBattleGate(gate: ((player: Player) -> boolean) | nil)
	battleGate = gate
end

local function getFoodDef(foodId: string): (Types.FoodItem?, string)
	local def = Food.Items[foodId]
	if def == nil then
		return nil, ErrorCodes.NOT_FOUND
	end
	return def :: Types.FoodItem, ErrorCodes.OK
end

-- Alimenta um dinossauro com `quantity` unidades de `foodId`.
-- Devolve (ok, code, data?) onde data = { fed, level, xp, levelsGained } ou nil.
-- `fed` e o Food realmente consumido (pode ser menor que `quantity` se atingir max nivel).
function FoodService.FeedDino(
	player: Player,
	dinoId: string,
	foodId: string,
	quantity: number
): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end

	local dino = data.dinos[dinoId]
	if dino == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end

	local foodDef, code = getFoodDef(foodId)
	if foodDef == nil then
		return false, code, nil
	end

	if quantity < 1 or quantity > Food.MaxFeedQuantity or quantity % 1 ~= 0 then
		return false, ErrorCodes.INVALID_PAYLOAD, nil
	end

	if battleGate ~= nil and battleGate(player) then
		return false, ErrorCodes.IN_BATTLE, nil
	end

	if data.wallet.food < quantity then
		return false, ErrorCodes.INSUFFICIENT_FOOD, nil
	end

	-- Aplica Food uma unidade por vez, parando no max nivel.
	local totalXp = 0
	local levelsGained = 0
	local consumed = 0
	if dino.level < Economy.MaxLevel then
		for _ = 1, quantity do
			if dino.level >= Economy.MaxLevel then
				break
			end
			totalXp += foodDef.xp
			local gained = DinoService.AddXp(player, dinoId, foodDef.xp)
			levelsGained += gained
			consumed += 1
		end
	end

	if consumed < 1 then
		return false, ErrorCodes.MAX_LEVEL, nil
	end

	-- Consome Food via EconomyService (faz Changed:Fire e marca dirty).
	local ok = EconomyService.Spend(player, "food", consumed, "feed")
	if not ok then
		return false, ErrorCodes.INSUFFICIENT_FOOD, nil
	end
	DataService.MarkDirty(player, "dinos")
	DataService.RequestSave(player)

	return true,
		ErrorCodes.OK,
		{
			fed = consumed,
			level = dino.level,
			xp = dino.xp,
			levelsGained = levelsGained,
		}
end

function FoodService.Init()
	ActionRouter.Register(
		Actions.FeedDino,
		Schema.object({
			dinoId = Schema.id(),
			foodId = Schema.id(),
			quantity = Schema.integer(1, Food.MaxFeedQuantity),
		}),
		function(player, payload)
			local ok, code, result = FoodService.FeedDino(player, payload.dinoId, payload.foodId, payload.quantity)
			return ok, code, result
		end
	)
end

return FoodService
