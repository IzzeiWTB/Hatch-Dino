--!strict
-- Chances de cada especie de um ovo (GDD secao 4: exibir antes de abrir). Le Config/Eggs, a mesma tabela
-- que o servidor sorteia. Mostra o resumo por raridade e uma linha por especie.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local DinoList = require(Core.DinoList)
local Format = require(Core.Format)

export type Props = {
	EggTypeId: string?,
	Size: UDim2?,
	Position: UDim2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type OddsList = {
	Instance: ScrollingFrame,
	SetEgg: (self: OddsList, eggTypeId: string?) -> (),
	Destroy: (self: OddsList) -> (),
}

local ROW_HEIGHT = 44

local VALID_PROPS = { "EggTypeId", "Size", "Position", "LayoutOrder", "Name", "Parent" }

local OddsList = {}

-- Soma das chances por raridade, em pontos-base, so das raridades que o ovo pode dar.
function OddsList.summary(eggTypeId: string): { { rarity: string, chanceBp: number } }
	local egg = Eggs.ById[eggTypeId]
	local totals: { [string]: number } = {}
	if egg then
		for _, drop in egg.drops do
			local rarity = DinoList.speciesInfo(drop.speciesId).rarity
			totals[rarity] = (totals[rarity] or 0) + drop.chanceBp
		end
	end
	local result = {}
	for _, rarity in Rarity.Order do
		local total = totals[rarity]
		if total and total > 0 then
			table.insert(result, { rarity = rarity, chanceBp = total })
		end
	end
	return result
end

function OddsList.new(props: Props): OddsList
	Create.checkProps("OddsList", props, VALID_PROPS)

	local summary = Create.Label({
		Name = "Summary",
		Size = UDim2.new(1, 0, 0, 30),
		Text = "",
		Font = Typography.Fonts.Strong,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		LayoutOrder = 1,
	})
	local rows: Frame = Create.new("Frame", {
		Name = "Rows",
		Size = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, { Create.List(false, Spacing.Space.XS) })

	local root: ScrollingFrame = Create.new("ScrollingFrame", {
		Name = props.Name or "OddsList",
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position or UDim2.new(),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Colors.PanelStroke,
		Parent = props.Parent,
	}, { Create.List(false, Spacing.Space.SM), summary, rows })

	local function clearRows()
		for _, child in rows:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
	end

	local function render(eggTypeId: string?)
		clearRows()
		local egg = if eggTypeId then Eggs.ById[eggTypeId] else nil
		if egg == nil then
			summary.Text = ""
			return
		end
		local parts = {}
		for _, entry in OddsList.summary(egg.id) do
			table.insert(parts, `{Strings.Rarity[entry.rarity] or entry.rarity} {Format.chance(entry.chanceBp)}`)
		end
		summary.Text = table.concat(parts, "  -  ")

		for index, drop in egg.drops do
			local info = DinoList.speciesInfo(drop.speciesId)
			local style = Rarity.get(info.rarity)
			Create.new("Frame", {
				Name = drop.speciesId,
				Size = UDim2.new(1, 0, 0, ROW_HEIGHT),
				BackgroundColor3 = Colors.PanelAlt,
				BorderSizePixel = 0,
				LayoutOrder = index,
				Parent = rows,
			}, {
				Create.Corner(Spacing.Radius.SM),
				Create.new("Frame", {
					Name = "RarityBar",
					Size = UDim2.new(0, 10, 1, -12),
					Position = UDim2.new(0, 8, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					BackgroundColor3 = style.color,
					BorderSizePixel = 0,
				}, { Create.Corner(Spacing.Radius.Pill) }),
				Create.Label({
					Name = "Name",
					Size = UDim2.new(0.5, -28, 1, 0),
					Position = UDim2.fromOffset(28, 0),
					Text = info.name,
					Font = Typography.Fonts.Heading,
					TextSize = Typography.Sizes.Caption,
					TextColor3 = Colors.Text,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				Create.Label({
					Name = "Detail",
					Size = UDim2.fromScale(0.28, 1),
					Position = UDim2.fromScale(0.46, 0),
					Text = `{Strings.Rarity[info.rarity] or info.rarity}`,
					Font = Typography.Fonts.Body,
					TextSize = Typography.Sizes.Caption,
					TextColor3 = style.dark,
					TextXAlignment = Enum.TextXAlignment.Left,
				}),
				Create.Label({
					Name = "Chance",
					Size = UDim2.new(0.26, -12, 1, 0),
					Position = UDim2.fromScale(0.74, 0),
					Text = Format.chance(drop.chanceBp),
					Font = Typography.Fonts.Display,
					TextSize = Typography.Sizes.Body,
					TextColor3 = Colors.Text,
					TextXAlignment = Enum.TextXAlignment.Right,
				}),
			})
		end
	end

	render(props.EggTypeId)

	local self = {} :: OddsList
	self.Instance = root

	function self.SetEgg(_, eggTypeId: string?)
		render(eggTypeId)
	end

	function self.Destroy(_)
		root:Destroy()
	end

	return self
end

return OddsList
