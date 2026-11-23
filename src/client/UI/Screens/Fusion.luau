--!strict
-- Tela de Fusao: combina dois dinossauros da mesma especie para gerar um com pontos
-- individuais redistribuidos e uma mutacao aleatoria.
-- GDD secao 5 (inventario) + feature adicional.
-- Navegacao: aberta pelo inventario ou pelos detalhes de um dino.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local StatFormula = require(ReplicatedStorage.Shared.Config.StatFormula)
local Types = require(ReplicatedStorage.Shared.Types)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Components = UI.Components
local Button = require(Components.Button)
local Card = require(Components.Card)
local Create = require(Components.Create)
local ModelView = require(Components.ModelView)
local ProgressBar = require(Components.ProgressBar)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Tween = require(Core.Tween)
local DinoList = require(Core.DinoList)
local Format = require(Core.Format)
local Selectors = require(Core.Selectors)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	GameEvent: any, -- Controllers/GameEventController (para reagir a eventos)
}

export type FusionScreen = {
	Instance: TextButton,
	Show: (self: FusionScreen, args: { dinoId: string? }?) -> (),
	Hide: (self: FusionScreen) -> (),
	Destroy: (self: FusionScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "GameEvent" }

local FUSION_COST = 250
local DINO_SIZE = UDim2.fromOffset(140, 180)
local CARD_GAP = Spacing.Space.SM

local FusionScreen = {}

local MUTATION_NAMES = {
	balanced = "Balanced",
	strong_hp = "High HP",
	strong_atk = "High Atk",
	strong_def = "High Def",
	strong_spd = "High Spd",
	elite = "Elite",
	ancient = "Ancient",
	swift = "Swift",
}

local function textLabel(name: string, parent: Instance, order: number, props: { [string]: any }): TextLabel
	local merged: { [string]: any } = {
		Name = name,
		Size = UDim2.new(1, 0, 0, 24),
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		Parent = parent,
	}
	for key, value in props do
		merged[key] = value
	end
	return Create.Label(merged)
end

function FusionScreen.new(deps: Dependencies): FusionScreen
	Create.checkProps("FusionScreen", deps, VALID_PROPS)
	local store = deps.Store
	local shown = false
	local sortMode = SORT_LEVEL_DESC
	local selectedA: string? = nil
	local selectedB: string? = nil
	local busy = false
	local fusionResult: (Types.DinoRecord?) = nil
	local flashCallback: () -> () = nil -- limpa o flash timer

	local window = Window.new({
		Title = Strings.Screens.Fusion,
		Name = "FusionWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Back()
		end,
	})

	local content = window.Content

	-- Barra superior com botao voltar
	local bar: Frame = Create.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, 44),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	})
	local backBtn = Button.new({
		Name = "Back",
		Text = Strings.Common.Back,
		Variant = "ghost",
		Size = UDim2.fromOffset(100, 36),
		Position = UDim2.new(0, Spacing.Space.SM, 0, 0),
		Parent = bar,
		OnClick = function()
			deps.Navigation:Back()
		end,
	})

	-- Layout principal: slots A | + | slots B
	local mainLayout = Create.new("UIListLayout", {
		Name = "MainList",
		Padding = UDim.new(0, CARD_GAP),
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = content,
	})

	-- Container central (espacador + custo)
	local centerFrame = Create.new("Frame", {
		Name = "Center",
		Size = UDim2.new(0, 80, 1, -44),
		BackgroundTransparency = 1,
		LayoutOrder = 2,
		Parent = content,
	})
	local centerLayout = Create.new("UIListLayout", {
		Padding = UDim.new(0, 8),
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = centerFrame,
	})
	local plusLabel = Create.Label({
		Name = "Plus",
		Size = UDim2.new(1, 0, 0, 40),
		Text = "+",
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Title,
		TextColor3 = Colors.TextMuted,
		LayoutOrder = 1,
		Parent = centerFrame,
	})
	local costLabel = Create.Label({
		Name = "Cost",
		Size = UDim2.new(1, 0, 0, 24),
		Text = string.format("%d Gems", FUSION_COST),
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.Gems,
		LayoutOrder = 2,
		Parent = centerFrame,
	})

	-- Area dos slots A e B
	local slotAContainer = Create.new("Frame", {
		Name = "SlotA",
		Size = UDim2.new(0, 0, 1, -44),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		Parent = content,
	})
	local slotAList = Create.new("UIListLayout", {
		Padding = UDim.new(0, 4),
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = slotAContainer,
	})

	local slotBContainer = Create.new("Frame", {
		Name = "SlotB",
		Size = UDim2.new(0, 0, 1, -44),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		LayoutOrder = 3,
		Parent = content,
	})
	local slotBList = Create.new("UIListLayout", {
		Padding = UDim.new(0, 4),
		FillDirection = Enum.FillDirection.Vertical,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Parent = slotBContainer,
	})

	-- Resultado
	local resultFrame = Create.new("Frame", {
		Name = "Result",
		Size = UDim2.fromOffset(140, 200),
		BackgroundColor3 = Colors.PanelAlt,
		BorderSizePixel = 0,
		LayoutOrder = 4,
		Parent = content,
		Visible = false,
	}, { Create.Corner(Spacing.Radius.MD) })
	local resultLabel = Create.Label({
		Name = "ResultLabel",
		Size = UDim2.new(1, 0, 0, 24),
		Text = "",
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.Text,
		LayoutOrder = 1,
		Parent = resultFrame,
	})

	-- Botao de fusao
	local fuseButton = Button.new({
		Name = "Fuse",
		Text = Strings.Common.FusionReady,
		Variant = "primary",
		Size = UDim2.fromOffset(160, 40),
		Position = UDim2.fromScale(0.5, 1),
		AnchorPoint = Vector2.new(0.5, 1),
		LayoutOrder = 5,
		Parent = content,
		OnClick = function()
			if busy or selectedA == nil or selectedB == nil then
				return
			end
			busy = true
			fuseButton:SetLoading(true)
			deps.Net:Request(Actions.MergeDinos, { dinoAId = selectedA, dinoBId = selectedB }, function(result: any)
				busy = false
				fuseButton:SetLoading(false)
				if result.ok then
					fusionResult = result.data.dino
					refresh()
					-- Flash effect
					local flashFrame = Create.new("Frame", {
						Name = "Flash",
						Size = UDim2.fromScale(1, 1),
						BackgroundColor3 = Colors.Primary,
						BackgroundTransparency = 0,
						BorderSizePixel = 0,
						Parent = window.Instance,
						ZIndex = 100,
					}, { Create.Corner(0) })
					local function clearFlash()
						if flashCallback then
							flashCallback = nil
							flashFrame:Destroy()
						end
					end
					flashCallback = clearFlash
					local elapsed = 0
					local function step(dt: number)
						elapsed += dt
						if elapsed > 0.6 then
							clearFlash()
							RunService.Heartbeat:Unstep(step)
						else
							local alpha = 1 - (elapsed / 0.6)
							flashFrame.BackgroundTransparency = 1 - alpha
						end
					end
					RunService.Heartbeat:step(step)
					flashCallback = clearFlash
				else
					local errorStrings = {
						[ErrorCodes.SAME_SPECIES_REQUIRED] = Strings.Errors.SAME_SPECIES_REQUIRED,
						[ErrorCodes.DINO_IN_NEST_MERGE] = Strings.Errors.DINO_IN_NEST_MERGE,
						[ErrorCodes.MAX_LEVEL_MERGE] = Strings.Errors.MAX_LEVEL_MERGE,
						[ErrorCodes.INSUFFICIENT_GEMS_MERGE] = Strings.Errors.INSUFFICIENT_GEMS_MERGE,
					}
					local msg = errorStrings[result.code] or result.code
					deps.Store:Emit("toast", { text = msg, type = "error" })
				end
			end)
		end,
	})

	-- Prompt para selecionar dinos
	local selectPrompt = Button.new({
		Name = "SelectDino",
		Text = Strings.Common.SelectDino,
		Variant = "secondary",
		Size = UDim2.fromOffset(140, 36),
		LayoutOrder = 1,
		Parent = slotAContainer,
		OnClick = function()
			openSelectionPicker("A")
		end,
	})

	local slotBLabel = Create.Label({
		Name = "SlotBLabel",
		Size = UDim2.new(1, 0, 0, 20),
		Text = "Slot B",
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
		LayoutOrder = 0,
		Parent = slotBContainer,
	})

	local slotAPrompt: Button.Button
	local slotAInfo: { frame: Frame, nameLabel: TextLabel }? = nil
	local slotBInfo: { frame: Frame, nameLabel: TextLabel }? = nil
	local slotBModel: ModelView.ModelView? = nil

	local function buildDinoSlot(parent: Instance, dinoId: string?, order: number): { frame: Frame, nameLabel: TextLabel }?
		local frame = Create.new("Frame", {
			Name = "DinoSlot",
			Size = DINO_SIZE,
			BackgroundColor3 = Colors.Panel,
			BorderSizePixel = 0,
			LayoutOrder = order,
			Parent = parent,
		}, { Create.Corner(Spacing.Radius.MD), Create.Stroke(Colors.PanelStroke, 1) })

		local nameLabel = Create.Label({
			Name = "Name",
			Size = UDim2.new(1, -Spacing.Space.XS, 0, 22),
			Position = UDim2.new(0, Spacing.Space.XS, 0, 4),
			Text = "",
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = Colors.Text,
			LayoutOrder = 0,
			Parent = frame,
		})
		return { frame = frame, nameLabel = nameLabel }
	end

	local function renderSlotA()
		if slotAInfo then
			slotAInfo.frame:Destroy()
			slotAInfo = nil
		end
		if selectedA then
			local state = store:GetState()
			local dino = state and state.dinos[selectedA]
			if dino then
				local entry = DinoList.entry(state :: Types.PublicState, dino)
				local info = buildDinoSlot(slotAContainer, selectedA, 1)
				slotAInfo = info
				info.nameLabel.Text = `{entry.name} Lv{entry.level}`
				local style = Rarity.get(entry.rarity)
				info.frame.BackgroundColor3 = Colors.PanelAlt
				-- Favorite indicator
				if entry.favorite then
					Create.Stroke(style.color, 2).Parent = info.frame
				else
					Create.Stroke(style.dark, 1).Parent = info.frame
				end
			end
		else
			selectPrompt.Instance.Visible = true
		end
	end

	local function renderSlotB()
		if slotBInfo then
			slotBInfo.frame:Destroy()
			slotBInfo = nil
		end
		if slotBModel then
			slotBModel:Destroy()
			slotBModel = nil
		end
		if selectedB then
			local state = store:GetState()
			local dino = state and state.dinos[selectedB]
			if dino then
				local entry = DinoList.entry(state :: Types.PublicState, dino)
				local info = buildDinoSlot(slotBContainer, selectedB, 1)
				slotBInfo = info
				info.nameLabel.Text = `{entry.name} Lv{entry.level}`
				local style = Rarity.get(entry.rarity)
				info.frame.BackgroundColor3 = Colors.PanelAlt
				if entry.favorite then
					Create.Stroke(style.color, 2).Parent = info.frame
				else
					Create.Stroke(style.dark, 1).Parent = info.frame
				end
				-- Mini model preview
				slotBModel = ModelView.new({
					SpeciesId = entry.speciesId,
					Size = UDim2.new(1, -8, 0, 100),
					Position = UDim2.new(0, 4, 0, 24),
					Spin = true,
					Parent = slotBContainer,
				})
			end
		end
	end

	local function renderResult()
		if fusionResult then
			resultFrame.Visible = true
			local state = store:GetState()
			local info = DinoList.speciesInfo(fusionResult.speciesId)
			resultLabel.Text = `{info.name} Lv{fusionResult.level}`
			if fusionResult.mutationId then
				local mutation = StatFormula.Mutations[fusionResult.mutationId]
				if mutation then
					resultLabel.Text += `\n{MUTATION_NAMES[fusionResult.mutationId] or fusionResult.mutationId}`
					resultLabel.TextColor3 = Colors.Epic
				end
			end
		else
			resultFrame.Visible = false
		end
	end

	local function updateFuseButton()
		if selectedA and selectedB then
			local state = store:GetState()
			local dinoA = state and state.dinos[selectedA]
			local dinoB = state and state.dinos[selectedB]
			local canFuse = dinoA ~= nil
				and dinoB ~= nil
				and dinoA.speciesId == dinoB.speciesId
				and dinoA.nestId == nil
				and dinoB.nestId == nil
				and dinoA.level < Economy.MaxLevel
				and dinoB.level < Economy.MaxLevel
				and (state :: Types.PublicState).wallet.gems >= FUSION_COST
			fuseButton:SetEnabled(canFuse and not busy)
			fuseButton.Instance.Visible = true
			costLabel.TextColor3 = if canFuse then Colors.Gems else Colors.Danger
		else
			fuseButton:SetEnabled(false)
			fuseButton.Instance.Visible = true
			costLabel.TextColor3 = Colors.TextMuted
		end
	end

	local function refresh()
		local state = store:GetState()
		if not state then
			return
		end

		renderSlotA()
		renderSlotB()
		renderResult()
		updateFuseButton()
	end

	local function openSelectionPicker(slot: string)
		deps.Navigation:Open("Inventory", {
			mode = "fusion",
			slot = slot,
			onSelect = function(dinoId: string)
				if slot == "A" then
					selectedA = dinoId
					selectedB = nil -- resetar B para forcar revalidacao
					fusionResult = nil
				else
					selectedB = dinoId
				end
				refresh()
			end,
		})
	end

	local connections = {
		store:Subscribe("dinos", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("wallet", function()
			if shown then
				refresh()
			end
		end),
		-- Reage a level up: pulsa o slot do dino que subiu de nivel.
		deps.GameEvent.GameEvent:Connect(function(event: any)
			if event.kind == "levelUp" then
				if event.payload.dinoId == selectedA and slotAInfo then
					Tween.pop(slotAInfo.nameLabel, 1.15)
				end
				if event.payload.dinoId == selectedB and slotBInfo then
					Tween.pop(slotBInfo.nameLabel, 1.15)
				end
			end
		end),
	}

	local self = {} :: FusionScreen
	self.Instance = window.Instance

	function self.Show(_, args: { dinoId: string? }?)
		shown = true
		selectedA = if args and args.dinoId then args.dinoId else nil
		selectedB = nil
		fusionResult = nil
		busy = false
		fuseButton:SetEnabled(false)
		resultFrame.Visible = false
		refresh()
		window:Show()
	end

	function self.Hide(_)
		shown = false
		if flashCallback then
			flashCallback()
			flashCallback = nil
		end
		window:Hide()
	end

	function self.Destroy(_)
		self:Hide()
		for _, connection in connections do
			connection:Disconnect()
		end
		selectPrompt:Destroy()
		fuseButton:Destroy()
		backBtn:Destroy()
		window:Destroy()
	end

	return self
end

return FusionScreen
