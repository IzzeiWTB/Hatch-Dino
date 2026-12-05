--!strict
-- Inventario: grade de dinossauros com filtros por raridade, elemento e favoritos, ordenacao e selecao.
-- Selecionar um cartao habilita o botao Details, que abre a tela Dino Details. So le do Store.
-- Modo Fusao: quando acessado pela tela de fusao, o inventario permite selecionar dinos para merge.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Elements = require(ReplicatedStorage.Shared.Config.Elements)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local NavigationController = require(Client.Controllers.NavigationController)
local Components = UI.Components
local Button = require(Components.Button)
local Card = require(Components.Card)
local ChipRow = require(Components.ChipRow)
local Create = require(Components.Create)
local ScrollList = require(Components.ScrollList)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local DinoList = require(Core.DinoList)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Navigation: any, -- Controllers/NavigationController
	GameEvent: any, -- Controllers/GameEventController
}

export type Inventory = {
	Instance: TextButton,
	Show: (self: Inventory, args: any?) -> (),
	Hide: (self: Inventory) -> (),
	Destroy: (self: Inventory) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Navigation", "GameEvent" }

local ALL = "All"
local PAGE_SIZE = 48
local CELL = UDim2.fromOffset(140, 176)
local BAR_HEIGHT = 56
-- Fracoes da barra inferior, para os botoes caberem lado a lado no celular e no PC. O resumo usa o restante.
local DETAILS_WIDTH = 0.23
local FUSION_WIDTH = 0.17
local SORT_WIDTH = 0.28

local SORT_LEVEL_DESC = "level_desc"
local SORT_LEVEL_ASC = "level_asc"
local SORT_PRODUCTION_DESC = "production_desc"
local SORT_PRODUCTION_ASC = "production_asc"
local SORT_RARITY_DESC = "rarity_desc"
local SORT_NAME = "name"
local SORT_FAVORITES = "favorites"

-- Argumentos de Show quando a tela Fusion pede a escolha de um dino.
export type FusionArgs = {
	mode: "fusion",
	slot: string,
	onSelect: (dinoId: string) -> (),
	canSelect: ((entry: DinoList.Entry) -> boolean)?,
}

local Inventory = {}

local function chipOptions(ids: { string }, names: { [string]: string }): { ChipRow.Option }
	local options: { ChipRow.Option } = { { Id = ALL, Label = Strings.Inventory.All } }
	for _, id in ids do
		table.insert(options, { Id = id, Label = names[id] or id })
	end
	return options
end

function Inventory.new(deps: Dependencies): Inventory
	Create.checkProps("Inventory", deps, VALID_PROPS)
	local store = deps.Store
	local shown = false
	local fusionMode = false
	local fusionOnSelect: ((string) -> ())? = nil
	local fusionCanSelect: ((DinoList.Entry) -> boolean)? = nil
	local rarityFilter: string? = nil
	local elementFilter: string? = nil
	local favoritesOnly = false
	local sortMode = SORT_LEVEL_DESC
	local selectedId: string? = nil
	local limit = PAGE_SIZE
	local cards: { [string]: Card.Card } = {}
	local extras: { Button.Button } = {}
	local rebuild: () -> ()

	local window = Window.new({
		Title = Strings.Screens.Inventory,
		Name = "InventoryWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})
	local content = window.Content

	local rarityRow = ChipRow.new({
		Name = "RarityFilter",
		Options = chipOptions(Rarity.Order :: any, Strings.Rarity),
		Selected = ALL,
		Size = UDim2.new(1, 0, 0, ChipRow.HEIGHT),
		Parent = content,
		OnChanged = function(id: string)
			rarityFilter = if id == ALL then nil else id
			limit = PAGE_SIZE
			if shown then
				rebuild()
			end
		end,
	})
	local elementRow = ChipRow.new({
		Name = "ElementFilter",
		Options = chipOptions(Elements.Order :: any, Strings.Elements),
		Selected = ALL,
		Size = UDim2.new(1, 0, 0, ChipRow.HEIGHT),
		Position = UDim2.fromOffset(0, ChipRow.HEIGHT + Spacing.Space.SM),
		Parent = content,
		OnChanged = function(id: string)
			elementFilter = if id == ALL then nil else id
			limit = PAGE_SIZE
			if shown then
				rebuild()
			end
		end,
	})

	local filtersHeight = (ChipRow.HEIGHT + Spacing.Space.SM) * 2
	local grid = ScrollList.new({
		Name = "Grid",
		Grid = true,
		CellSize = CELL,
		Size = UDim2.new(1, 0, 1, -(filtersHeight + BAR_HEIGHT + Spacing.Space.SM)),
		Position = UDim2.fromOffset(0, filtersHeight),
		Parent = content,
	})

	local message = Create.Label({
		Name = "Message",
		Size = UDim2.new(0.8, 0, 0, 80),
		Position = UDim2.new(0.5, 0, 0, filtersHeight + 40),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		TextWrapped = true,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		Visible = false,
		Parent = content,
	})

	local bar: Frame = Create.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	})
	local summary = Create.Label({
		Name = "Summary",
		Size = UDim2.new(1 - DETAILS_WIDTH - FUSION_WIDTH - SORT_WIDTH, -Spacing.Space.SM, 1, 0),
		Text = "",
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = bar,
	})
	local sortButton = Button.new({
		Name = "Sort",
		Text = Strings.Inventory.SortLevelDesc,
		Variant = "ghost",
		TextSize = Typography.Sizes.Caption,
		Size = UDim2.new(SORT_WIDTH, -Spacing.Space.SM, 0, BAR_HEIGHT),
		Position = UDim2.new(1 - DETAILS_WIDTH - FUSION_WIDTH, -Spacing.Space.SM, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			if sortMode == SORT_LEVEL_DESC then
				sortMode = SORT_LEVEL_ASC
			elseif sortMode == SORT_LEVEL_ASC then
				sortMode = SORT_PRODUCTION_DESC
			elseif sortMode == SORT_PRODUCTION_DESC then
				sortMode = SORT_PRODUCTION_ASC
			elseif sortMode == SORT_PRODUCTION_ASC then
				sortMode = SORT_RARITY_DESC
			elseif sortMode == SORT_RARITY_DESC then
				sortMode = SORT_NAME
			elseif sortMode == SORT_NAME then
				sortMode = SORT_FAVORITES
			else
				sortMode = SORT_LEVEL_DESC
			end
			rebuild()
		end,
	})
	local fusionButton = Button.new({
		Name = "Fusion",
		Text = Strings.Common.Fusion,
		Variant = "info",
		TextSize = Typography.Sizes.Caption,
		Size = UDim2.new(FUSION_WIDTH, -Spacing.Space.SM, 0, BAR_HEIGHT),
		Position = UDim2.new(1 - DETAILS_WIDTH, -Spacing.Space.SM, 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			deps.Navigation:Open(NavigationController.ScreenIds.Fusion)
		end,
	})
	local detailsButton = Button.new({
		Name = "Details",
		Text = Strings.Inventory.Details,
		Variant = "primary",
		TextSize = Typography.Sizes.Caption,
		Size = UDim2.new(DETAILS_WIDTH, 0, 0, BAR_HEIGHT),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			local id = selectedId
			if id then
				deps.Navigation:Open(NavigationController.ScreenIds.DinoDetails, { dinoId = id })
			end
		end,
	})
	detailsButton:SetEnabled(false)

	local function setFusionMode(args: FusionArgs?)
		fusionMode = args ~= nil
		fusionOnSelect = if args then args.onSelect else nil
		fusionCanSelect = if args then args.canSelect else nil
		fusionButton.Instance.Visible = args == nil
		window:SetTitle(if args then `{Strings.Screens.Fusion} - Slot {args.slot}` else Strings.Screens.Inventory)
	end

	local function clearGrid()
		for _, card in cards do
			card:Destroy()
		end
		cards = {}
		for _, button in extras do
			button:Destroy()
		end
		extras = {}
		grid:Clear()
	end

	local function sortEntries(entries: { DinoList.Entry }): { DinoList.Entry }
		if sortMode == SORT_LEVEL_DESC then
			return DinoList.sortByLevel(entries, true)
		elseif sortMode == SORT_LEVEL_ASC then
			return DinoList.sortByLevel(entries, false)
		elseif sortMode == SORT_PRODUCTION_DESC then
			return DinoList.sortByProduction(entries, true)
		elseif sortMode == SORT_PRODUCTION_ASC then
			return DinoList.sortByProduction(entries, false)
		elseif sortMode == SORT_RARITY_DESC then
			local result = table.clone(entries)
			table.sort(result, function(a, b)
				local rankA, rankB = Rarity.rank(a.rarity), Rarity.rank(b.rarity)
				if rankA ~= rankB then
					return rankA > rankB
				end
				if a.level ~= b.level then
					return a.level > b.level
				end
				return a.id < b.id
			end)
			return result
		elseif sortMode == SORT_NAME then
			return DinoList.sortByName(entries)
		elseif sortMode == SORT_FAVORITES then
			local result = table.clone(entries)
			table.sort(result, function(a, b)
				if a.favorite ~= b.favorite then
					return a.favorite
				end
				if a.level ~= b.level then
					return a.level > b.level
				end
				return a.id < b.id
			end)
			return result
		end
		return entries
	end

	local function showMessage(text: string?, actionText: string?, action: (() -> ())?)
		message.Visible = text ~= nil
		message.Text = text or ""
		local old = message:FindFirstChild("Action")
		if old then
			old:Destroy()
		end
		if actionText and action then
			local button = Button.new({
				Name = "Action",
				Text = actionText,
				Variant = "secondary",
				Size = UDim2.fromOffset(220, Spacing.TouchMin),
				Position = UDim2.new(0.5, 0, 1, Spacing.Space.MD),
				AnchorPoint = Vector2.new(0.5, 0),
				Parent = message,
				OnClick = action,
			})
			table.insert(extras, button)
		end
	end

	local function refreshSummary(visible: number, total: number)
		local id = selectedId
		local state = store:GetState()
		local dino = if id and state then state.dinos[id] else nil
		if dino then
			summary.Text = string.format(Strings.Inventory.Selected, DinoList.speciesInfo(dino.speciesId).name)
		elseif visible == total then
			summary.Text = string.format(Strings.Inventory.Count, total)
		else
			summary.Text = string.format(Strings.Inventory.CountFiltered, visible, total)
		end
		local sortLabels = {
			[SORT_LEVEL_DESC] = Strings.Inventory.SortLevelDesc,
			[SORT_LEVEL_ASC] = Strings.Inventory.SortLevelAsc,
			[SORT_PRODUCTION_DESC] = Strings.Inventory.SortProductionDesc,
			[SORT_PRODUCTION_ASC] = Strings.Inventory.SortProductionAsc,
			[SORT_RARITY_DESC] = Strings.Inventory.SortRarity,
			[SORT_NAME] = Strings.Inventory.SortName,
			[SORT_FAVORITES] = Strings.Common.FavoriteFilter,
		}
		sortButton:SetText(sortLabels[sortMode] or sortMode)
		detailsButton:SetEnabled(dino ~= nil and not fusionMode)
	end

	local function choose(id: string)
		selectedId = id
		for cardId, card in cards do
			card:SetSelected(cardId == id)
		end
		local state = store:GetState()
		local total = if state then #DinoList.build(state) else 0
		refreshSummary(total, total)
	end

	rebuild = function()
		clearGrid()
		local state = store:GetState()
		if state == nil then
			grid.Instance.Visible = false
			showMessage(Strings.Inventory.Loading)
			refreshSummary(0, 0)
			return
		end
		local all = DinoList.build(state)
		if selectedId and state.dinos[selectedId] == nil then
			selectedId = nil
		end
		if #all == 0 then
			grid.Instance.Visible = false
			showMessage(Strings.Inventory.Empty, Strings.Inventory.GoHatch, function()
				deps.Navigation:Open(NavigationController.ScreenIds.Hatch)
			end)
			refreshSummary(0, 0)
			return
		end

		-- Aplicar filtros
		local filtered = DinoList.filter(all, {
			rarity = rarityFilter,
			element = elementFilter,
			favoritesOnly = favoritesOnly,
		})
		local canSelect = fusionCanSelect
		if canSelect then
			local allowed = {}
			for _, entry in filtered do
				if canSelect(entry) then
					table.insert(allowed, entry)
				end
			end
			filtered = allowed
		end
		filtered = sortEntries(filtered)

		if #filtered == 0 then
			grid.Instance.Visible = false
			showMessage(Strings.Inventory.EmptyFilter, Strings.Inventory.ClearFilters, function()
				rarityFilter = nil
				elementFilter = nil
				favoritesOnly = false
				rarityRow:SetSelected(ALL)
				elementRow:SetSelected(ALL)
				rebuild()
			end)
			refreshSummary(0, #all)
			return
		end

		grid.Instance.Visible = true
		showMessage(nil)
		for index, entry in filtered do
			if index > limit then
				break
			end
			local card = Card.new({
				Name = entry.id,
				Title = entry.name,
				Subtitle = `{string.format(Strings.Common.Level, entry.level)} - {Strings.Elements[entry.element] or entry.element}`,
				Rarity = entry.rarity,
				SpeciesId = entry.speciesId,
				Size = CELL,
				LayoutOrder = index,
				Parent = grid.Instance,
				OnClick = function()
					local onSelect = fusionOnSelect
					if fusionMode and onSelect then
						-- Escolhido: devolve o dino e volta para a tela de fusao que pediu.
						onSelect(entry.id)
						deps.Navigation:Back()
					else
						choose(entry.id)
					end
				end,
			})
			card:SetBadge(if entry.nestId then "N" else nil)
			card:SetFavorite(entry.favorite)
			card:SetSelected(entry.id == selectedId)
			cards[entry.id] = card
		end
		if #filtered > limit then
			local more = Button.new({
				Name = "ShowMore",
				Text = Strings.Inventory.ShowMore,
				Variant = "info",
				Size = CELL,
				LayoutOrder = limit + 1,
				Parent = grid.Instance,
				OnClick = function()
					limit += PAGE_SIZE
					rebuild()
				end,
			})
			table.insert(extras, more)
		end
		refreshSummary(#filtered, #all)
	end

	local connections = {
		store:Subscribe("dinos", function()
			if shown then
				rebuild()
			end
		end),
		store:Subscribe("upgrades", function()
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
	-- Reage a level up: atualiza diretamente o card do dino (sem rebuild completo).
	if deps.GameEvent then
		table.insert(
			connections,
			deps.GameEvent.GameEvent:Connect(function(event: any)
				if shown and event.kind == "levelUp" then
					local card = cards[event.payload.dinoId]
					if card and event.payload.level then
						local state = store:GetState()
						local dino = state and state.dinos[event.payload.dinoId]
						if dino then
							local info = DinoList.speciesInfo(dino.speciesId)
							local element = Strings.Elements[info.element] or info.element
							card:SetSubtitle(`{string.format(Strings.Common.Level, event.payload.level)} - {element}`)
						end
					end
				end
			end)
		)
	end

	local self = {} :: Inventory
	self.Instance = window.Instance

	function self.Show(_, args: any?)
		shown = true
		setFusionMode(if type(args) == "table" and args.mode == "fusion" then args else nil)
		rebuild()
		window:Show()
	end

	function self.Hide(_)
		shown = false
		setFusionMode(nil)
		window:Hide()
	end

	function self.Destroy(_)
		shown = false
		for _, connection in connections do
			connection:Disconnect()
		end
		clearGrid()
		rarityRow:Destroy()
		elementRow:Destroy()
		sortButton:Destroy()
		detailsButton:Destroy()
		fusionButton:Destroy()
		window:Destroy()
	end

	return self
end

return Inventory
