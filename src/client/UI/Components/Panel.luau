--!strict
-- Painel padrao: moldura cor de areia com titulo opcional. Content e a area util abaixo do titulo.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)

export type Props = {
	Title: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type Panel = {
	Instance: Frame,
	Content: Frame,
	SetTitle: (self: Panel, title: string) -> (),
}

local HEADER_HEIGHT = 64

local VALID_PROPS = { "Title", "Size", "Position", "AnchorPoint", "LayoutOrder", "Name", "Parent" }

local Panel = {}

Panel.HEADER_HEIGHT = HEADER_HEIGHT

function Panel.new(props: Props): Panel
	Create.checkProps("Panel", props, VALID_PROPS)
	local hasTitle = props.Title ~= nil

	local title = Create.Label({
		Name = "Title",
		Size = UDim2.new(1, -Spacing.Space.XL * 2, 0, HEADER_HEIGHT),
		Position = UDim2.fromOffset(Spacing.Space.XL, 0),
		Text = props.Title or "",
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Heading,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Visible = hasTitle,
	})
	local divider = Create.new("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, -Spacing.Space.XL * 2, 0, 3),
		Position = UDim2.fromOffset(Spacing.Space.XL, HEADER_HEIGHT - 3),
		BackgroundColor3 = Colors.PanelStroke,
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Visible = hasTitle,
	})
	local top = if hasTitle then HEADER_HEIGHT else 0
	local content = Create.new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 1, -top),
		Position = UDim2.fromOffset(0, top),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { Create.Padding(Spacing.Space.LG) })

	local root: Frame = Create.new("Frame", {
		Name = props.Name or "Panel",
		Size = props.Size or UDim2.fromOffset(400, 300),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = Colors.Panel,
		BorderSizePixel = 0,
		Parent = props.Parent,
	}, {
		Create.Corner(Spacing.Radius.LG),
		Create.Stroke(Colors.PanelStroke, Spacing.Stroke.Thick),
		title,
		divider,
		content,
	})

	local self = {} :: Panel
	self.Instance = root
	self.Content = content

	function self.SetTitle(_, text: string)
		title.Text = text
	end

	return self
end

return Panel
