--!strict
-- Lista rolavel em coluna ou grade. Os filhos sao adicionados direto em `Instance`; a altura do canvas
-- cresce sozinha (AutomaticCanvasSize). Em grade, CellSize e CellPadding vem das Props.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Create = require(script.Parent.Create)

export type Props = {
	Grid: boolean?,
	CellSize: UDim2?,
	CellPadding: number?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type ScrollList = {
	Instance: ScrollingFrame,
	Clear: (self: ScrollList) -> (),
}

local VALID_PROPS =
	{ "Grid", "CellSize", "CellPadding", "Size", "Position", "AnchorPoint", "LayoutOrder", "Name", "Parent" }

local ScrollList = {}

function ScrollList.new(props: Props): ScrollList
	Create.checkProps("ScrollList", props, VALID_PROPS)
	local padding = props.CellPadding or Spacing.Space.SM

	local layout: Instance
	if props.Grid then
		layout = Create.new("UIGridLayout", {
			CellSize = props.CellSize or UDim2.fromOffset(160, 200),
			CellPadding = UDim2.fromOffset(padding, padding),
			SortOrder = Enum.SortOrder.LayoutOrder,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
		})
	else
		layout = Create.List(false, padding)
	end

	local root: ScrollingFrame = Create.new("ScrollingFrame", {
		Name = props.Name or "ScrollList",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Colors.PanelStroke,
		Parent = props.Parent,
	}, { layout, Create.Padding(Spacing.Space.XS) })

	local self = {} :: ScrollList
	self.Instance = root

	function self.Clear(_)
		for _, child in root:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	return self
end

return ScrollList
