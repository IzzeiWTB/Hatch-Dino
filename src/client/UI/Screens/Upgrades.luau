--!strict
-- Tela de melhorias: compra de niveis com Coins. Dono: gameplay (Etapa 4).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local ListRow = require(Components.ListRow)
local ScrollList = require(Components.ScrollList)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Format = require(Core.Format)
local Tween = require(Core.Tween)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	Toast: any, -- Components/Toast
	GameEvent: any, -- Controllers/GameEventController (para reagir a eventos)
}

export type UpgradesScreen = {
	Instance: TextButton,
	Show: (self: UpgradesScreen, args: any?) -> (),
	Hide: (self: UpgradesScreen) -> (),
	Destroy: (self: UpgradesScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast", "GameEvent" }
local ROW_HEIGHT = 88

local UpgradesScreen = {}

function UpgradesScreen.new(deps: Dependencies): UpgradesScreen
	Create.checkProps("UpgradesScreen", deps, VALID_PROPS)

	local window = Window.new({
		Title = Strings.Screens.Upgrades,
		Name = "UpgradesWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local list = ScrollList.new({ Name = "UpgradeList", Parent = window.Content })
	local rows: { ListRow.ListRow } = {}
	local buttonMap: { [string]: Button.Button } = {}
	local rowMap: { [string]: ListRow.ListRow } = {}

	local loading = Create.Label({
		Name = "Loading",
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Upgrades.Loading,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		Visible = false,
		Parent = window.Content,
		ZIndex = 5,
	})

	local function refreshAll()
		local state = deps.Store:GetState()
		if state == nil then
			loading.Visible = true
			for _, button in buttonMap do
				button.Instance.Visible = false
			end
			return
		end
		loading.Visible = false

		local coins = state.wallet.coins or 0
		for _, upgradeId in Upgrades.List do
			local def = Upgrades.ById[upgradeId]
			local currentLevel = state.upgrades[upgradeId] or 0
			local cost = Upgrades.costForNext(upgradeId, currentLevel)
			local maxed = cost == nil
			local buy = buttonMap[upgradeId]
			local row = rowMap[upgradeId]

			if row then
				local costText = if maxed
					then Strings.Upgrades.Maxed
					else string.format(Strings.Upgrades.Cost, Format.number(cost))

				local subtitle = if maxed
					then Strings.Upgrades.MaxedDesc
					else string.format(
						`Lv {currentLevel} → {currentLevel + 1}   {costText}`
					)
				row:SetSubtitle(subtitle)
			end

			if buy then
				buy:SetEnabled(not maxed and coins >= cost)
			end
		end
	end

	local order = 0
	for _, upgradeId in Upgrades.List do
		local def = Upgrades.ById[upgradeId]
		order += 1
		local row = ListRow.new({
			Name = upgradeId,
			Title = Strings.Upgrades[upgradeId] or upgradeId,
			Subtitle = "",
			ActionsWidth = 160,
			LayoutOrder = order,
			Parent = list.Instance,
		})
		table.insert(rows, row)
		rowMap[upgradeId] = row

		local buy = Button.new({
			Name = "Buy",
			Text = Strings.Upgrades.Upgrade,
			Variant = "primary",
			TextSize = Typography.Sizes.Caption,
			Size = UDim2.fromOffset(140, ROW_HEIGHT),
			LayoutOrder = 1,
			Parent = row.Actions,
			OnClick = function()
				buy:SetLoading(true)
				deps.Net:Request(Actions.BuyUpgrade, { upgradeId = upgradeId }, function(result: any)
					buy:SetLoading(false)
					if result.ok and result.data then
						deps.Toast:Show(
							string.format(Strings.Upgrades.LevelUp, result.data.newLevel),
							"success",
							2
						)
					end
				end)
			end,
		})
		buttonMap[upgradeId] = buy
	end

	local connections = {
		deps.Store:Subscribe("upgrades", refreshAll),
		deps.Store:Subscribe("wallet", refreshAll),
		deps.Store.Ready:Connect(function()
			refreshAll()
		end),
		-- Reage a eventos de level up: pulsa as linhas de upgrade.
		deps.GameEvent.GameEvent:Connect(function(event: any)
			if event.kind == "levelUp" then
				for _, row in rowMap do
					Tween.pop(row.Instance, 1.08)
				end
			end
		end),
	}

	local self = {} :: UpgradesScreen
	self.Instance = window.Instance

	function self.Show(_, _args: any?)
		refreshAll()
		window:Show()
	end

	function self.Hide(_)
		window:Hide()
	end

	function self.Destroy(_)
		for _, connection in connections do
			connection:Disconnect()
		end
		for _, button in buttonMap do
			button:Destroy()
		end
		for _, row in rows do
			row:Destroy()
		end
		window:Destroy()
	end

	return self
end

return UpgradesScreen
