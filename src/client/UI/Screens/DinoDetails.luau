--!strict
-- Detalhes de um dinossauro: modelo 3D, nivel e XP, atributos (Stats.derive), producao (Production.rate)
-- e botoes para colocar no ninho ou retirar. Os numeros vem de DinoList, que usa as formulas compartilhadas.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Client = UI.Parent
local Core = Client.Core

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local StatFormula = require(ReplicatedStorage.Shared.Config.StatFormula)
local Types = require(ReplicatedStorage.Shared.Types)
local Xp = require(ReplicatedStorage.Shared.Modules.Xp)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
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
local Selectors = require(Core.Selectors)

export type Dependencies = {
	Parent: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: any, -- Controllers/NavigationController
	GameEvent: any, -- Controllers/GameEventController (para reagir a eventos)
}

export type DinoDetails = {
	Instance: TextButton,
	Show: (self: DinoDetails, args: { dinoId: string }?) -> (),
	Hide: (self: DinoDetails) -> (),
	Destroy: (self: DinoDetails) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "GameEvent" }
local BAR_HEIGHT = Spacing.TouchMin
local ROW_HEIGHT = 36

local STAT_ROWS = {
	{ key = "hp", label = Strings.DinoDetails.StatHp },
	{ key = "attack", label = Strings.DinoDetails.StatAttack },
	{ key = "defense", label = Strings.DinoDetails.StatDefense },
	{ key = "speed", label = Strings.DinoDetails.StatSpeed },
}

local MUTATION_DISPLAY_NAMES = {
	balanced = "Balanced",
	strong_hp = "High HP",
	strong_atk = "High Attack",
	strong_def = "High Defense",
	strong_spd = "High Speed",
	elite = "Elite",
	ancient = "Ancient",
	swift = "Swift",
}
local DinoDetails = {}

local function textLabel(name: string, parent: Instance, order: number, props: { [string]: any }): TextLabel
	local merged: { [string]: any } = {
		Name = name,
		Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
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

function DinoDetails.new(deps: Dependencies): DinoDetails
	Create.checkProps("DinoDetails", deps, VALID_PROPS)
	local store = deps.Store
	local shown = false
	local dinoId: string? = nil
	local picking = false
	local pickerButtons: { Button.Button } = {}
	local refresh: () -> ()

	local window = Window.new({
		Title = Strings.Screens.DinoDetails,
		Name = "DinoDetailsWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})
	local content = window.Content

	-- Coluna esquerda: modelo. Coluna direita: informacoes ou escolha de ninho.
	local left: Frame = Create.new("Frame", {
		Name = "Left",
		Size = UDim2.new(0.42, -Spacing.Space.SM, 1, -(BAR_HEIGHT + Spacing.Space.MD)),
		BackgroundColor3 = Colors.PanelAlt,
		BorderSizePixel = 0,
		Parent = content,
	}, { Create.Corner(Spacing.Radius.MD) })
	local model: ModelView.ModelView? = nil

	local info = ScrollList.new({
		Name = "Info",
		Size = UDim2.new(0.58, -Spacing.Space.SM, 1, -(BAR_HEIGHT + Spacing.Space.MD)),
		Position = UDim2.fromScale(0.42, 0),
		Parent = content,
	})
	local picker = ScrollList.new({
		Name = "Picker",
		Size = UDim2.new(0.58, -Spacing.Space.SM, 1, -(BAR_HEIGHT + Spacing.Space.MD)),
		Position = UDim2.fromScale(0.42, 0),
		Parent = content,
	})
	picker.Instance.Visible = false

	local nameLabel = textLabel("Name", info.Instance, 1, {
		Size = UDim2.new(1, 0, 0, 44),
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Title,
	})
	local traitLabel = textLabel("Traits", info.Instance, 2, { Font = Typography.Fonts.Strong })
	local levelLabel = textLabel("Level", info.Instance, 3, { Font = Typography.Fonts.Heading })
	local xpBar = ProgressBar.new({
		Name = "XpBar",
		Size = UDim2.new(1, -Spacing.Space.SM, 0, 28),
		LayoutOrder = 4,
		FillColor = Colors.Info,
		Parent = info.Instance,
	})
	textLabel("StatsTitle", info.Instance, 5, {
		Text = Strings.DinoDetails.Stats,
		Font = Typography.Fonts.Heading,
	})
	local statLabels: { [string]: TextLabel } = {}
	for index, row in STAT_ROWS do
		statLabels[row.key] = textLabel(`Stat_{row.key}`, info.Instance, 5 + index, {
			Text = row.label,
		})
	end
	local productionLabel = textLabel("Production", info.Instance, 11, {
		Font = Typography.Fonts.Heading,
		TextColor3 = Colors.CoinsDark,
	})
	local nestLabel = textLabel("NestStatus", info.Instance, 12, { Font = Typography.Fonts.Strong })
	local mutationLabel = textLabel("Mutation", info.Instance, 13, {
		Font = Typography.Fonts.Heading,
		TextColor3 = Colors.Epic,
	})

	local notFound = Create.Label({
		Name = "NotFound",
		Size = UDim2.fromScale(1, 0.6),
		Text = Strings.DinoDetails.NotFound,
		TextWrapped = true,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		Visible = false,
		Parent = content,
	})

	local function currentDino(): (Types.DinoRecord?, Types.PublicState?)
		local state = store:GetState()
		local id = dinoId
		if state == nil or id == nil then
			return nil, state
		end
		return state.dinos[id], state
	end

	local bar: Frame = Create.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, BAR_HEIGHT),
		Position = UDim2.fromScale(0, 1),
		AnchorPoint = Vector2.new(0, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	})
	local backButton = Button.new({
		Name = "Back",
		Text = Strings.DinoDetails.Back,
		Variant = "ghost",
		Size = UDim2.fromOffset(120, BAR_HEIGHT),
		-- Ancorado a direita: a barra cresce para a esquerda (ninho, voltar, alimentar),
		-- assim nenhum botao cobre o outro quando a janela muda de largura.
		Position = UDim2.new(1, -(260 + 8), 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			if picking then
				picking = false
				refresh()
			else
				deps.Navigation:Back()
			end
		end,
	})
	local nestButton: Button.Button
	nestButton = Button.new({
		Name = "NestAction",
		Text = Strings.DinoDetails.PlaceInNest,
		Variant = "primary",
		Size = UDim2.fromOffset(260, BAR_HEIGHT),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			local dino = currentDino()
			if dino == nil then
				return
			end
			local nestId: string? = dino.nestId
			if nestId then
				nestButton:SetLoading(true)
				deps.Net:Request(Actions.UnassignNest, { nestId = nestId }, function()
					nestButton:SetLoading(false)
				end)
			else
				picking = true
				refresh()
			end
		end,
	})

	-- Secao de alimentacao: mostra Food disponivel e botao de alimentar.
	local favButton: Button.Button
	favButton = Button.new({
		Name = "Favorite",
		Text = "",
		Variant = "ghost",
		Size = UDim2.fromOffset(44, BAR_HEIGHT),
		Position = UDim2.fromOffset(Spacing.Space.SM, 0),
		Parent = bar,
		OnClick = function()
			local dino = currentDino()
			if dino == nil then
				return
			end
			favButton:SetLoading(true)
			deps.Net:Request(Actions.FavoriteDino, { dinoId = dino.id }, function(_result: any)
				favButton:SetLoading(false)
			end)
		end,
	})
	local foodLabel = Create.Label({
		Name = "FoodLabel",
		-- Ocupa o que sobra entre o favorito e o botao de alimentar.
		Size = UDim2.new(1, -(Spacing.Space.SM + 49 + 100 + 120 + 260 + 24), 0, BAR_HEIGHT),
		Position = UDim2.fromOffset(Spacing.Space.SM + 49, 0),
		Text = "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = bar,
	})
	local feedButton: Button.Button
	feedButton = Button.new({
		Name = "Feed",
		Text = "Feed",
		Variant = "secondary",
		Size = UDim2.fromOffset(100, BAR_HEIGHT),
		Position = UDim2.new(1, -(260 + 120 + 16), 0, 0),
		AnchorPoint = Vector2.new(1, 0),
		Parent = bar,
		OnClick = function()
			local dino, state = currentDino()
			if dino == nil or state == nil then
				return
			end
			if dino.level >= Economy.MaxLevel then
				return
			end
			feedButton:SetLoading(true)
			deps.Net:Request(
				Actions.FeedDino,
				{ dinoId = dino.id, foodId = "basic", quantity = 1 },
				function(_result: any)
					feedButton:SetLoading(false)
				end
			)
		end,
	})

	local function clearPicker()
		for _, button in pickerButtons do
			button:Destroy()
		end
		pickerButtons = {}
		picker:Clear()
	end

	refresh = function()
		local dino, state = currentDino()
		local present = dino ~= nil
		left.Visible = present
		info.Instance.Visible = present and not picking
		picker.Instance.Visible = present and picking
		bar.Visible = true
		notFound.Visible = not present
		-- Sem estado ainda e "carregando", nao "o dino sumiu".
		notFound.Text = if state == nil then Strings.DinoDetails.Loading else Strings.DinoDetails.NotFound
		nestButton.Instance.Visible = present
		if dino == nil or state == nil then
			local view = model
			if view then
				view:Destroy()
				model = nil
			end
			return
		end

		local entry = DinoList.entry(state, dino)
		local style = Rarity.get(entry.rarity)

		local view = model
		if view == nil then
			model = ModelView.new({
				SpeciesId = entry.speciesId,
				Spin = true,
				Size = UDim2.fromScale(1, 1),
				Parent = left,
			})
		else
			view:SetSpecies(entry.speciesId)
		end

		nameLabel.Text = entry.name
		traitLabel.Text =
			`{Strings.Rarity[entry.rarity] or entry.rarity}  -  {Strings.Elements[entry.element] or entry.element}`
		traitLabel.TextColor3 = style.dark
		levelLabel.Text = string.format(Strings.DinoDetails.Level, entry.level)
		if entry.level >= Economy.MaxLevel then
			xpBar:SetValue(1)
			xpBar:SetLabel(Strings.DinoDetails.MaxLevel)
		else
			local needed = Xp.forLevel(entry.level)
			xpBar:SetValue(if needed > 0 then entry.xp / needed else 0)
			xpBar:SetLabel(string.format(Strings.DinoDetails.Xp, Format.number(entry.xp), Format.number(needed)))
		end

		local stats = DinoList.stats(dino)
		for _, row in STAT_ROWS do
			local value = if stats then (stats :: any)[row.key] else nil
			statLabels[row.key].Text = `{row.label}:  {if value then Format.number(value) else "-"}`
		end
		productionLabel.Text =
			`{Strings.DinoDetails.Production}:  {string.format(Strings.Common.PerSecond, Format.rate(entry.rate))}`

		-- Mutacao
		if dino.mutationId then
			local mutation = StatFormula.Mutations[dino.mutationId]
			local mutName = if mutation
				then (MUTATION_DISPLAY_NAMES[dino.mutationId] or dino.mutationId)
				else dino.mutationId
			mutationLabel.Text = `{Strings.Common.Mutation}: {mutName}`
			mutationLabel.Visible = true
		else
			mutationLabel.Text = ""
			mutationLabel.Visible = false
		end

		local nestId = entry.nestId
		if nestId then
			local index = table.find(Island.NestIds, nestId)
			local nestName = if index then string.format(Strings.Nest.Title, index) else nestId
			nestLabel.Text = string.format(Strings.DinoDetails.NestStatus, nestName)
			nestButton:SetText(Strings.DinoDetails.RemoveFromNest)
		else
			nestLabel.Text = Strings.DinoDetails.NoNest
			nestButton:SetText(Strings.DinoDetails.PlaceInNest)
		end

		local food = state.wallet.food or 0
		local canFeed = dino.level < Economy.MaxLevel and food > 0
		foodLabel.Text = `Food: {Format.number(food)}`
		foodLabel.Visible = dino.level < Economy.MaxLevel
		feedButton:SetEnabled(canFeed)
		feedButton.Instance.Visible = dino.level < Economy.MaxLevel

		-- Favorite button
		if dino.favorite then
			favButton.Instance.Text = "\u{2605}"
			favButton.Instance.TextColor3 = Colors.Primary
		else
			favButton.Instance.Text = "\u{2606}"
			favButton.Instance.TextColor3 = Colors.TextMuted
		end
		favButton:SetEnabled(true)
		favButton.Instance.Visible = true

		if picking then
			clearPicker()
			local free = 0
			for _, nest in Selectors.nests(state) do
				if nest.unlocked and nest.record ~= nil and nest.record.dinoId == nil then
					free += 1
					local nestChoice: Button.Button
					nestChoice = Button.new({
						Name = nest.id,
						Text = string.format(Strings.Nest.Title, nest.index),
						Variant = "primary",
						Size = UDim2.new(1, -Spacing.Space.SM, 0, BAR_HEIGHT),
						LayoutOrder = nest.index,
						Parent = picker.Instance,
						OnClick = function()
							local id = dinoId
							if id == nil then
								return
							end
							nestChoice:SetLoading(true)
							deps.Net:Request(
								Actions.AssignNest,
								{ dinoId = id, nestId = nest.id },
								function(result: any)
									nestChoice:SetLoading(false)
									if result.ok then
										picking = false
										refresh()
									end
								end
							)
						end,
					})
					table.insert(pickerButtons, nestChoice)
				end
			end
			if free == 0 then
				picking = false
				info.Instance.Visible = true
				picker.Instance.Visible = false
				nestLabel.Text = Strings.DinoDetails.NoFreeNest
				nestLabel.TextWrapped = true
				nestLabel.Size = UDim2.new(1, 0, 0, ROW_HEIGHT * 2)
			end
		else
			nestLabel.TextWrapped = false
			nestLabel.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		end
	end

	local connections = {
		store:Subscribe("dinos", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("island", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("upgrades", function()
			if shown then
				refresh()
			end
		end),
		store:Subscribe("wallet", function()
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
	-- Reage a eventos de level up: pulsa o label de nivel se o dino exibido subir.
	if deps.GameEvent then
		table.insert(
			connections,
			deps.GameEvent.GameEvent:Connect(function(event: any)
				if shown and event.kind == "levelUp" and event.payload.dinoId == dinoId then
					Tween.pop(levelLabel, 1.15)
				end
			end)
		)
	end

	local self = {} :: DinoDetails
	self.Instance = window.Instance

	function self.Show(_, args: { dinoId: string }?)
		shown = true
		picking = false
		dinoId = if args then args.dinoId else dinoId
		feedButton:SetEnabled(false)
		feedButton.Instance.Visible = true
		refresh()
		window:Show()
	end

	function self.Hide(_)
		shown = false
		picking = false
		window:Hide()
		local view = model
		if view then
			view:Destroy()
			model = nil
		end
	end

	function self.Destroy(_)
		self:Hide()
		for _, connection in connections do
			connection:Disconnect()
		end
		clearPicker()
		backButton:Destroy()
		nestButton:Destroy()
		favButton:Destroy()
		feedButton:Destroy()
		window:Destroy()
	end

	return self
end

return DinoDetails
