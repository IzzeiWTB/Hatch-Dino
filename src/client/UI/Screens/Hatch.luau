--!strict
-- Tela Hatch: incubadora (vagas, contagem, abrir ovo pronto), ovos guardados e compra de ovos.
-- Le tudo do Store. Incubar, comprar e abrir sao pedidos ao servidor (StartIncubation, BuyItem, HatchEgg);
-- o resultado do sorteio volta em HatchEgg e e apresentado pelo HatchReveal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local EggIcon = require(Components.EggIcon)
local EggOfferList = require(Components.EggOfferList)
local ListRow = require(Components.ListRow)
local ScrollList = require(Components.ScrollList)
local Tabs = require(Components.Tabs)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Format = require(Core.Format)
local Selectors = require(Core.Selectors)
local Ticker = require(Core.Ticker)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	Toast: any, -- Components/Toast
	Odds: any, -- Screens/OddsPopup
	Reveal: any, -- Screens/HatchReveal
	GetServerTime: () -> number,
}

export type Hatch = {
	Instance: TextButton,
	Show: (self: Hatch, args: any?) -> (),
	Hide: (self: Hatch) -> (),
	Destroy: (self: Hatch) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast", "Odds", "Reveal", "GetServerTime" }
local TAB_INCUBATOR = "Incubator"
local TAB_BUY = "Buy"
local BUTTON_HEIGHT = 52

local Hatch = {}

local function eggName(eggTypeId: string): string
	return Strings.EggNames[eggTypeId] or eggTypeId
end

function Hatch.new(deps: Dependencies): Hatch
	Create.checkProps("Hatch", deps, VALID_PROPS)
	local store = deps.Store
	local shown = false

	local window = Window.new({
		Title = Strings.Screens.Hatch,
		Name = "HatchWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local tabs = Tabs.new({
		Tabs = {
			{ Id = TAB_INCUBATOR, Label = Strings.Hatch.TabIncubator },
			{ Id = TAB_BUY, Label = Strings.Hatch.TabBuy },
		},
		Selected = TAB_INCUBATOR,
		Parent = window.Content,
	})

	-- Aba de compra: a mesma lista de ovos da Shop.
	local offers = EggOfferList.new({
		Store = store,
		Net = deps.Net,
		Toast = deps.Toast,
		Odds = deps.Odds,
		Parent = tabs:GetContent(TAB_BUY),
	})

	local incubatorList = ScrollList.new({ Name = "IncubatorList", Parent = tabs:GetContent(TAB_INCUBATOR) })
	local loading = Create.Label({
		Name = "Loading",
		Size = UDim2.fromScale(1, 1),
		Text = Strings.Hatch.Loading,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		Parent = tabs:GetContent(TAB_INCUBATOR),
	})

	-- Itens que mudam com o tempo, atualizados sem recriar a lista (recriar no meio do toque perderia o clique).
	type SlotView = { egg: any, subtitle: (text: string) -> (), hatch: Button.Button? }
	local slotViews: { SlotView } = {}
	local built: { { destroy: () -> () } } = {}

	local function clearList()
		for _, item in built do
			item.destroy()
		end
		built = {}
		slotViews = {}
		incubatorList:Clear()
	end

	local function sectionLabel(text: string, order: number)
		Create.Label({
			Name = "Section",
			Size = UDim2.new(1, 0, 0, 34),
			Text = text,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
			Parent = incubatorList.Instance,
		})
	end

	local function hatchEgg(egg: any, button: Button.Button)
		button:SetLoading(true)
		local eggTypeId: string = egg.eggTypeId
		deps.Net:Request(Actions.HatchEgg, { eggId = egg.id }, function(result: any)
			button:SetLoading(false)
			local data = result.data
			if result.ok and type(data) == "table" and type(data.speciesId) == "string" then
				local state = store:GetState()
				local fast = state ~= nil and state.settings.fastHatch == true
				deps.Reveal:Play({
					speciesId = data.speciesId,
					dinoId = if type(data.dinoId) == "string" then data.dinoId else nil,
					eggTypeId = eggTypeId,
					fast = fast,
				})
			end
		end)
	end

	local function updateLive()
		local now = deps.GetServerTime()
		for _, view in slotViews do
			local egg = view.egg
			local hatchAt: number? = egg.hatchAt
			local remaining = if hatchAt then Format.remaining(hatchAt, now) else 0
			local ready = hatchAt ~= nil and remaining <= 0
			view.subtitle(
				if ready then Strings.Hatch.Ready else string.format(Strings.Hatch.HatchesIn, Format.clock(remaining))
			)
			local button = view.hatch
			if button then
				button:SetEnabled(ready)
			end
		end
	end

	local function rebuild()
		clearList()
		local state = store:GetState()
		loading.Visible = state == nil
		if state == nil then
			return
		end

		local slots = Selectors.incubatorSlots(state)
		local order = 0
		for slot = 1, state.island.incubatorSlots do
			order += 1
			local egg = slots[slot]
			local row = ListRow.new({
				Name = `Slot{slot}`,
				Title = string.format(Strings.Hatch.Slot, slot),
				Subtitle = if egg then eggName(egg.eggTypeId) else Strings.Hatch.SlotEmpty,
				ActionsWidth = if egg then 150 else 10,
				LayoutOrder = order,
				Parent = incubatorList.Instance,
			})
			table.insert(built, {
				destroy = function()
					row:Destroy()
				end,
			})
			if egg then
				local icon = EggIcon.new({ EggTypeId = egg.eggTypeId, Size = UDim2.fromScale(1, 1), Parent = row.Icon })
				table.insert(built, {
					destroy = function()
						icon:Destroy()
					end,
				})
				local hatchButton: Button.Button
				hatchButton = Button.new({
					Name = "Hatch",
					Text = Strings.Hatch.HatchButton,
					Variant = "secondary",
					Size = UDim2.fromOffset(140, BUTTON_HEIGHT),
					Parent = row.Actions,
					OnClick = function()
						hatchEgg(egg, hatchButton)
					end,
				})
				table.insert(built, {
					destroy = function()
						hatchButton:Destroy()
					end,
				})
				table.insert(slotViews, {
					egg = egg,
					subtitle = function(text: string)
						row:SetSubtitle(`{eggName(egg.eggTypeId)} - {text}`)
					end,
					hatch = hatchButton,
				})
			end
		end

		order += 1
		sectionLabel(Strings.Hatch.StoredTitle, order)
		local stored = Selectors.storedEggs(state)
		if #stored == 0 then
			order += 1
			Create.Label({
				Name = "NoStored",
				Size = UDim2.new(1, 0, 0, 56),
				Text = Strings.Hatch.NoStored,
				TextWrapped = true,
				Font = Typography.Fonts.Strong,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = order,
				Parent = incubatorList.Instance,
			})
			-- Proximo passo claro: um botao que leva direto a aba de compra.
			order += 1
			local goBuy = Button.new({
				Name = "GoBuy",
				Text = Strings.Hatch.GoBuy,
				Variant = "secondary",
				Size = UDim2.new(1, -Spacing.Space.SM, 0, BUTTON_HEIGHT),
				LayoutOrder = order,
				Parent = incubatorList.Instance,
				OnClick = function()
					tabs:Select(TAB_BUY)
				end,
			})
			table.insert(built, {
				destroy = function()
					goBuy:Destroy()
				end,
			})
		end
		for _, egg in stored do
			order += 1
			local def = Eggs.ById[egg.eggTypeId]
			local row = ListRow.new({
				Name = `Egg_{egg.id}`,
				Title = eggName(egg.eggTypeId),
				Subtitle = if def
					then string.format(Strings.Hatch.IncubationTime, Format.duration(def.incubationSeconds))
					else "",
				ActionsWidth = 240,
				LayoutOrder = order,
				Parent = incubatorList.Instance,
			})
			table.insert(built, {
				destroy = function()
					row:Destroy()
				end,
			})
			local icon = EggIcon.new({ EggTypeId = egg.eggTypeId, Size = UDim2.fromScale(1, 1), Parent = row.Icon })
			table.insert(built, {
				destroy = function()
					icon:Destroy()
				end,
			})
			local chances = Button.new({
				Name = "Chances",
				Text = Strings.Hatch.Chances,
				Variant = "ghost",
				TextSize = Typography.Sizes.Caption,
				Size = UDim2.fromOffset(112, BUTTON_HEIGHT),
				LayoutOrder = 1,
				Parent = row.Actions,
				OnClick = function()
					deps.Odds:Show(egg.eggTypeId)
				end,
			})
			table.insert(built, {
				destroy = function()
					chances:Destroy()
				end,
			})
			local incubate: Button.Button
			incubate = Button.new({
				Name = "Incubate",
				Text = Strings.Hatch.Incubate,
				Variant = "primary",
				TextSize = Typography.Sizes.Caption,
				Size = UDim2.fromOffset(120, BUTTON_HEIGHT),
				LayoutOrder = 2,
				Parent = row.Actions,
				OnClick = function()
					local slot = Selectors.freeIncubatorSlot(store:GetState())
					if slot == nil then
						deps.Toast:Show(Strings.Hatch.NoSlot, "info")
						return
					end
					incubate:SetLoading(true)
					deps.Net:Request(Actions.StartIncubation, { eggId = egg.id, slot = slot }, function()
						incubate:SetLoading(false)
					end)
				end,
			})
			table.insert(built, {
				destroy = function()
					incubate:Destroy()
				end,
			})
		end
		updateLive()
	end

	local connections = {
		store:Subscribe("eggs", function()
			if shown then
				rebuild()
			end
		end),
		store:Subscribe("island", function()
			if shown then
				rebuild()
			end
		end),
		store.Ready:Connect(function()
			if shown then
				rebuild()
			end
		end),
	}
	local stopTicker: (() -> ())? = nil

	local self = {} :: Hatch
	self.Instance = window.Instance

	function self.Show(_, _args: any?)
		shown = true
		rebuild()
		window:Show()
		if stopTicker == nil then
			stopTicker = Ticker.every(1, updateLive)
		end
	end

	function self.Hide(_)
		shown = false
		window:Hide()
		local stop = stopTicker
		if stop then
			stop()
			stopTicker = nil
		end
	end

	function self.Destroy(_)
		self:Hide()
		for _, connection in connections do
			connection:Disconnect()
		end
		clearList()
		offers:Destroy()
		tabs:Destroy()
		window:Destroy()
	end

	return self
end

return Hatch
