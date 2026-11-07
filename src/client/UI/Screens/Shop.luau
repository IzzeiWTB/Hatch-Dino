--!strict
-- Loja: ovos e Food, comprados com Coins. Precos e itens vem de Config/Shop (a fonte do servidor);
-- o cliente so mostra e envia BuyItem { itemId, qty }. Cosmeticos entram em uma etapa futura.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Food = require(ReplicatedStorage.Shared.Config.Food)
local ShopConfig = require(ReplicatedStorage.Shared.Config.Shop)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local EggOfferList = require(Components.EggOfferList)
local ListRow = require(Components.ListRow)
local ScrollList = require(Components.ScrollList)
local Tabs = require(Components.Tabs)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Selectors = require(Core.Selectors)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	Toast: any, -- Components/Toast
	Odds: any, -- Screens/OddsPopup
}

export type Shop = {
	Instance: TextButton,
	Show: (self: Shop, args: any?) -> (),
	Hide: (self: Shop) -> (),
	Destroy: (self: Shop) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast", "Odds" }
local TAB_EGGS = "Eggs"
local TAB_FOOD = "Food"
-- Quantidades oferecidas por clique. O servidor limita em Config/Shop.MaxQuantity.
local FOOD_QUANTITIES = { 1, 10 }
local BUTTON_HEIGHT = 52

local Shop = {}

function Shop.new(deps: Dependencies): Shop
	Create.checkProps("Shop", deps, VALID_PROPS)
	local store = deps.Store

	local window = Window.new({
		Title = Strings.Screens.Shop,
		Name = "ShopWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local tabs = Tabs.new({
		Tabs = {
			{ Id = TAB_EGGS, Label = Strings.Shop.TabEggs },
			{ Id = TAB_FOOD, Label = Strings.Shop.TabFood },
		},
		Selected = TAB_EGGS,
		Parent = window.Content,
	})

	local eggs = EggOfferList.new({
		Store = store,
		Net = deps.Net,
		Toast = deps.Toast,
		Odds = deps.Odds,
		Parent = tabs:GetContent(TAB_EGGS),
	})

	-- Sem estado do servidor ainda, a loja mostra "carregando" por cima, nunca uma lista que pareca definitiva.
	local loading: Frame = Create.new("Frame", {
		Name = "Loading",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Panel,
		BorderSizePixel = 0,
		ZIndex = 5,
		Visible = store:GetState() == nil,
		Parent = window.Content,
	}, {
		Create.Label({
			Size = UDim2.fromScale(1, 1),
			Text = Strings.Shop.Loading,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.TextMuted,
			ZIndex = 6,
		}),
	})
	local readyConnection = store.Ready:Connect(function()
		loading.Visible = false
	end)

	local foodList = ScrollList.new({ Name = "FoodList", Parent = tabs:GetContent(TAB_FOOD) })
	local foodRows: { ListRow.ListRow } = {}
	local foodButtons: { { button: Button.Button, price: number } } = {}

	local order = 0
	for id, def in Food.Items do
		local item = ShopConfig.Items[id]
		if item and item.kind == "food" then
			order += 1
			local row = ListRow.new({
				Name = id,
				Title = Strings.FoodNames[id] or id,
				Subtitle = string.format(Strings.Shop.FoodBlurb, def.xp),
				ActionsWidth = 250,
				LayoutOrder = order,
				Parent = foodList.Instance,
			})
			table.insert(foodRows, row)
			Create.new("Frame", {
				Name = "FoodIcon",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Colors.Food,
				BorderSizePixel = 0,
				Parent = row.Icon,
			}, {
				Create.Corner(Spacing.Radius.Pill),
				Create.Stroke(Colors.FoodDark, Spacing.Stroke.Normal),
				Create.Label({
					Size = UDim2.fromScale(1, 1),
					Text = "F",
					Font = Typography.Fonts.Display,
					TextSize = Typography.Sizes.Title,
					TextColor3 = Colors.TextOnColor,
				}),
			})
			for position, quantity in FOOD_QUANTITIES do
				local buy: Button.Button
				buy = Button.new({
					Name = `Buy{quantity}`,
					Text = string.format(Strings.Shop.BuyMany, quantity),
					Variant = "primary",
					TextSize = Typography.Sizes.Caption,
					Size = UDim2.fromOffset(120, BUTTON_HEIGHT),
					LayoutOrder = position,
					Parent = row.Actions,
					OnClick = function()
						buy:SetLoading(true)
						deps.Net:Request(Actions.BuyItem, { itemId = id, qty = quantity }, function(result: any)
							buy:SetLoading(false)
							if result.ok then
								deps.Toast:Show(Strings.Shop.Bought, "success", 1.5)
							end
						end)
					end,
				})
				table.insert(foodButtons, { button = buy, price = item.unitPrice * quantity })
			end
		end
	end

	-- Botao desabilitado sem Coins (so exibicao; o servidor valida a compra).
	local function refreshAffordable()
		local coins = Selectors.wallet(store:GetState(), "coins")
		for _, entry in foodButtons do
			entry.button:SetEnabled(coins ~= nil and coins >= entry.price)
		end
	end
	local walletConnection = store:Subscribe("wallet", refreshAffordable)
	refreshAffordable()

	local self = {} :: Shop
	self.Instance = window.Instance

	function self.Show(_, _args: any?)
		loading.Visible = store:GetState() == nil
		refreshAffordable()
		eggs:Refresh()
		window:Show()
	end

	function self.Hide(_)
		window:Hide()
	end

	function self.Destroy(_)
		walletConnection:Disconnect()
		readyConnection:Disconnect()
		for _, entry in foodButtons do
			entry.button:Destroy()
		end
		for _, row in foodRows do
			row:Destroy()
		end
		eggs:Destroy()
		tabs:Destroy()
		window:Destroy()
	end

	return self
end

return Shop
