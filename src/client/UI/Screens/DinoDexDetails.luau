--!strict
-- Tela de detalhes de uma especie do DinoDex: atributos-base, elemento, raridade, habilidades.
-- Se o jogador possui a especie, exibe tambem o melhor exemplar (Stats.derive).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Skills = require(ReplicatedStorage.Shared.Config.Skills)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Components = UI.Components
local Create = require(Components.Create)
local ProgressBar = require(Components.ProgressBar)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local RarityColors = require(UI.Theme.Rarity)

export type Dependencies = {
	Parent: Instance,
	Store: any,
	Net: any,
	Navigation: any,
	Toast: any,
}

export type DinoDexDetailsScreen = {
	Instance: TextButton,
	Show: (self: DinoDexDetailsScreen, args: any?) -> (),
	Hide: (self: DinoDexDetailsScreen) -> (),
	Destroy: (self: DinoDexDetailsScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast" }

-- Maior atributo base do catalogo: define a escala das barras de atributo.
local MAX_STAT = 0
for _, entry in Species.List do
	MAX_STAT =
		math.max(MAX_STAT, entry.baseStats.hp, entry.baseStats.attack, entry.baseStats.defense, entry.baseStats.speed)
end

local DinoDexDetailsScreen = {}

function DinoDexDetailsScreen.new(deps: Dependencies): DinoDexDetailsScreen
	Create.checkProps("DinoDexDetailsScreen", deps, VALID_PROPS)

	local window = Window.new({
		Title = Strings.Dex.SpeciesDetails,
		Name = "DinoDexDetails",
		Parent = deps.Parent,
		OnUserClose = function()
			deps.Navigation:Close()
		end,
	})

	local content = window.Content
	local root: Frame = Create.new("Frame", {
		Name = "DetailsRoot",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	}, { Create.List(false, Spacing.Space.SM) })

	-- Ovos que podem produzir a especie.
	local function eggNamesFor(speciesId: string): { string }
		local names: { string } = {}
		for _, egg in Eggs.List do
			for _, drop in egg.drops do
				if drop.speciesId == speciesId then
					table.insert(names, Strings.EggNames[egg.id] or egg.id)
					break
				end
			end
		end
		return names
	end

	local function clearContent()
		for _, child in root:GetChildren() do
			if child:IsA("Frame") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
	end

	local function renderMessage(text: string)
		clearContent()
		Create.Label({
			Name = "Message",
			Size = UDim2.fromScale(1, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Text = text,
			TextWrapped = true,
			Font = Typography.Fonts.Body,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = root,
		})
	end

	local function render(speciesId: string)
		local species = Species.ById[speciesId]
		if species == nil then
			renderMessage(Strings.Dex.UnknownSpecies)
			return
		end

		clearContent()

		local state = deps.Store:GetState()
		local dex = state.dex or { discovered = {}, unlocked = {}, rewardsClaimed = {} }
		local discovered = dex.discovered[speciesId] == true

		-- Cabecalho com nome e raridade.
		local header = Create.new("Frame", {
			Name = "Header",
			Size = UDim2.new(1, 0, 0, 64),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Parent = root,
		}, { Create.List(false, Spacing.Space.XS) })

		local nameLabel = Create.Label({
			Name = "Name",
			Size = UDim2.new(1, 0, 0, 36),
			BackgroundTransparency = 1,
			Text = discovered and species.name or Strings.Dex.UnknownSpecies,
			Font = Typography.Fonts.Display,
			TextSize = Typography.Sizes.Heading,
			TextColor3 = if discovered then Colors.Text else Colors.Disabled,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		nameLabel.Parent = header

		local rarityLabel = Create.Label({
			Name = "Rarity",
			Size = UDim2.new(1, 0, 0, 20),
			BackgroundTransparency = 1,
			Text = discovered and species.rarity or Strings.Dex.Unknown,
			Font = Typography.Fonts.Body,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = if discovered then Colors.TextMuted else Colors.Disabled,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		rarityLabel.Parent = header

		-- Elemento.
		local elementBar = Create.new("Frame", {
			Name = "Element",
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundColor3 = if discovered then RarityColors.Background(species.rarity) else Colors.PanelAlt,
			BorderSizePixel = 0,
			Parent = root,
		}, { Create.List(false, 0) })
		Create.new("UICorner", { CornerRadius = UDim.new(0, Spacing.Radius.SM), Parent = elementBar })
		local elementLabel = Create.Label({
			Name = "Label",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = if discovered
				then string.upper(string.sub(species.element, 1, 1)) .. string.sub(species.element, 2)
				else Strings.Dex.Unknown,
			Font = Typography.Fonts.Body,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.TextOnColor,
			TextXAlignment = Enum.TextXAlignment.Center,
		})
		elementLabel.Parent = elementBar

		if not discovered then
			Create.Label({
				Name = "Undiscovered",
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundTransparency = 1,
				Text = Strings.Dex.Undiscovered,
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = Colors.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = root,
			})
			return
		end

		-- Atributos-base.
		Create.Label({
			Name = "StatsHeader",
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			Text = Strings.Dex.Stats,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = root,
		})

		local stats = species.baseStats
		local statEntries = {
			{ name = Strings.Dex.HP, value = stats.hp },
			{ name = Strings.Dex.ATK, value = stats.attack },
			{ name = Strings.Dex.DEF, value = stats.defense },
			{ name = Strings.Dex.SPD, value = stats.speed },
		}

		for _, entry in statEntries do
			local row = Create.new("Frame", {
				Name = entry.name,
				Size = UDim2.new(1, 0, 0, 28),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Parent = root,
			}, { Create.List(true, Spacing.Space.SM) })

			-- Nome, barra e valor: LayoutOrder fixo (1, 2, 3) para que o valor
			-- fique na ponta direita da linha, e barra dimensionada para fechar
			-- exatamente a largura da linha sem estourar o painel.
			local nameLbl = Create.Label({
				Name = "Name",
				Size = UDim2.new(0, 80, 1, 0),
				BackgroundTransparency = 1,
				Text = entry.name,
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Body,
				TextColor3 = Colors.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = 1,
			})
			nameLbl.Parent = row

			local valueBar = ProgressBar.new({
				Name = "Bar",
				Parent = row,
				Size = UDim2.new(1, -136, 1, 0),
				LayoutOrder = 2,
			})
			valueBar:SetValue(entry.value / MAX_STAT)

			local valueLbl = Create.Label({
				Name = "Value",
				Size = UDim2.new(0, 40, 1, 0),
				BackgroundTransparency = 1,
				Text = tostring(entry.value),
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Body,
				TextColor3 = Colors.Text,
				TextXAlignment = Enum.TextXAlignment.Right,
				LayoutOrder = 3,
			})
			valueLbl.Parent = row
		end

		-- Habilidades da especie.
		Create.Label({
			Name = "SkillsHeader",
			Size = UDim2.new(1, 0, 0, 28),
			BackgroundTransparency = 1,
			Text = Strings.Dex.Skills,
			Font = Typography.Fonts.Heading,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.Text,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = root,
		})

		for _, skillId in species.skillIds do
			local skill = Skills.ById[skillId]
			if skill ~= nil then
				local kindText = if skill.kind == "special" then Strings.Dex.SkillSpecial else Strings.Dex.SkillBasic
				-- Colunas posicionadas por proporcao (sem UIListLayout): o layout
				-- horizontal empilharia os rotulos e a coluna "Kind" sairia do painel.
				local row = Create.new("Frame", {
					Name = skill.id,
					Size = UDim2.new(1, 0, 0, 28),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					Parent = root,
				})

				local nameLbl = Create.Label({
					Name = "Name",
					Size = UDim2.fromScale(0.4, 1),
					Position = UDim2.fromOffset(0, 0),
					BackgroundTransparency = 1,
					Text = skill.name,
					Font = Typography.Fonts.Body,
					TextSize = Typography.Sizes.Body,
					TextColor3 = Colors.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
				})
				nameLbl.Parent = row

				local powerLbl = Create.Label({
					Name = "Power",
					Size = UDim2.fromScale(0.3, 1),
					Position = UDim2.fromScale(0.42, 0),
					BackgroundTransparency = 1,
					Text = string.format(Strings.Dex.SkillPower, skill.power),
					Font = Typography.Fonts.Body,
					TextSize = Typography.Sizes.Caption,
					TextColor3 = Colors.TextMuted,
					TextXAlignment = Enum.TextXAlignment.Left,
				})
				powerLbl.Parent = row

				Create.Label({
					Name = "Kind",
					Size = UDim2.fromScale(0.28, 1),
					Position = UDim2.fromScale(0.72, 0),
					BackgroundTransparency = 1,
					Text = kindText,
					Font = Typography.Fonts.Body,
					TextSize = Typography.Sizes.Caption,
					TextColor3 = Colors.TextMuted,
					TextXAlignment = Enum.TextXAlignment.Right,
					Parent = row,
				})
			end
		end

		-- Origem: ovos que podem produzir a especie.
		local eggNames = eggNamesFor(speciesId)
		if #eggNames > 0 then
			Create.Label({
				Name = "EggOrigin",
				Size = UDim2.new(1, 0, 0, 24),
				BackgroundTransparency = 1,
				Text = string.format(Strings.Dex.EggOrigin, table.concat(eggNames, ", ")),
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = Colors.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = root,
			})
		end
	end

	local function show(args: any?)
		local speciesId = if args then args.speciesId else nil
		if speciesId == nil then
			local state = deps.Store:GetState()
			local dex = state.dex
			if dex then
				for id in dex.discovered do
					speciesId = id
					break
				end
			end
		end

		if speciesId == nil then
			renderMessage(Strings.Dex.Undiscovered)
		else
			render(speciesId)
		end
		window:Show()
	end

	local function hide()
		window:Hide()
	end

	local function destroy()
		window:Destroy()
	end

	return { Instance = window.Instance, Show = show, Hide = hide, Destroy = destroy } :: DinoDexDetailsScreen
end

return DinoDexDetailsScreen
