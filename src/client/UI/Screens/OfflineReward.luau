--!strict
-- Tela de recompensa ao voltar ao jogo (GDD secao 7): quanto tempo o jogador ficou fora e quantas Coins
-- seus dinossauros produziram. Os valores vem do servidor (GameEvent offlineReward); a tela so os exibe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local Modal = require(Components.Modal)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Format = require(Core.Format)
local Tween = require(Core.Tween)

export type Reward = { coins: number, seconds: number }

export type OfflineReward = {
	Instance: TextButton,
	Show: (self: OfflineReward, reward: Reward) -> (),
	Hide: (self: OfflineReward) -> (),
	IsOpen: (self: OfflineReward) -> boolean,
	Destroy: (self: OfflineReward) -> (),
}

local COUNT_SECONDS = 0.8
local VALID_PROPS = { "Parent" }

local OfflineReward = {}

function OfflineReward.new(props: { Parent: Instance }): OfflineReward
	Create.checkProps("OfflineReward", props, VALID_PROPS)
	local cancelCount: (() -> ())? = nil

	local modal = Modal.new({
		Title = Strings.OfflineReward.Title,
		Name = "OfflineReward",
		Size = UDim2.fromScale(0.86, 0.7),
		MaxSize = Vector2.new(520, 420),
		CloseOnOverlay = false,
		Parent = props.Parent,
	})
	modal.Instance.ZIndex = Spacing.Layer.Modal + 3
	local content = modal.Content

	local away = Create.Label({
		Name = "Away",
		Size = UDim2.new(1, 0, 0, 40),
		Text = "",
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		Parent = content,
	})
	Create.Label({
		Name = "Earned",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 56),
		Text = Strings.OfflineReward.Earned,
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.Text,
		Parent = content,
	})
	local amount = Create.Label({
		Name = "Amount",
		Size = UDim2.new(1, 0, 0, 80),
		Position = UDim2.fromOffset(0, 96),
		Text = "0",
		Font = Typography.Fonts.Display,
		TextSize = 64,
		TextColor3 = Colors.CoinsDark,
		Parent = content,
	})
	Create.Label({
		Name = "Unit",
		Size = UDim2.new(1, 0, 0, 36),
		Position = UDim2.fromOffset(0, 172),
		Text = Strings.Currency.coins,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Heading,
		TextColor3 = Colors.Coins,
		Parent = content,
	})
	local collect = Button.new({
		Name = "Collect",
		Text = Strings.OfflineReward.Collect,
		Variant = "primary",
		Size = UDim2.fromOffset(240, Spacing.TouchMin),
		Position = UDim2.fromScale(0.5, 1),
		AnchorPoint = Vector2.new(0.5, 1),
		Parent = content,
		OnClick = function()
			modal:Close()
		end,
	})

	local function stopCount()
		local cancel = cancelCount
		if cancel then
			cancel()
			cancelCount = nil
		end
	end

	local self = {} :: OfflineReward
	self.Instance = modal.Instance

	function self.Show(_, reward: Reward)
		stopCount()
		away.Text = string.format(Strings.OfflineReward.Away, Format.duration(reward.seconds))
		amount.Text = "0"
		modal:Open()
		cancelCount = Tween.number(0, reward.coins, COUNT_SECONDS, function(value: number)
			amount.Text = Format.number(math.floor(value))
		end)
		Tween.pop(amount, 1.2)
	end

	function self.Hide(_)
		stopCount()
		modal:Close()
	end

	function self.IsOpen(_)
		return modal:IsOpen()
	end

	function self.Destroy(_)
		stopCount()
		collect:Destroy()
		modal:Destroy()
	end

	return self
end

return OfflineReward
