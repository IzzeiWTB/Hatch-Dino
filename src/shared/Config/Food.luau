--!strict
-- Alimentos (FeedDino.foodId). O recurso e unico, wallet.food; cada tipo define consumo e XP. Dono: gameplay.

export type FoodItem = { id: string, xp: number, foodCost: number, coinPrice: number }

local items: { [string]: FoodItem } = {
	basic = { id = "basic", xp = 10, foodCost = 1, coinPrice = 5 },
}

return table.freeze({
	Items = items,
	DefaultId = "basic",
	-- Maximo de unidades por acao de alimentar.
	MaxFeedQuantity = 99,
})
