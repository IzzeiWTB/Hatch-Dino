--!strict
-- Janela de chances de um ovo, aberta pelos botoes Chances do Hatch e da Shop. Fica acima das outras janelas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Create = require(Components.Create)
local Modal = require(Components.Modal)
local OddsList = require(Components.OddsList)
local Spacing = require(UI.Theme.Spacing)

export type OddsPopup = {
	Instance: TextButton,
	Show: (self: OddsPopup, eggTypeId: string) -> (),
	Hide: (self: OddsPopup) -> (),
	Destroy: (self: OddsPopup) -> (),
}

local VALID_PROPS = { "Parent" }

local OddsPopup = {}

function OddsPopup.new(props: { Parent: Instance }): OddsPopup
	Create.checkProps("OddsPopup", props, VALID_PROPS)

	local modal = Modal.new({
		Title = Strings.Hatch.Chances,
		Name = "OddsPopup",
		Size = UDim2.fromScale(0.86, 0.8),
		MaxSize = Vector2.new(560, 520),
		Parent = props.Parent,
	})
	modal.Instance.ZIndex = Spacing.Layer.Modal + 2
	local odds = OddsList.new({ Parent = modal.Content })

	local self = {} :: OddsPopup
	self.Instance = modal.Instance

	function self.Show(_, eggTypeId: string)
		odds:SetEgg(eggTypeId)
		modal:SetTitle(string.format(Strings.Hatch.ChancesTitle, Strings.EggNames[eggTypeId] or eggTypeId))
		modal:Open()
	end

	function self.Hide(_)
		modal:Close()
	end

	function self.Destroy(_)
		odds:Destroy()
		modal:Destroy()
	end

	return self
end

return OddsPopup
