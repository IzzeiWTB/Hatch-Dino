--!strict
-- Ovos a venda: uma linha por ovo com icone, preco, tempo de incubacao e botoes Chances e Buy.
-- Preco e chances vem de Config (a mesma fonte do servidor); o cliente so mostra e pede BuyItem.
-- O botao Buy fica desabilitado sem Coins suficientes, mas quem decide a compra e o servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Typography = require(UI.Theme.Typography)
local Button = require(script.Parent.Button)
local Create = require(script.Parent.Create)
local EggIcon = require(script.Parent.EggIcon)
local ListRow = require(script.Parent.ListRow)
local ScrollList = require(script.Parent.ScrollList)
local Format = require(Core.Format)
local Selectors = require(Core.Selectors)

export type Props = {
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Toast: any, -- Components/Toast
	Odds: any, -- Screens/OddsPopup
	Size: UDim2?,
	Position: UDim2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type EggOfferList = {
	Instance: ScrollingFrame,
	Refresh: (self: EggOfferList) -> (),
	Destroy: (self: EggOfferList) -> (),
}

local VALID_PROPS = { "Store", "Net", "Toast", "Odds", "Size", "Position", "LayoutOrder", "Name", "Parent" }
local BUTTON_HEIGHT = 52

local EggOfferList = {}

function EggOfferList.new(props: Props): EggOfferList
	Create.checkProps("EggOfferList", props, VALID_PROPS)
	local store = props.Store

	local list = ScrollList.new({
		Name = props.Name or "EggOfferList",
		Size = props.Size,
		Position = props.Position,
		LayoutOrder = props.LayoutOrder,
		Parent = props.Parent,
	})

	local buyButtons: { [string]: Button.Button } = {}
	local others: { Button.Button } = {}
	local rows: { ListRow.ListRow } = {}

	for index, egg in Eggs.List do
		local name = Strings.EggNames[egg.id] or egg.id
		local row = ListRow.new({
			Name = egg.id,
			Title = name,
			Subtitle = `{string.format(Strings.Common.Price, Format.number(egg.price))} - {string.format(
				Strings.Hatch.IncubationTime,
				Format.duration(egg.incubationSeconds)
			)}`,
			ActionsWidth = 232,
			LayoutOrder = index,
			Parent = list.Instance,
		})
		EggIcon.new({ EggTypeId = egg.id, Size = UDim2.fromScale(1, 1), Parent = row.Icon })

		table.insert(
			others,
			Button.new({
				Name = "Chances",
				Text = Strings.Hatch.Chances,
				Variant = "ghost",
				TextSize = Typography.Sizes.Caption,
				Size = UDim2.fromOffset(112, BUTTON_HEIGHT),
				LayoutOrder = 1,
				Parent = row.Actions,
				OnClick = function()
					props.Odds:Show(egg.id)
				end,
			})
		)
		local buy: Button.Button
		buy = Button.new({
			Name = "Buy",
			Text = Strings.Hatch.Buy,
			Variant = "primary",
			TextSize = Typography.Sizes.Caption,
			Size = UDim2.fromOffset(112, BUTTON_HEIGHT),
			LayoutOrder = 2,
			Parent = row.Actions,
			OnClick = function()
				buy:SetLoading(true)
				props.Net:Request(Actions.BuyItem, { itemId = egg.id, qty = 1 }, function(result: any)
					buy:SetLoading(false)
					if result.ok then
						props.Toast:Show(Strings.Shop.Bought, "success", 1.5)
					end
				end)
			end,
		})
		buyButtons[egg.id] = buy
		table.insert(rows, row)
	end

	local function refresh()
		local coins = Selectors.wallet(store:GetState(), "coins")
		for _, egg in Eggs.List do
			buyButtons[egg.id]:SetEnabled(coins ~= nil and coins >= egg.price)
		end
	end
	local connection = store:Subscribe("wallet", refresh)
	refresh()

	local self = {} :: EggOfferList
	self.Instance = list.Instance

	function self.Refresh(_)
		refresh()
	end

	function self.Destroy(_)
		connection:Disconnect()
		for _, button in buyButtons do
			button:Destroy()
		end
		for _, button in others do
			button:Destroy()
		end
		for _, row in rows do
			row:Destroy()
		end
		list.Instance:Destroy()
	end

	return self
end

return EggOfferList
