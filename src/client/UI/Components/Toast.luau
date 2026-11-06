--!strict
-- Avisos curtos no topo da tela (sucesso, informacao e erro). Mostra no maximo 3 por vez;
-- o mais antigo sai quando chega um novo. Mensagens de erro vem de Config/Strings.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local Tween = require(Core.Tween)

export type Kind = "info" | "success" | "error"

export type Toast = {
	Instance: Frame,
	Show: (self: Toast, text: string, kind: Kind?, seconds: number?) -> (),
	ShowError: (self: Toast, code: string) -> (),
	Destroy: (self: Toast) -> (),
}

local MAX_VISIBLE = 3
local DEFAULT_SECONDS = 3
local TOAST_HEIGHT = 56

local KIND_COLORS: { [Kind]: Color3 } = {
	info = Colors.ToastInfo,
	success = Colors.ToastSuccess,
	error = Colors.ToastError,
}

local Toast = {}

function Toast.new(parent: Instance): Toast
	if type(parent) ~= "userdata" and type(parent) ~= "table" or (parent :: any).ClassName == nil then
		error("Toast: parent must be an Instance", 2)
	end
	local host: Frame = Create.new("Frame", {
		Name = "ToastHost",
		Size = UDim2.fromScale(0.92, 1),
		Position = UDim2.new(0.5, 0, 0, Spacing.Space.MD),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = Spacing.Layer.Toast,
		Parent = parent,
	}, {
		Create.new("UISizeConstraint", { MaxSize = Vector2.new(480, math.huge) }),
		Create.new("UIListLayout", {
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, Spacing.Space.SM),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	local active: { Frame } = {}
	local counter = 0

	local function remove(toast: Frame)
		local index = table.find(active, toast)
		if index == nil then
			return
		end
		table.remove(active, index)
		Tween.to(toast, { BackgroundTransparency = 1 }, Spacing.Duration.Fast)
		local label = toast:FindFirstChild("Text")
		if label and label:IsA("TextLabel") then
			Tween.to(label, { TextTransparency = 1 }, Spacing.Duration.Fast)
		end
		task.delay(Spacing.Duration.Fast, function()
			toast:Destroy()
		end)
	end

	local self = {} :: Toast
	self.Instance = host

	function self.Show(_, text: string, kind: Kind?, seconds: number?)
		counter += 1
		local toastKind: Kind = kind or "info"
		local toast = Create.new("Frame", {
			Name = "Toast",
			Size = UDim2.new(1, 0, 0, TOAST_HEIGHT),
			BackgroundColor3 = KIND_COLORS[toastKind],
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			LayoutOrder = counter,
			Parent = host,
		}, {
			Create.Corner(Spacing.Radius.MD),
			Create.Stroke(Colors.TextShadow, Spacing.Stroke.Thin),
			Create.Label({
				Name = "Text",
				Size = UDim2.new(1, -Spacing.Space.XL, 1, 0),
				Position = UDim2.fromOffset(Spacing.Space.MD, 0),
				Text = text,
				Font = Typography.Fonts.Strong,
				TextSize = Typography.Sizes.Body,
				TextColor3 = Colors.TextOnColor,
				TextWrapped = true,
				TextTransparency = 1,
			}),
		})
		table.insert(active, toast)
		Tween.to(toast, { BackgroundTransparency = 0 }, Spacing.Duration.Fast)
		Tween.to(toast.Text, { TextTransparency = 0 }, Spacing.Duration.Fast)

		if #active > MAX_VISIBLE then
			remove(active[1])
		end
		task.delay(seconds or DEFAULT_SECONDS, function()
			remove(toast)
		end)
	end

	function self.ShowError(_, code: string)
		self:Show(Strings.errorText(code), "error")
	end

	function self.Destroy(_)
		host:Destroy()
	end

	return self
end

return Toast
