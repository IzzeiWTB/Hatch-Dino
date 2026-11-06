--!strict
-- Itens a venda por Coins. Os precos vem de Eggs e Food para ter uma unica fonte. Dono: gameplay.
-- Gems nao compram ovos, Coins nem poder: ficam para cosmeticos e conveniencias (lista vazia por ora).

local Eggs = require(script.Parent.Eggs)
local Food = require(script.Parent.Food)

export type ShopItem = {
	id: string,
	kind: "egg" | "food",
	currency: "coins",
	unitPrice: number,
	eggTypeId: string?,
	foodId: string?,
}

local items: { [string]: ShopItem } = {}
for _, egg in Eggs.List do
	items[egg.id] = { id = egg.id, kind = "egg", currency = "coins", unitPrice = egg.price, eggTypeId = egg.id }
end
for id, food in Food.Items do
	items[id] = { id = id, kind = "food", currency = "coins", unitPrice = food.coinPrice, foodId = id }
end

return table.freeze({
	Items = items,
	MaxQuantity = 99,
	GemItems = {},
})
