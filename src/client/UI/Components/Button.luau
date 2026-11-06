--!strict
-- Botao com variantes, feedback de toque e estado de carregamento.
-- Use SetLoading(true) ao enviar uma acao e SetLoading(false) no callback de Net, assim o botao nunca
-- dispara duas vezes e nunca fica preso (Net sempre responde, nem que seja com CLIENT_TIMEOUT).

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local Tween = require(Core.Tween)

export type Variant = "primary" | "secondary" | "danger" | "info" | "ghost"

export type Props = {
	Text: string,
	Variant: Variant?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	TextSize: number?,
	Name: string?,
	OnClick: (() -> ())?,
	Parent: Instance?,
}

export type Button = {
	Instance: TextButton,
	SetText: (self: Button, text: string) -> (),
	SetEnabled: (self: Button, enabled: boolean) -> (),
	SetLoading: (self: Button, loading: boolean) -> (),
	Destroy: (self: Button) -> (),
}

type Look = { fill: Color3, edge: Color3, text: Color3 }

local LOOKS: { [Variant]: Look } = {
	primary = { fill = Colors.Primary, edge = Colors.PrimaryDark, text = Colors.TextOnColor },
	secondary = { fill = Colors.Secondary, edge = Colors.SecondaryDark, text = Colors.TextOnColor },
	danger = { fill = Colors.Danger, edge = Colors.DangerDark, text = Colors.TextOnColor },
	info = { fill = Colors.Info, edge = Colors.InfoDark, text = Colors.TextOnColor },
	ghost = { fill = Colors.PanelAlt, edge = Colors.PanelStroke, text = Colors.Text },
}
local DISABLED: Look = { fill = Colors.Disabled, edge = Colors.DisabledDark, text = Colors.TextMuted }

local VALID_PROPS =
	{ "Text", "Variant", "Size", "Position", "AnchorPoint", "LayoutOrder", "TextSize", "Name", "OnClick", "Parent" }

local Button = {}

function Button.new(props: Props): Button
	Create.checkProps("Button", props, VALID_PROPS)
	local variant: Variant = props.Variant or "primary"
	local look = LOOKS[variant]
	local enabled = true
	local loading = false
	local text = props.Text

	local stroke = Create.Stroke(look.edge, Spacing.Stroke.Normal)
	local pressScale = Create.new("UIScale", { Scale = 1 })
	local label = Create.Label({
		Name = "Label",
		Size = UDim2.fromScale(1, 1),
		Text = text,
		Font = Typography.Fonts.Heading,
		TextSize = props.TextSize or Typography.Sizes.Body,
		TextColor3 = look.text,
	})
	local textPadding = Create.new("UIPadding", {
		PaddingLeft = UDim.new(0, Spacing.Space.SM),
		PaddingRight = UDim.new(0, Spacing.Space.SM),
	})

	local root: TextButton = Create.new("TextButton", {
		Name = props.Name or "Button",
		AutoButtonColor = false,
		Text = "",
		BackgroundColor3 = look.fill,
		BorderSizePixel = 0,
		Size = props.Size or UDim2.fromOffset(180, Spacing.TouchMin),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		Parent = props.Parent,
	}, { Create.Corner(Spacing.Radius.MD), stroke, pressScale, label, textPadding })

	local function applyLook()
		local current = if enabled then look else DISABLED
		Tween.to(root, { BackgroundColor3 = current.fill }, Spacing.Duration.Fast)
		stroke.Color = current.edge
		label.TextColor3 = current.text
		label.Text = if loading then "..." else text
	end

	local function press(down: boolean)
		if not enabled or loading then
			return
		end
		Tween.to(pressScale, { Scale = if down then 0.94 else 1 }, Spacing.Duration.Fast)
	end

	local connections = {
		root.MouseButton1Down:Connect(function()
			press(true)
		end),
		root.MouseButton1Up:Connect(function()
			press(false)
		end),
		root.MouseLeave:Connect(function()
			press(false)
		end),
		root.Activated:Connect(function()
			if enabled and not loading and props.OnClick then
				props.OnClick()
			end
		end),
	}

	local self = {} :: Button
	self.Instance = root

	function self.SetText(_, newText: string)
		text = newText
		applyLook()
	end

	function self.SetEnabled(_, value: boolean)
		enabled = value
		applyLook()
	end

	function self.SetLoading(_, value: boolean)
		loading = value
		applyLook()
	end

	function self.Destroy(_)
		for _, connection in connections do
			connection:Disconnect()
		end
		root:Destroy()
	end

	return self
end

return Button
