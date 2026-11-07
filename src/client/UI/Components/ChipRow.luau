--!strict
-- Fileira de chips para filtros: um chip por opcao, um selecionado por vez. Rola na horizontal em telas estreitas.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)

export type Option = { Id: string, Label: string }

export type Props = {
	Options: { Option },
	Selected: string?,
	OnChanged: ((id: string) -> ())?,
	Size: UDim2?,
	Position: UDim2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type ChipRow = {
	Instance: ScrollingFrame,
	SetSelected: (self: ChipRow, id: string) -> (),
	GetSelected: (self: ChipRow) -> string?,
	Destroy: (self: ChipRow) -> (),
}

local CHIP_HEIGHT = 44

local VALID_PROPS = { "Options", "Selected", "OnChanged", "Size", "Position", "LayoutOrder", "Name", "Parent" }

local ChipRow = {}

ChipRow.HEIGHT = CHIP_HEIGHT

function ChipRow.new(props: Props): ChipRow
	Create.checkProps("ChipRow", props, VALID_PROPS)
	local selected: string? = nil
	local chips: { [string]: TextButton } = {}
	local connections: { RBXScriptConnection } = {}

	local root: ScrollingFrame = Create.new("ScrollingFrame", {
		Name = props.Name or "ChipRow",
		Size = props.Size or UDim2.new(1, 0, 0, CHIP_HEIGHT),
		Position = props.Position or UDim2.new(),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 0,
		Parent = props.Parent,
	}, { Create.List(true, Spacing.Space.SM) })

	local function paint(id: string)
		local on = id == selected
		local chip = chips[id]
		chip.BackgroundColor3 = if on then Colors.Primary else Colors.PanelAlt
		chip.TextColor3 = if on then Colors.TextOnColor else Colors.Text
	end

	local function choose(id: string)
		local existing: TextButton? = chips[id]
		if existing == nil or selected == id then
			return
		end
		local previous = selected
		selected = id
		if previous then
			paint(previous)
		end
		paint(id)
	end

	for index, option in props.Options do
		local chip: TextButton = Create.new("TextButton", {
			Name = option.Id,
			Text = option.Label,
			AutoButtonColor = false,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Caption,
			BackgroundColor3 = Colors.PanelAlt,
			TextColor3 = Colors.Text,
			BorderSizePixel = 0,
			Size = UDim2.fromOffset(0, CHIP_HEIGHT),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = index,
			Parent = root,
		}, {
			Create.Corner(Spacing.Radius.Pill),
			Create.Stroke(Colors.PanelStroke, Spacing.Stroke.Thin),
			Create.new(
				"UIPadding",
				{ PaddingLeft = UDim.new(0, Spacing.Space.LG), PaddingRight = UDim.new(0, Spacing.Space.LG) }
			),
		})
		chips[option.Id] = chip
		table.insert(
			connections,
			chip.Activated:Connect(function()
				if selected ~= option.Id then
					choose(option.Id)
					if props.OnChanged then
						props.OnChanged(option.Id)
					end
				end
			end)
		)
	end

	local first = props.Selected or (props.Options[1] and props.Options[1].Id)
	if first then
		choose(first)
	end

	local self = {} :: ChipRow
	self.Instance = root

	function self.SetSelected(_, id: string)
		choose(id)
	end

	function self.GetSelected(_)
		return selected
	end

	function self.Destroy(_)
		for _, connection in connections do
			connection:Disconnect()
		end
		root:Destroy()
	end

	return self
end

return ChipRow
