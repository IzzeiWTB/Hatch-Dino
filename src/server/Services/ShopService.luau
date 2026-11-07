--!strict
-- Loja: ovos e Food por Coins (Config/Shop). Dono: gameplay.
--   * Valida tudo (item, espaco, saldo) antes de mexer; depois debita uma vez e entrega, sem yield.
--   * Gems nao compram nada aqui (docs/ARCHITECTURE.md, regra 9).
--   * RequestSave depois da compra (nao cede).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Shop = require(ReplicatedStorage.Shared.Config.Shop)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EggService = require(script.Parent.EggService)

local ShopService = {}
ShopService.Name = "ShopService"

function ShopService.BuyItem(player: Player, itemId: string, qty: number): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local item = Shop.Items[itemId]
	if item == nil then
		return false, ErrorCodes.NOT_FOR_SALE, nil
	end
	if type(qty) ~= "number" or qty % 1 ~= 0 or qty < 1 or qty > Shop.MaxQuantity then
		return false, ErrorCodes.INVALID_PAYLOAD, nil
	end
	if item.kind == "egg" and EggService.FreeStorage(player) < qty then
		return false, ErrorCodes.INVENTORY_FULL, nil
	end
	local total = item.unitPrice * qty
	if data.wallet.coins < total then
		return false, ErrorCodes.INSUFFICIENT_COINS, nil
	end

	if not EconomyService.Spend(player, "coins", total, `shop:{itemId}`) then
		return false, ErrorCodes.INSUFFICIENT_COINS, nil
	end
	local result: { [string]: any } = { itemId = itemId, qty = qty }
	if item.kind == "egg" then
		local eggIds: { string } = {}
		for _ = 1, qty do
			local egg = EggService.Create(player, item.eggTypeId :: string)
			if egg ~= nil then
				table.insert(eggIds, egg.id)
			end
		end
		result.eggIds = eggIds
	else
		EconomyService.Add(player, "food", qty, `shop:{itemId}`)
	end

	DataService.RequestSave(player)
	return true, ErrorCodes.OK, result
end

function ShopService.Init()
	ActionRouter.Register(
		Actions.BuyItem,
		Schema.object({ itemId = Schema.id(), qty = Schema.integer(1, Shop.MaxQuantity) }),
		function(player, payload)
			return ShopService.BuyItem(player, payload.itemId, payload.qty)
		end
	)
end

return ShopService
