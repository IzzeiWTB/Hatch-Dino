--!strict
-- Barra de progresso (XP, fome, tempo de incubacao). O valor exibido vem sempre do servidor.

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local Tween = require(Core.Tween)

export type Props = {
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	FillColor: Color3?,
	Value: number?, -- 0 a 1
	Label: string?,
	Name: string?,
	Parent: Instance?,
}

export type ProgressBar = {
	Instance: Frame,
	SetValue: (self: ProgressBar, fraction: number, animate: boolean?) -> (),
	SetLabel: (self: ProgressBar, text: string) -> (),
	SetColor: (self: ProgressBar, color: Color3) -> (),
}

local VALID_PROPS =
	{ "Size", "Position", "AnchorPoint", "LayoutOrder", "FillColor", "Value", "Label", "Name", "Parent" }

local ProgressBar = {}

function ProgressBar.new(props: Props): ProgressBar
	Create.checkProps("ProgressBar", props, VALID_PROPS)
	local fill: Frame = Create.new("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(math.clamp(props.Value or 0, 0, 1), 1),
		BackgroundColor3 = props.FillColor or Colors.Primary,
		BorderSizePixel = 0,
	}, { Create.Corner(Spacing.Radius.Pill) })

	local label = Create.Label({
		Name = "Label",
		Size = UDim2.fromScale(1, 1),
		Text = props.Label or "",
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextOnColor,
		ZIndex = 2,
	})

	local root: Frame = Create.new("Frame", {
		Name = props.Name or "ProgressBar",
		Size = props.Size or UDim2.fromOffset(240, 28),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = Colors.Track,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = props.Parent,
	}, { Create.Corner(Spacing.Radius.Pill), fill, label })

	local self = {} :: ProgressBar
	self.Instance = root

	function self.SetValue(_, fraction: number, animate: boolean?)
		local size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		if animate then
			Tween.to(fill, { Size = size }, Spacing.Duration.Normal)
		else
			fill.Size = size
		end
	end

	function self.SetLabel(_, text: string)
		label.Text = text
	end

	function self.SetColor(_, color: Color3)
		fill.BackgroundColor3 = color
	end

	return self
end

return ProgressBar
