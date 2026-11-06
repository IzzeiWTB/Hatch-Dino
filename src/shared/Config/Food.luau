--!strict
-- Alimentos. Comecamos com um unico alimento basico; a estrutura aceita outros. Dono: gameplay.

export type FoodItem = { id: string, xp: number, coinPrice: number }

local items: { [string]: FoodItem } = {
	basic_food = { id = "basic_food", xp = 10, coinPrice = 5 },
}

return table.freeze({
	Items = items,
	DefaultId = "basic_food",
	-- Maximo de unidades por acao de alimentar.
	MaxFeedQuantity = 99,
})
