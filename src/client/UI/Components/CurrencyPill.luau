--!strict
-- Pilula de moeda (Coins, Gems, Food) para o HUD. Mostra "-" enquanto o servidor ainda nao enviou o valor.
-- O numero so e exibido; nunca calculado aqui.

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Colors = require(UI.Theme.Colors)
local Icons = require(UI.Theme.Icons)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local Format = require(Core.Format)
local Tween = require(Core.Tween)

export type Currency = "coins" | "gems" | "food"

export type Props = {
	Currency: Currency,
	Size: UDim2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type CurrencyPill = {
	Instance: Frame,
	SetValue: (self: CurrencyPill, value: number?, animate: boolean?) -> (),
	Destroy: (self: CurrencyPill) -> (),
}

local PILL_COLORS: { [Currency]: { main: Color3, dark: Color3 } } = {
	coins = { main = Colors.Coins, dark = Colors.CoinsDark },
	gems = { main = Colors.Gems, dark = Colors.GemsDark },
	food = { main = Colors.Food, dark = Colors.FoodDark },
}

local ICON_SIZE = 40

local VALID_PROPS = { "Currency", "Size", "LayoutOrder", "Name", "Parent" }

local CurrencyPill = {}

function CurrencyPill.new(props: Props): CurrencyPill
	Create.checkProps("CurrencyPill", props, VALID_PROPS)
	local colors = PILL_COLORS[props.Currency]
	local imageId = Icons.Images[props.Currency] or ""

	local icon: GuiObject
	if imageId ~= "" then
		icon = Create.new("ImageLabel", {
			Name = "Icon",
			Image = imageId,
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			Position = UDim2.new(0, Spacing.Space.XS, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
		})
	else
		icon = Create.new("Frame", {
			Name = "Icon",
			Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
			Position = UDim2.new(0, Spacing.Space.XS, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = colors.main,
			BorderSizePixel = 0,
		}, {
			Create.Corner(Spacing.Radius.Pill),
			Create.Stroke(colors.dark, Spacing.Stroke.Normal),
			Create.Label({
				Size = UDim2.fromScale(1, 1),
				Text = Icons.Placeholders[props.Currency] or "?",
				Font = Typography.Fonts.Display,
				TextSize = Typography.Sizes.Body,
				TextColor3 = Colors.TextOnColor,
			}),
		})
	end

	local value = Create.Label({
		Name = "Value",
		Size = UDim2.new(1, -(ICON_SIZE + Spacing.Space.LG), 1, 0),
		Position = UDim2.fromOffset(ICON_SIZE + Spacing.Space.SM, 0),
		Text = "-",
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextOnColor,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	local root: Frame = Create.new("Frame", {
		Name = props.Name or `{props.Currency}Pill`,
		Size = props.Size or UDim2.fromOffset(140, 44),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = Colors.Track,
		BorderSizePixel = 0,
		Parent = props.Parent,
	}, { Create.Corner(Spacing.Radius.Pill), Create.Stroke(colors.dark, Spacing.Stroke.Normal), icon, value })

	local shown: number? = nil
	local cancelCount: (() -> ())? = nil

	local self = {} :: CurrencyPill
	self.Instance = root

	function self.SetValue(_, newValue: number?, animate: boolean?)
		if cancelCount then
			cancelCount()
			cancelCount = nil
		end
		local previous = shown
		shown = newValue
		if newValue == nil then
			value.Text = "-"
			return
		end
		if animate and previous ~= nil and previous ~= newValue then
			cancelCount = Tween.number(previous, newValue, Spacing.Duration.Slow, function(step: number)
				value.Text = Format.number(step)
			end)
			if newValue > previous then
				Tween.pop(root, 1.06)
			end
		else
			value.Text = Format.number(newValue)
		end
	end

	function self.Destroy(_)
		if cancelCount then
			cancelCount()
		end
		root:Destroy()
	end

	return self
end

return CurrencyPill
