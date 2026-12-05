--!strict
-- Tela de recompensas do DinoDex: lista de conquistas organizadas por categorias.
-- Estados visuais: Locked, Available, Claimed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local DexConfig = require(ReplicatedStorage.Shared.Config.DexConfig)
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

export type Dependencies = {
	Parent: Instance,
	Store: any,
	Net: any,
	Navigation: any,
	Toast: any,
}

export type DinoDexRewardsScreen = {
	Instance: TextButton,
	Show: (self: DinoDexRewardsScreen, args: any?) -> (),
	Hide: (self: DinoDexRewardsScreen) -> (),
	Destroy: (self: DinoDexRewardsScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast" }

-- Coluna de acao reservada no fim de cada linha.
local ACTIONS_WIDTH = 130

-- Sem arte final no repositorio: o icone da recompensa e um emoji.
local KIND_ICONS = {
	coins = "\u{1F4B0}",
	gems = "\u{1F48E}",
	food = "\u{1F356}",
}

local DinoDexRewardsScreen = {}

function DinoDexRewardsScreen.new(deps: Dependencies): DinoDexRewardsScreen
	Create.checkProps("DinoDexRewardsScreen", deps, VALID_PROPS)

	local window = Window.new({
		Title = Strings.Dex.Rewards,
		Name = "DinoDexRewards",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local list = ScrollList.new({
		Name = "RewardsList",
		Parent = window.Content,
	})

	-- Declarada antes do uso: o botao de resgate redesenha a lista inteira.
	local render: () -> ()

	local function stateOf(requirement: string, claimed: { [string]: boolean }, unlocked: { [string]: boolean }): string
		if claimed[requirement] == true then
			return "claimed"
		end
		if unlocked[requirement] == true then
			return "available"
		end
		return "locked"
	end

	local function renderReward(
		def: DexConfig.DexRewardDef,
		claimed: { [string]: boolean },
		unlocked: { [string]: boolean },
		order: number
	)
		local state = stateOf(def.requirement, claimed, unlocked)

		local amountText = string.format(Strings.Dex.RewardAmount, def.amount, Strings.Currency[def.kind] or def.kind)
		local row = ListRow.new({
			Name = def.requirement,
			Title = def.title,
			Subtitle = `{def.description} - {amountText}`,
			ActionsWidth = ACTIONS_WIDTH,
			LayoutOrder = order,
			Parent = list.Instance,
		})

		-- Icone do tipo de recompensa.
		Create.Label({
			Name = "Icon",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = KIND_ICONS[def.kind] or "?",
			Font = Typography.Fonts.Display,
			TextSize = Typography.Sizes.Title,
			TextColor3 = if state == "available" then Colors.TextOnColor else Colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Center,
		}).Parent =
			row.Icon

		if state == "available" then
			local _button: Button.Button? = nil
			local button = Button.new({
				Name = "Claim",
				Text = Strings.Dex.Claim,
				Variant = "primary",
				Size = UDim2.fromOffset(ACTIONS_WIDTH - Spacing.Space.SM, Spacing.TouchMin),
				LayoutOrder = 1,
				Parent = row.Actions,
				OnClick = function()
					local btn = _button :: Button.Button
					btn:SetLoading(true)
					deps.Net:Request(Actions.ClaimDexReward, { requirement = def.requirement }, function(result: any)
						btn:SetLoading(false)
						if result.ok then
							deps.Toast:Show(
								string.format(
									Strings.Dex.RewardGranted,
									def.amount,
									Strings.Currency[def.kind] or def.kind
								),
								"success"
							)
						else
							deps.Toast:Show(Strings.Errors[result.code] or result.code, "error")
						end
						render()
					end)
				end,
			})
			_button = button
		else
			Create.Label({
				Name = "State",
				Size = UDim2.fromOffset(ACTIONS_WIDTH - Spacing.Space.SM, 30),
				BackgroundTransparency = 1,
				Text = if state == "claimed" then Strings.Dex.Claimed else Strings.Dex.Locked,
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = if state == "claimed" then Colors.TextMuted else Colors.Disabled,
				TextXAlignment = Enum.TextXAlignment.Right,
			}).Parent =
				row.Actions
		end
	end

	render = function()
		list:Clear()

		local state = deps.Store:GetState()
		local dex = state.dex or { discovered = {}, unlocked = {}, rewardsClaimed = {} }
		local claimed = dex.rewardsClaimed
		local unlocked = dex.unlocked

		local order = 0
		for _, category in DexConfig.Categories do
			order += 1
			Create.Label({
				Name = `Title_{category.id}`,
				Size = UDim2.new(1, 0, 0, 32),
				BackgroundTransparency = 1,
				Text = category.title,
				Font = Typography.Fonts.Heading,
				TextSize = Typography.Sizes.Heading,
				TextColor3 = Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = order * 1000,
				Parent = list.Instance,
			})

			for _, def in category.rewards do
				order += 1
				renderReward(def, claimed, unlocked, order * 1000)
			end
		end
	end

	-- O estado do dex chega por patch (com atraso): sem esta inscricao a linha resgatada
	-- continuaria mostrando o botao "Resgatar" depois da resposta da acao.
	local storeConnection = deps.Store:Subscribe("dex", function(_value: any)
		render()
	end)

	local function show(_args: any?)
		render()
		window:Show()
	end

	local function hide()
		window:Hide()
	end

	local function destroy()
		storeConnection:Disconnect()
		window:Destroy()
	end

	return { Instance = window.Instance, Show = show, Hide = hide, Destroy = destroy } :: DinoDexRewardsScreen
end

return DinoDexRewardsScreen
