--!strict
-- Linha de lista: area de icone a esquerda, titulo e subtitulo, botoes de acao a direita.
-- Icon e Actions sao Frames vazios para quem usa a linha preencher.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)

export type Props = {
	Title: string,
	Subtitle: string?,
	AccentColor: Color3?,
	-- Largura reservada para os botoes, em pixels de design.
	ActionsWidth: number?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type ListRow = {
	Instance: Frame,
	Icon: Frame,
	Actions: Frame,
	SetTitle: (self: ListRow, text: string) -> (),
	SetSubtitle: (self: ListRow, text: string) -> (),
	Destroy: (self: ListRow) -> (),
}

local ROW_HEIGHT = 88
local ICON_SIZE = 72

local VALID_PROPS = { "Title", "Subtitle", "AccentColor", "ActionsWidth", "LayoutOrder", "Name", "Parent" }

local ListRow = {}

ListRow.HEIGHT = ROW_HEIGHT

function ListRow.new(props: Props): ListRow
	Create.checkProps("ListRow", props, VALID_PROPS)
	local actionsWidth = props.ActionsWidth or 190
	local textLeft = Spacing.Space.SM + ICON_SIZE + Spacing.Space.MD

	local icon: Frame = Create.new("Frame", {
		Name = "Icon",
		Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE),
		Position = UDim2.new(0, Spacing.Space.SM, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	local title = Create.Label({
		Name = "Title",
		Size = UDim2.new(1, -(textLeft + actionsWidth + Spacing.Space.LG), 0, 32),
		Position = UDim2.new(0, textLeft, 0.5, -34),
		Text = props.Title,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local subtitle = Create.Label({
		Name = "Subtitle",
		Size = UDim2.new(1, -(textLeft + actionsWidth + Spacing.Space.LG), 0, 28),
		Position = UDim2.new(0, textLeft, 0.5, 0),
		Text = props.Subtitle or "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	local actions: Frame = Create.new("Frame", {
		Name = "Actions",
		Size = UDim2.fromOffset(actionsWidth, Spacing.TouchMin),
		Position = UDim2.new(1, -Spacing.Space.SM, 0.5, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, {
		Create.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Spacing.Space.SM),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local root: Frame = Create.new("Frame", {
		Name = props.Name or "ListRow",
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = Colors.PanelAlt,
		BorderSizePixel = 0,
		Parent = props.Parent,
	}, {
		Create.Corner(Spacing.Radius.MD),
		Create.Stroke(props.AccentColor or Colors.PanelStroke, Spacing.Stroke.Normal),
		icon,
		title,
		subtitle,
		actions,
	})

	local self = {} :: ListRow
	self.Instance = root
	self.Icon = icon
	self.Actions = actions

	function self.SetTitle(_, text: string)
		title.Text = text
	end

	function self.SetSubtitle(_, text: string)
		subtitle.Text = text
	end

	function self.Destroy(_)
		root:Destroy()
	end

	return self
end

return ListRow
