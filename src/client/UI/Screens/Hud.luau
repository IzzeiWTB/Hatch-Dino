--!strict
-- HUD principal: Coins, Gems e Food no topo; atalhos para Inventory, Hatch, Battle e Shop na borda direita.
-- Fica sempre visivel. Le so do Store; os atalhos apenas pedem a abertura de telas ao NavigationController.
-- O selo no botao Hatch mostra quantos ovos ja passaram do horario de eclosao (so informativo; abrir o
-- ovo e decisao do servidor).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Selectors = require(Client.Core.Selectors)
local Ticker = require(Client.Core.Ticker)
local NavigationController = require(Client.Controllers.NavigationController)
local Button = require(UI.Components.Button)
local Create = require(UI.Components.Create)
local CurrencyPill = require(UI.Components.CurrencyPill)
local Spacing = require(UI.Theme.Spacing)
local Colors = require(UI.Theme.Colors)
local Typography = require(UI.Theme.Typography)

local ScreenIds = NavigationController.ScreenIds

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Navigation: NavigationController.NavigationController,
	Toast: any, -- Components/Toast
	GetServerTime: () -> number,
}

export type Hud = {
	Instance: Frame,
	Destroy: (self: Hud) -> (),
}

local PILL_SIZE = UDim2.fromOffset(136, 44)
local NAV_WIDTH = 156
local NAV_GAP = 6

type NavEntry = { id: string, text: string, variant: Button.Variant }

local NAV: { NavEntry } = {
	{ id = ScreenIds.Inventory, text = Strings.Hud.Inventory, variant = "primary" },
	{ id = ScreenIds.Hatch, text = Strings.Hud.Hatch, variant = "secondary" },
	{ id = ScreenIds.BattleArena, text = Strings.Hud.Battle, variant = "danger" },
	{ id = ScreenIds.Shop, text = Strings.Hud.Shop, variant = "info" },
	{ id = ScreenIds.Upgrades, text = Strings.Hud.Upgrades, variant = "secondary" },
	{ id = ScreenIds.DinoDex, text = Strings.Hud.Dex, variant = "primary" },
}

local VALID_PROPS = { "Parent", "Store", "Navigation", "Toast", "GetServerTime" }

local Hud = {}

function Hud.new(deps: Dependencies): Hud
	Create.checkProps("Hud", deps, VALID_PROPS)
	local store = deps.Store

	local root: Frame = Create.new("Frame", {
		Name = "Hud",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = Spacing.Layer.Hud,
		Parent = deps.Parent,
	})

	-- Moedas (canto superior esquerdo)
	local currencyRow: Frame = Create.new("Frame", {
		Name = "Currencies",
		Size = UDim2.new(1, -Spacing.Space.LG * 2, 0, 44),
		Position = UDim2.fromOffset(Spacing.Space.LG, Spacing.Space.MD),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = root,
	}, { Create.List(true, Spacing.Space.SM) })

	local pills: { [string]: CurrencyPill.CurrencyPill } = {
		coins = CurrencyPill.new({ Currency = "coins", Size = PILL_SIZE, LayoutOrder = 1, Parent = currencyRow }),
		gems = CurrencyPill.new({ Currency = "gems", Size = PILL_SIZE, LayoutOrder = 2, Parent = currencyRow }),
		food = CurrencyPill.new({ Currency = "food", Size = PILL_SIZE, LayoutOrder = 3, Parent = currencyRow }),
	}

	-- Atalhos em coluna na borda direita, abaixo das moedas. Ficam fora da area do analogico (esquerda) e do
	-- botao de pulo (canto inferior direito) dos controles de celular.
	local navHeight = Spacing.TouchMin * #NAV + NAV_GAP * (#NAV - 1)
	local navBar: Frame = Create.new("Frame", {
		Name = "NavBar",
		Size = UDim2.fromOffset(NAV_WIDTH, navHeight),
		Position = UDim2.new(1, -Spacing.Space.LG, 0, Spacing.TouchMin + Spacing.Space.XL),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = root,
	}, { Create.List(false, NAV_GAP) })

	local buttons: { Button.Button } = {}
	local hatchButton: Button.Button? = nil
	for index, entry in NAV do
		local button = Button.new({
			Name = entry.id,
			Text = entry.text,
			Variant = entry.variant,
			Size = UDim2.new(1, 0, 0, Spacing.TouchMin),
			LayoutOrder = index,
			Parent = navBar,
			OnClick = function()
				if not deps.Navigation:Toggle(entry.id) then
					deps.Toast:Show(
						string.format(Strings.Hud.ComingSoon, Strings.Screens[entry.id] or entry.text),
						"info"
					)
				end
			end,
		})
		table.insert(buttons, button)
		if entry.id == ScreenIds.Hatch then
			hatchButton = button
		end
	end

	-- Selo de ovos prontos sobre o botao Hatch
	local badge = Create.Label({
		Name = "ReadyBadge",
		Size = UDim2.fromOffset(34, 34),
		Position = UDim2.new(1, -2, 0, 2),
		AnchorPoint = Vector2.new(1, 0),
		Text = "",
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextOnColor,
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Danger,
		Visible = false,
		ZIndex = 5,
	})
	Create.new("UICorner", { CornerRadius = UDim.new(0, Spacing.Radius.Pill), Parent = badge })
	Create.Stroke(Colors.TextOnColor, Spacing.Stroke.Normal).Parent = badge
	if hatchButton then
		badge.Parent = hatchButton.Instance
	end

	local function refreshWallet()
		local state = store:GetState()
		for currency, pill in pills do
			pill:SetValue(Selectors.wallet(state, currency :: any), true)
		end
	end

	local function refreshBadge()
		local count = Selectors.readyEggCount(store:GetState(), deps.GetServerTime())
		badge.Visible = count > 0
		badge.Text = tostring(count)
	end

	local walletConnection = store:Subscribe("wallet", refreshWallet)
	local eggsConnection = store:Subscribe("eggs", refreshBadge)
	refreshWallet()
	refreshBadge()

	-- Ovos ficam prontos com o passar do tempo, sem nenhum patch do servidor: reavalia uma vez por segundo.
	local stopTicker = Ticker.every(1, refreshBadge)

	local self = {} :: Hud
	self.Instance = root

	function self.Destroy(_)
		stopTicker()
		walletConnection:Disconnect()
		eggsConnection:Disconnect()
		for _, button in buttons do
			button:Destroy()
		end
		for _, pill in pills do
			pill:Destroy()
		end
		root:Destroy()
	end

	return self
end

return Hud
