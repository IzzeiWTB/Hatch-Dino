--!strict
-- Abas: uma linha de botoes e um Frame de conteudo por aba. So a aba escolhida fica visivel.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)

export type TabDef = { Id: string, Label: string }

export type Props = {
	Tabs: { TabDef },
	Selected: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	OnChanged: ((id: string) -> ())?,
	Name: string?,
	Parent: Instance?,
}

export type Tabs = {
	Instance: Frame,
	GetContent: (self: Tabs, id: string) -> Frame?,
	Select: (self: Tabs, id: string) -> (),
	GetSelected: (self: Tabs) -> string?,
	Destroy: (self: Tabs) -> (),
}

local BAR_HEIGHT = Spacing.TouchMin

local VALID_PROPS =
	{ "Tabs", "Selected", "Size", "Position", "AnchorPoint", "LayoutOrder", "OnChanged", "Name", "Parent" }

local Tabs = {}

function Tabs.new(props: Props): Tabs
	Create.checkProps("Tabs", props, VALID_PROPS)
	local selected: string? = nil
	local buttons: { [string]: TextButton } = {}
	local contents: { [string]: Frame } = {}
	local connections: { RBXScriptConnection } = {}

	local bar: Frame = Create.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, { Create.List(true, Spacing.Space.SM) })

	local body: Frame = Create.new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -(BAR_HEIGHT + Spacing.Space.SM)),
		Position = UDim2.fromOffset(0, BAR_HEIGHT + Spacing.Space.SM),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})

	local root: Frame = Create.new("Frame", {
		Name = props.Name or "Tabs",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = props.Parent,
	}, { bar, body })

	local self = {} :: Tabs
	self.Instance = root

	local function selectTab(id: string, notify: boolean)
		local existing: TextButton? = buttons[id]
		if existing == nil or selected == id then
			return
		end
		selected = id
		for tabId, button in buttons do
			local on = tabId == id
			button.BackgroundColor3 = if on then Colors.Primary else Colors.PanelAlt
			button.TextColor3 = if on then Colors.TextOnColor else Colors.Text
			contents[tabId].Visible = on
		end
		if notify and props.OnChanged then
			props.OnChanged(id)
		end
	end

	local count = #props.Tabs
	for index, def in props.Tabs do
		local button: TextButton = Create.new("TextButton", {
			Name = def.Id,
			Text = def.Label,
			AutoButtonColor = false,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Body,
			BackgroundColor3 = Colors.PanelAlt,
			TextColor3 = Colors.Text,
			BorderSizePixel = 0,
			Size = UDim2.new(1 / count, -Spacing.Space.SM, 1, 0),
			LayoutOrder = index,
			Parent = bar,
		}, { Create.Corner(Spacing.Radius.MD), Create.Stroke(Colors.PanelStroke, Spacing.Stroke.Thin) })
		buttons[def.Id] = button
		contents[def.Id] = Create.new("Frame", {
			Name = def.Id,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Visible = false,
			Parent = body,
		})
		table.insert(
			connections,
			button.Activated:Connect(function()
				selectTab(def.Id, true)
			end)
		)
	end

	local first = props.Selected or (props.Tabs[1] and props.Tabs[1].Id)
	if first then
		selectTab(first, false)
	end

	function self.GetContent(_, id: string)
		return contents[id]
	end

	function self.Select(_, id: string)
		selectTab(id, true)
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

return Tabs
