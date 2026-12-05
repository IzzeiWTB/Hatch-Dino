--!strict
-- Janela modal: fundo escurecido que bloqueia cliques, painel central com titulo e botao de fechar.
-- Pai esperado: a raiz da interface (Frame que cobre a tela).

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Button = require(script.Parent.Button)
local Create = require(script.Parent.Create)
local Panel = require(script.Parent.Panel)
local Tween = require(Core.Tween)

export type Props = {
	Title: string,
	Size: UDim2?,
	MaxSize: Vector2?,
	CloseOnOverlay: boolean?,
	OnClose: (() -> ())?,
	Name: string?,
	Parent: Instance?,
}

export type Modal = {
	Instance: TextButton,
	Content: Frame,
	Open: (self: Modal) -> (),
	Close: (self: Modal) -> (),
	IsOpen: (self: Modal) -> boolean,
	SetTitle: (self: Modal, title: string) -> (),
	Destroy: (self: Modal) -> (),
}

local OVERLAY_TRANSPARENCY = 0.45

local VALID_PROPS = { "Title", "Size", "MaxSize", "CloseOnOverlay", "OnClose", "Name", "Parent" }

local Modal = {}

function Modal.new(props: Props): Modal
	Create.checkProps("Modal", props, VALID_PROPS)
	local open = false
	local destroyed = false

	local overlay: TextButton = Create.new("TextButton", {
		Name = props.Name or "Modal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Overlay,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = Spacing.Layer.Modal,
		Parent = props.Parent,
	})

	local panel = Panel.new({
		Title = props.Title,
		Size = props.Size or UDim2.fromOffset(560, 400),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Parent = overlay,
	})
	-- Active faz o painel absorver o clique, para ele nao chegar ao fundo e fechar a janela.
	panel.Instance.Active = true
	local popScale = Create.new("UIScale", { Scale = 0.85, Parent = panel.Instance })
	local maxSize = props.MaxSize
	if maxSize then
		Create.new("UISizeConstraint", { MaxSize = maxSize, Parent = panel.Instance })
	end

	local function doClose()
		if not open then
			return
		end
		open = false
		Tween.to(overlay, { BackgroundTransparency = 1 }, Spacing.Duration.Fast)
		Tween.to(popScale, { Scale = 0.85 }, Spacing.Duration.Fast)
		task.delay(Spacing.Duration.Fast, function()
			if not open and not destroyed then
				overlay.Visible = false
			end
		end)
		if props.OnClose then
			props.OnClose()
		end
	end

	local closeButton = Button.new({
		Text = "X",
		Variant = "danger",
		Size = UDim2.fromOffset(Spacing.TouchMin, Spacing.TouchMin),
		Position = UDim2.new(1, -Spacing.Space.MD, 0, Spacing.Space.MD),
		AnchorPoint = Vector2.new(1, 0),
		Name = "Close",
		OnClick = doClose,
		Parent = panel.Instance,
	})

	-- O overlay e uma TextButton de tela cheia e o painel e um Frame por cima: o `Active`
	-- do painel nao impede o overlay de receber o clique, entao clicar num texto ou num
	-- espaco vazio do painel ativava o overlay e fechava a janela. Guardar a posicao do
	-- clique e so fechar quando ele veio de fora do painel.
	local pointerPosition: Vector2? = nil
	local pointerConnection = overlay.InputBegan:Connect(function(input: InputObject)
		-- A posicao so existe em GuiInput (mouse e toque); teclado e gamepad nao tem.
		local position = (input :: any).Position :: Vector2?
		pointerPosition = position
	end)

	local overlayConnection = overlay.Activated:Connect(function()
		if props.CloseOnOverlay == false then
			return
		end
		local position = pointerPosition
		if position ~= nil then
			local origin = panel.Instance.AbsolutePosition
			local size = panel.Instance.AbsoluteSize
			local inside = position.X >= origin.X
				and position.X <= origin.X + size.X
				and position.Y >= origin.Y
				and position.Y <= origin.Y + size.Y
			if inside then
				return -- clique dentro do painel: nao fecha
			end
		end
		doClose()
	end)

	local self = {} :: Modal
	self.Instance = overlay
	self.Content = panel.Content

	function self.Open(_)
		if open then
			return
		end
		open = true
		overlay.Visible = true
		Tween.to(overlay, { BackgroundTransparency = OVERLAY_TRANSPARENCY }, Spacing.Duration.Normal)
		Tween.to(popScale, { Scale = 1 }, Spacing.Duration.Normal, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	function self.Close(_)
		doClose()
	end

	function self.IsOpen(_)
		return open
	end

	function self.SetTitle(_, title: string)
		panel:SetTitle(title)
	end

	function self.Destroy(_)
		destroyed = true
		overlayConnection:Disconnect()
		pointerConnection:Disconnect()
		closeButton:Destroy()
		overlay:Destroy()
	end

	return self
end

return Modal
