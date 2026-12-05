--!strict
-- Painel de um ninho da ilha, aberto pelo servidor (GameEvent openNest) quando o dono aciona o prompt do ninho.
-- Ninho com dinossauro: modelo, producao, Coins acumuladas (mesma conta do servidor, a partir de serverNow),
-- Collect e Remove. Ninho vazio: lista de dinossauros livres para colocar. Ninho bloqueado: preco e Unlock.
-- Toda mudanca e um pedido ao servidor; o resultado chega pelo Store.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Production = require(ReplicatedStorage.Shared.Modules.Production)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local ListRow = require(Components.ListRow)
local ModelView = require(Components.ModelView)
local ProgressBar = require(Components.ProgressBar)
local ScrollList = require(Components.ScrollList)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Tween = require(Core.Tween)
local DinoList = require(Core.DinoList)
local Format = require(Core.Format)
local Ticker = require(Core.Ticker)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	GetServerTime: () -> number,
	GameEvent: any, -- Controllers/GameEventController (para reagir a eventos)
}

export type NestPanel = {
	Instance: TextButton,
	Show: (self: NestPanel, args: { nestId: string }?) -> (),
	Hide: (self: NestPanel) -> (),
	Destroy: (self: NestPanel) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "GetServerTime", "GameEvent" }
local BUTTON_HEIGHT = Spacing.TouchMin
local MAX_CHOICES = 40

local NestPanel = {}

local function label(name: string, parent: Instance, props: { [string]: any }): TextLabel
	local merged: { [string]: any } = {
		Name = name,
		Size = UDim2.new(1, 0, 0, 36),
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = parent,
	}
	for key, value in props do
		merged[key] = value
	end
	return Create.Label(merged)
end

function NestPanel.new(deps: Dependencies): NestPanel
	Create.checkProps("NestPanel", deps, VALID_PROPS)
	local store = deps.Store
	local shown = false
	local nestId: string? = nil
	local nestDinoId: string? = nil -- dinoId atual do ninho aberto (para reacao a levelUp)
	local choiceItems: { { destroy: () -> () } } = {}
	local model: ModelView.ModelView? = nil
	local modelSpecies: string? = nil

	local window = Window.new({
		Title = Strings.Screens.NestPanel,
		Name = "NestPanelWindow",
		Parent = deps.Parent,
		MaxSize = Vector2.new(720, 520),
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})
	local content = window.Content

	local message = label("Message", content, {
		Size = UDim2.fromScale(1, 0.5),
		Position = UDim2.fromScale(0, 0.2),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Typography.Fonts.Heading,
		TextColor3 = Colors.TextMuted,
		Visible = false,
	})

	-- Ninho com dinossauro
	local occupied: Frame = Create.new("Frame", {
		Name = "Occupied",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = content,
	})
	local modelHolder: Frame = Create.new("Frame", {
		Name = "ModelHolder",
		Size = UDim2.new(0.42, -Spacing.Space.SM, 1, -(BUTTON_HEIGHT + Spacing.Space.MD)),
		BackgroundColor3 = Colors.PanelAlt,
		BorderSizePixel = 0,
		Parent = occupied,
	}, { Create.Corner(Spacing.Radius.MD) })
	local details: Frame = Create.new("Frame", {
		Name = "Details",
		Size = UDim2.new(0.58, -Spacing.Space.SM, 1, -(BUTTON_HEIGHT + Spacing.Space.MD)),
		Position = UDim2.fromScale(0.42, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = occupied,
	}, { Create.List(false, Spacing.Space.SM) })
	local nameLabel = label("Name", details, {
		Size = UDim2.new(1, 0, 0, 44),
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Title,
		LayoutOrder = 1,
	})
	local traitLabel = label("Traits", details, { Font = Typography.Fonts.Strong, LayoutOrder = 2 })
	local rateLabel = label("Rate", details, {
		Font = Typography.Fonts.Heading,
		TextColor3 = Colors.CoinsDark,
		LayoutOrder = 3,
	})
	local storedLabel = label("Stored", details, { Font = Typography.Fonts.Strong, LayoutOrder = 4 })
	local storedBar = ProgressBar.new({
		Name = "StoredBar",
		Size = UDim2.new(1, -Spacing.Space.SM, 0, 30),
		FillColor = Colors.Coins,
		LayoutOrder = 5,
		Parent = details,
	})
	local occupiedBar: Frame = Create.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, BUTTON_HEIGHT),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = occupied,
	})
	local collectButton: Button.Button
	collectButton = Button.new({
		Name = "Collect",
		Text = Strings.Nest.Collect,
		Variant = "primary",
		Size = UDim2.new(0.5, -Spacing.Space.SM, 1, 0),
		Parent = occupiedBar,
		OnClick = function()
			local id = nestId
			if id == nil then
				return
			end
			collectButton:SetLoading(true)
			deps.Net:Request(Actions.CollectNest, { nestId = id }, function()
				collectButton:SetLoading(false)
			end)
		end,
	})
	local removeButton: Button.Button
	removeButton = Button.new({
		Name = "Remove",
		Text = Strings.Nest.Remove,
		Variant = "danger",
		Size = UDim2.new(0.5, -Spacing.Space.SM, 1, 0),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = occupiedBar,
		OnClick = function()
			local id = nestId
			if id == nil then
				return
			end
			removeButton:SetLoading(true)
			deps.Net:Request(Actions.UnassignNest, { nestId = id }, function()
				removeButton:SetLoading(false)
			end)
		end,
	})

	-- Ninho vazio
	local empty: Frame = Create.new("Frame", {
		Name = "Empty",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = content,
	})
	local emptyTitle = label("Title", empty, {
		Text = Strings.Nest.ChooseDino,
		Font = Typography.Fonts.Heading,
	})
	local choices = ScrollList.new({
		Name = "Choices",
		Size = UDim2.new(1, 0, 1, -44),
		Position = UDim2.fromOffset(0, 44),
		Parent = empty,
	})

	-- Ninho bloqueado
	local locked: Frame = Create.new("Frame", {
		Name = "Locked",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = content,
	})
	label("Text", locked, {
		Size = UDim2.fromScale(1, 0.4),
		Position = UDim2.fromScale(0, 0.15),
		Text = Strings.Nest.Locked,
		TextXAlignment = Enum.TextXAlignment.Center,
		Font = Typography.Fonts.Heading,
		TextColor3 = Colors.TextMuted,
	})
	local unlockButton: Button.Button
	unlockButton = Button.new({
		Name = "Unlock",
		Text = "",
		Variant = "secondary",
		Size = UDim2.fromOffset(340, BUTTON_HEIGHT),
		Position = UDim2.fromScale(0.5, 0.6),
		AnchorPoint = Vector2.new(0.5, 0),
		Parent = locked,
		OnClick = function()
			local id = nestId
			if id == nil then
				return
			end
			unlockButton:SetLoading(true)
			deps.Net:Request(Actions.UnlockNest, { nestId = id }, function()
				unlockButton:SetLoading(false)
			end)
		end,
	})

	local function clearChoices()
		for _, item in choiceItems do
			item.destroy()
		end
		choiceItems = {}
		choices:Clear()
	end

	local function dropModel()
		local view = model
		if view then
			view:Destroy()
			model = nil
			modelSpecies = nil
		end
	end

	-- Atualiza so o que muda com o tempo: Coins acumuladas e o estado do Collect.
	local function updateStored()
		local state = store:GetState()
		local id = nestId
		if not shown or state == nil or id == nil then
			return
		end
		local record = state.island.nests[id]
		local dino = if record and record.dinoId then state.dinos[record.dinoId] else nil
		if record == nil or dino == nil then
			return
		end
		local entry = DinoList.entry(state, dino)
		local capacity = math.floor(entry.rate * Economy.NestAccumulationSeconds)
		local stored = Production.pending(entry.rate, record.lastCollectedAt, deps.GetServerTime())
		storedLabel.Text = `{Strings.Nest.Stored}:  {Format.number(stored)} / {Format.number(capacity)}`
		storedBar:SetValue(if capacity > 0 then stored / capacity else 0)
		storedBar:SetLabel(if capacity > 0 and stored >= capacity then Strings.Nest.Full else "")
		collectButton:SetEnabled(stored >= 1)
	end

	local function showOnly(which: GuiObject?)
		occupied.Visible = which == occupied
		empty.Visible = which == empty
		locked.Visible = which == locked
	end

	local function refresh()
		local state = store:GetState()
		local id = nestId
		if state == nil then
			showOnly(nil)
			dropModel()
			message.Text = Strings.Nest.Loading
			message.Visible = true
			return
		end
		local index = if id then table.find(Island.NestIds, id) else nil
		local record = if id then state.island.nests[id] else nil
		if id == nil or index == nil or record == nil then
			showOnly(nil)
			dropModel()
			message.Text = Strings.Nest.NotFound
			message.Visible = true
			return
		end
		message.Visible = false
		window:SetTitle(string.format(Strings.Nest.Title, index))

		if not record.unlocked then
			showOnly(locked)
			dropModel()
			local price = Island.NestPrices[id]
			unlockButton:SetText(string.format(Strings.Nest.Unlock, Format.number(price or 0)))
			return
		end

		local dino = if record.dinoId then state.dinos[record.dinoId] else nil
		nestDinoId = record.dinoId
		if dino then
			showOnly(occupied)
			local entry = DinoList.entry(state, dino)
			local style = Rarity.get(entry.rarity)
			if modelSpecies ~= entry.speciesId then
				dropModel()
				model = ModelView.new({
					SpeciesId = entry.speciesId,
					Spin = true,
					Size = UDim2.fromScale(1, 1),
					Parent = modelHolder,
				})
				modelSpecies = entry.speciesId
			end
			nameLabel.Text = entry.name
			traitLabel.Text =
				`{string.format(Strings.Common.Level, entry.level)}  -  {Strings.Rarity[entry.rarity] or entry.rarity}`
			traitLabel.TextColor3 = style.dark
			rateLabel.Text = string.format(Strings.Nest.Producing, Format.rate(entry.rate))
			updateStored()
			return
		end

		-- Vazio: dinossauros livres, os que mais rendem primeiro.
		showOnly(empty)
		dropModel()
		clearChoices()
		local free = {}
		for _, entry in DinoList.build(state) do
			if entry.nestId == nil then
				table.insert(free, entry)
			end
		end
		table.sort(free, function(a, b)
			if a.rate ~= b.rate then
				return a.rate > b.rate
			end
			if a.level ~= b.level then
				return a.level > b.level
			end
			return a.id < b.id
		end)
		emptyTitle.Text = if #free == 0 then Strings.Nest.NoDinos else Strings.Nest.ChooseDino
		for position, entry in free do
			if position > MAX_CHOICES then
				break
			end
			local style = Rarity.get(entry.rarity)
			local row = ListRow.new({
				Name = entry.id,
				Title = entry.name,
				Subtitle = `{string.format(Strings.Common.Level, entry.level)} - {string.format(
					Strings.Common.PerSecond,
					Format.rate(entry.rate)
				)}`,
				AccentColor = style.dark,
				ActionsWidth = 130,
				LayoutOrder = position,
				Parent = choices.Instance,
			})
			local view = ModelView.new({ SpeciesId = entry.speciesId, Size = UDim2.fromScale(1, 1), Parent = row.Icon })
			local place: Button.Button
			place = Button.new({
				Name = "Place",
				Text = Strings.Nest.Place,
				Variant = "primary",
				TextSize = Typography.Sizes.Caption,
				Size = UDim2.fromOffset(120, 52),
				Parent = row.Actions,
				OnClick = function()
					local target = nestId
					if target == nil then
						return
					end
					place:SetLoading(true)
					deps.Net:Request(Actions.AssignNest, { dinoId = entry.id, nestId = target }, function()
						place:SetLoading(false)
					end)
				end,
			})
			table.insert(choiceItems, {
				destroy = function()
					place:Destroy()
					view:Destroy()
					row:Destroy()
				end,
			})
		end
	end

	local connections = {
		store:Subscribe("island", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("dinos", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("upgrades", function()
			if shown then
				refresh()
			end
		end),
		store.Ready:Connect(function()
			if shown then
				refresh()
			end
		end),
	}
	-- Reage a level up: pulsa o traitLabel se o dino do ninho subir.
	if deps.GameEvent then
		table.insert(
			connections,
			deps.GameEvent.GameEvent:Connect(function(event: any)
				if shown and event.kind == "levelUp" and event.payload.dinoId == nestDinoId then
					Tween.pop(traitLabel, 1.15)
				end
			end)
		)
	end
	local stopTicker: (() -> ())? = nil

	local self = {} :: NestPanel
	self.Instance = window.Instance

	function self.Show(_, args: { nestId: string }?)
		shown = true
		nestId = if args then args.nestId else nestId
		refresh()
		window:Show()
		if stopTicker == nil then
			stopTicker = Ticker.every(1, updateStored)
		end
	end

	function self.Hide(_)
		shown = false
		window:Hide()
		dropModel()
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
		clearChoices()
		collectButton:Destroy()
		removeButton:Destroy()
		unlockButton:Destroy()
		window:Destroy()
	end

	return self
end

return NestPanel
