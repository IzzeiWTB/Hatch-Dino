--!strict
-- Tela principal do DinoDex: grade com especies descobertas e silhuetas.
-- Nao contem logica de jogo; so renderiza o estado do Store.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent

local Species = require(ReplicatedStorage.Shared.Config.Species)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Button = require(Components.Button)
local Card = require(Components.Card)
local ChipRow = require(Components.ChipRow)
local Create = require(Components.Create)
local NavigationController = require(Client.Controllers.NavigationController)
local ProgressBar = require(Components.ProgressBar)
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

export type DinoDexScreen = {
	Instance: TextButton,
	Show: (self: DinoDexScreen, args: any?) -> (),
	Hide: (self: DinoDexScreen) -> (),
	Destroy: (self: DinoDexScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast" }

-- Medidas da tela. Alturas fixas para o cabecalho e os filtros; a grade ocupa o resto.
local HEADER_HEIGHT = 52
local FILTER_HEIGHT = ChipRow.HEIGHT
local FILTERS_HEIGHT = FILTER_HEIGHT * 2 + Spacing.Space.SM
local GRID_TOP = HEADER_HEIGHT + Spacing.Space.SM + FILTERS_HEIGHT + Spacing.Space.SM

-- Celula da grade: mesma proportion da carta de dinossauro do inventario.
local CELL_SIZE = UDim2.fromOffset(140, 176)
local CELL_GAP = Spacing.Space.SM

local DinoDexScreen = {}

function DinoDexScreen.new(deps: Dependencies): DinoDexScreen
	Create.checkProps("DinoDexScreen", deps, VALID_PROPS)

	local window = Window.new({
		Title = Strings.Dex.Title,
		Name = "DinoDexWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local content = window.Content
	local root: Frame = Create.new("Frame", {
		Name = "DexRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	})

	-- Cabecalho: progresso + botao recompensas. As pecas sao posicionadas na mao (o cabecalho
	-- nao tem UIListLayout), entao cada uma ocupa a sua fatia.
	local header = Create.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = root,
	})

	local progressText = Create.Label({
		Name = "Progress",
		Size = UDim2.fromOffset(90, HEADER_HEIGHT),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		Text = string.format(Strings.Dex.Discovered, 0, #Species.List),
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextPrimary,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = header,
	})

	local progressBar = ProgressBar.new({
		Name = "ProgressBar",
		Parent = header,
		Size = UDim2.new(1, -220, 0, 24),
		Position = UDim2.fromOffset(100, HEADER_HEIGHT / 2),
		AnchorPoint = Vector2.new(0, 0.5),
	})

	Button.new({
		Name = "Rewards",
		Text = Strings.Dex.Rewards,
		Variant = "info",
		Size = UDim2.fromOffset(110, 36),
		Position = UDim2.new(1, -110, 0, 8),
		Parent = header,
		OnClick = function()
			deps.Navigation:Open(NavigationController.ScreenIds.DinoDexRewards)
		end,
	})

	-- Filtros: elementos em cima, raridades embaixo.
	local filters = Create.new("Frame", {
		Name = "Filters",
		Size = UDim2.new(1, 0, 0, FILTERS_HEIGHT),
		Position = UDim2.fromOffset(0, HEADER_HEIGHT + Spacing.Space.SM),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = root,
	})

	local selectedElement = "all"
	local selectedRarity = "all"

	-- Declarada antes do uso: os chips chamam onFilterChanged, que precisa de renderGrid.
	local renderGrid: () -> ()

	local function onFilterChanged()
		renderGrid()
	end

	ChipRow.new({
		Name = "ElementFilter",
		Parent = filters,
		Size = UDim2.new(1, 0, 0, FILTER_HEIGHT),
		Position = UDim2.fromOffset(0, 0),
		Options = {
			{ Id = "all", Label = Strings.Dex.FilterElement },
			{ Id = "Fire", Label = "Fire" },
			{ Id = "Water", Label = "Water" },
			{ Id = "Nature", Label = "Nature" },
			{ Id = "Earth", Label = "Earth" },
		},
		Selected = "all",
		OnChanged = function(selected)
			selectedElement = selected
			onFilterChanged()
		end,
	})

	ChipRow.new({
		Name = "RarityFilter",
		Parent = filters,
		Size = UDim2.new(1, 0, 0, FILTER_HEIGHT),
		Position = UDim2.fromOffset(0, FILTER_HEIGHT + Spacing.Space.SM),
		Options = {
			{ Id = "all", Label = Strings.Dex.FilterRarity },
			{ Id = "Common", Label = "Common" },
			{ Id = "Rare", Label = "Rare" },
			{ Id = "Epic", Label = "Epic" },
			{ Id = "Legendary", Label = "Legendary" },
		},
		Selected = "all",
		OnChanged = function(selected)
			selectedRarity = selected
			onFilterChanged()
		end,
	})

	-- Grade de especies.
	local grid = ScrollList.new({
		Name = "SpeciesGrid",
		Grid = true,
		CellSize = CELL_SIZE,
		CellPadding = CELL_GAP,
		Size = UDim2.new(1, 0, 1, -GRID_TOP),
		Position = UDim2.fromOffset(0, GRID_TOP),
		Parent = root,
	})

	-- Silhueta de especie ainda nao descoberta: circulo neutro, sem cor de raridade.
	local function buildSilhouette(parent: Instance, name: string, order: number): Frame
		local tile = Create.new("Frame", {
			Name = name,
			Size = CELL_SIZE,
			BackgroundColor3 = Colors.Panel,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = parent,
		}, {
			Create.Corner(Spacing.Radius.MD),
			Create.Stroke(Colors.Border, Spacing.Stroke.Normal),
		})

		local silhouette = Create.new("Frame", {
			Name = "Silhouette",
			Size = UDim2.fromScale(0.6, 0.6),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 0.6,
			BackgroundColor3 = Colors.TextDisabled,
			BorderSizePixel = 0,
			Parent = tile,
		}, { Create.Corner(Spacing.Radius.Pill) })

		Create.Label({
			Name = "Question",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "?",
			Font = Typography.Fonts.Display,
			TextSize = Typography.Sizes.Title,
			TextColor3 = Colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Center,
		}).Parent =
			silhouette

		return tile
	end

	local function renderCell(parent: Instance, speciesId: string, discovered: boolean, order: number): Instance?
		local species = Species.ById[speciesId]
		if species == nil then
			return nil
		end

		if not discovered then
			return buildSilhouette(parent, speciesId, order)
		end

		local card = Card.new({
			Name = speciesId,
			Parent = parent,
			Size = CELL_SIZE,
			LayoutOrder = order,
			Title = species.name,
			Rarity = species.rarity,
			SpeciesId = speciesId,
			OnClick = function()
				deps.Navigation:Open(NavigationController.ScreenIds.DinoDexDetails, {
					speciesId = speciesId,
				})
			end,
		})

		return card.Instance
	end

	renderGrid = function()
		grid:Clear()

		local state = deps.Store:GetState()
		local discovered = state.dex and state.dex.discovered or {}

		local order = 0
		for _, species in Species.List do
			if selectedElement ~= "all" and species.element ~= selectedElement then
				continue
			end
			if selectedRarity ~= "all" and species.rarity ~= selectedRarity then
				continue
			end
			order += 1
			renderCell(grid.Instance, species.id, discovered[species.id] == true, order)
		end
	end

	local function refresh()
		local state = deps.Store:GetState()
		local dex = state.dex or { discovered = {}, unlocked = {}, rewardsClaimed = {} }
		local discovered = dex.discovered
		local count = 0
		for _ in discovered do
			count += 1
		end
		progressText.Text = string.format(Strings.Dex.Discovered, count, #Species.List)
		progressBar:SetValue(count / #Species.List)
		renderGrid()
	end

	local function onStateChanged(_key: string)
		refresh()
	end

	local storeConnection = deps.Store:Subscribe("dex", onStateChanged)
	local walletConnection = deps.Store:Subscribe("wallet", onStateChanged)

	local function show(_args: any?)
		window:Show()
		refresh()
	end

	local function hide()
		window:Hide()
	end

	local function destroy()
		storeConnection:Disconnect()
		walletConnection:Disconnect()
		window:Destroy()
	end

	return { Instance = window.Instance, Show = show, Hide = hide, Destroy = destroy } :: DinoDexScreen
end

return DinoDexScreen
