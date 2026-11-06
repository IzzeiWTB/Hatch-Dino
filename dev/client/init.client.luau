--!strict
-- SOMENTE DESENVOLVIMENTO. Painel de testes da interface: botoes que disparam as acoes do servidor falso
-- (dev/server) para exercitar sucesso, erro, timeout, numero grande e ressincronizacao.
-- Usa uma segunda instancia de Net; as respostas de um Net nao interferem no outro (casam por requestId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Client = script.Parent.Client
local Shared = ReplicatedStorage:WaitForChild("Shared")

local Actions = require(Shared.Constants.Actions)
local RemoteNames = require(Shared.Constants.RemoteNames)

local Net = require(Client.Core.Net)
local Responsive = require(Client.Core.Responsive)
local Components = Client.UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local Panel = require(Components.Panel)
local ScrollList = require(Components.ScrollList)
local Toast = require(Components.Toast)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
local remotes = ReplicatedStorage:WaitForChild(RemoteNames.Folder)

local screenGui = Create.new("ScreenGui", {
	Name = "DevPanelUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 100,
	Parent = playerGui,
})
local uiScale = Create.new("UIScale", { Scale = 1 })
local root = Create.new("Frame", {
	Name = "Root",
	BackgroundTransparency = 1,
	Size = UDim2.fromScale(1, 1),
	Parent = screenGui,
}, { uiScale })
Responsive.bind(screenGui, root, uiScale, function()
	return UserInputService.TouchEnabled
end)

local net = Net.new({
	actionRequest = remotes:WaitForChild(RemoteNames.ActionRequest),
	actionResult = remotes:WaitForChild(RemoteNames.ActionResult),
})
local toast = Toast.new(root)

local panel = Panel.new({
	Title = "DEV",
	Size = UDim2.fromOffset(250, 340),
	Position = UDim2.new(0, 8, 0.5, 0),
	AnchorPoint = Vector2.new(0, 0.5),
	Parent = root,
})
panel.Instance.Visible = false

local list = ScrollList.new({ Size = UDim2.fromScale(1, 1), CellPadding = 6, Parent = panel.Content })

local function addTest(text: string, action: string, payload: { [string]: any }, variant: Button.Variant?)
	local button
	button = Button.new({
		Text = text,
		Variant = variant or "info",
		Size = UDim2.new(1, -12, 0, 52),
		TextSize = 18,
		Parent = list.Instance,
		OnClick = function()
			button:SetLoading(true)
			net:Request(action, payload, function(result)
				button:SetLoading(false)
				if result.ok then
					toast:Show(`{action}: ok`, "success", 1.5)
				else
					toast:ShowError(result.code)
				end
			end)
		end,
	})
end

addTest("Collect +500", Actions.CollectAll, {}, "primary")
addTest("Jackpot +1.2B", Actions.CollectNest, { nestId = "jackpot" }, "primary")
addTest("Buy food (50)", Actions.BuyItem, { itemId = "food_pack" }, "secondary")
addTest("Buy: no coins", Actions.BuyItem, { itemId = "too_expensive" }, "danger")
addTest("Slow (timeout)", Actions.BuyItem, { itemId = "slow" }, "danger")
addTest("New egg (15s)", Actions.StartIncubation, { eggId = "new" }, "secondary")
addTest("Lose a patch", Actions.UpdateSettings, { simulateGap = true }, "info")
addTest("Forfeit (error)", Actions.ForfeitBattle, { battleId = "x" }, "danger")

local toggle = Button.new({
	Text = "DEV",
	Variant = "ghost",
	Size = UDim2.fromOffset(88, 48),
	Position = UDim2.new(0, 8, 0.5, -200),
	AnchorPoint = Vector2.new(0, 0.5),
	TextSize = 18,
	Parent = root,
	OnClick = function()
		panel.Instance.Visible = not panel.Instance.Visible
	end,
})
toggle.Instance.ZIndex = 5
