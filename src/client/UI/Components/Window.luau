--!strict
-- Janela grande (modal com titulo) para as telas do NavigationController.
-- Show() abre e Hide() fecha sem avisar ninguem; fechar pelo X ou pelo fundo chama OnUserClose,
-- que e quem pede ao NavigationController para fechar a tela (evita fechar duas vezes).

local Create = require(script.Parent.Create)
local Modal = require(script.Parent.Modal)

export type Props = {
	Title: string,
	Size: UDim2?,
	MaxSize: Vector2?,
	OnUserClose: (() -> ())?,
	Name: string?,
	Parent: Instance?,
}

export type Window = {
	Instance: TextButton,
	Content: Frame,
	Show: (self: Window) -> (),
	Hide: (self: Window) -> (),
	IsOpen: (self: Window) -> boolean,
	SetTitle: (self: Window, title: string) -> (),
	Destroy: (self: Window) -> (),
}

local VALID_PROPS = { "Title", "Size", "MaxSize", "OnUserClose", "Name", "Parent" }

local Window = {}

function Window.new(props: Props): Window
	Create.checkProps("Window", props, VALID_PROPS)
	local hiding = false

	local modal = Modal.new({
		Title = props.Title,
		Name = props.Name,
		Parent = props.Parent,
		Size = props.Size or UDim2.fromScale(0.94, 0.9),
		MaxSize = props.MaxSize or Vector2.new(820, 600),
		OnClose = function()
			if not hiding and props.OnUserClose then
				props.OnUserClose()
			end
		end,
	})

	local self = {} :: Window
	self.Instance = modal.Instance
	self.Content = modal.Content

	function self.Show(_)
		modal:Open()
	end

	function self.Hide(_)
		hiding = true
		modal:Close()
		hiding = false
	end

	function self.IsOpen(_)
		return modal:IsOpen()
	end

	function self.SetTitle(_, title: string)
		modal:SetTitle(title)
	end

	function self.Destroy(_)
		modal:Destroy()
	end

	return self
end

return Window
