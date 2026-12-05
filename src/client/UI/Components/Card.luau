--!strict
-- Cartao generico (dinossauro, ovo, item) com faixa e contorno da cor da raridade.
-- Sem arte no repositorio: sem Image, desenha a inicial do titulo sobre um circulo colorido.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local Colors = require(UI.Theme.Colors)
local Rarity = require(UI.Theme.Rarity)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local Create = require(script.Parent.Create)
local ModelView = require(script.Parent.ModelView)

export type Props = {
	Title: string,
	Subtitle: string?,
	Rarity: Types.Rarity?,
	Image: string?, -- rbxassetid://...
	-- Mostra o modelo 3D desta especie no lugar da imagem (DinoModelFactory, parado).
	SpeciesId: string?,
	Size: UDim2?,
	LayoutOrder: number?,
	OnClick: (() -> ())?,
	Name: string?,
	Parent: Instance?,
}

export type Card = {
	Instance: TextButton,
	SetRarity: (self: Card, rarity: Types.Rarity) -> (),
	SetTitle: (self: Card, title: string) -> (),
	SetSubtitle: (self: Card, text: string) -> (),
	SetBadge: (self: Card, text: string?) -> (),
	SetSelected: (self: Card, selected: boolean) -> (),
	SetFavorite: (self: Card, favorite: boolean) -> (),
	Destroy: (self: Card) -> (),
}

local BANNER_HEIGHT = 30

local VALID_PROPS =
	{ "Title", "Subtitle", "Rarity", "Image", "SpeciesId", "Size", "LayoutOrder", "OnClick", "Name", "Parent" }

local Card = {}

function Card.new(props: Props): Card
	Create.checkProps("Card", props, VALID_PROPS)
	local style = Rarity.get(props.Rarity)
	local rarityName = props.Rarity or "Common"

	local stroke = Create.Stroke(style.dark, Spacing.Stroke.Thick)

	local banner = Create.new("Frame", {
		Name = "Banner",
		Size = UDim2.new(1, 0, 0, BANNER_HEIGHT),
		BackgroundColor3 = style.color,
		BorderSizePixel = 0,
	}, {
		Create.Label({
			Name = "RarityLabel",
			Size = UDim2.fromScale(1, 1),
			Text = Strings.Rarity[rarityName] or rarityName,
			Font = Typography.Fonts.Strong,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = Colors.TextOnColor,
		}),
	})

	local portrait: GuiObject
	local modelView: ModelView.ModelView? = nil
	if props.SpeciesId then
		local view = ModelView.new({
			Name = "Portrait",
			SpeciesId = props.SpeciesId,
			Size = UDim2.new(1, 0, 1, -(BANNER_HEIGHT + 58)),
			Position = UDim2.fromOffset(0, BANNER_HEIGHT),
		})
		modelView = view
		portrait = view.Instance
	elseif props.Image and props.Image ~= "" then
		portrait = Create.new("ImageLabel", {
			Name = "Portrait",
			Image = props.Image,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0.6, 0.6),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
		})
	else
		portrait = Create.new("Frame", {
			Name = "Portrait",
			Size = UDim2.fromScale(0.6, 0.6),
			SizeConstraint = Enum.SizeConstraint.RelativeYY,
			Position = UDim2.fromScale(0.5, 0.45),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = style.color,
			BorderSizePixel = 0,
		}, {
			Create.Corner(Spacing.Radius.Pill),
			Create.Stroke(style.dark, Spacing.Stroke.Normal),
			Create.Label({
				Name = "Initial",
				Size = UDim2.fromScale(1, 1),
				Text = string.upper(string.sub(props.Title, 1, 1)),
				Font = Typography.Fonts.Display,
				TextSize = Typography.Sizes.Title,
				TextColor3 = Colors.TextOnColor,
			}),
		})
	end

	local title = Create.Label({
		Name = "Title",
		Size = UDim2.new(1, -Spacing.Space.MD, 0, 28),
		Position = UDim2.new(0.5, 0, 1, -(Spacing.Space.SM + 22 + 28)),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = props.Title,
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.Text,
	})
	local subtitle = Create.Label({
		Name = "Subtitle",
		Size = UDim2.new(1, -Spacing.Space.MD, 0, 22),
		Position = UDim2.new(0.5, 0, 1, -Spacing.Space.SM - 22),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = props.Subtitle or "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
	})
	local badge = Create.Label({
		Name = "Badge",
		Size = UDim2.fromOffset(44, 30),
		Position = UDim2.new(1, -Spacing.Space.XS, 0, BANNER_HEIGHT + Spacing.Space.XS),
		AnchorPoint = Vector2.new(1, 0),
		Text = "",
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextOnColor,
		BackgroundTransparency = 0,
		BackgroundColor3 = Colors.Danger,
		Visible = false,
	})
	Create.new("UICorner", { CornerRadius = UDim.new(0, Spacing.Radius.Pill), Parent = badge })

	local root: TextButton = Create.new("TextButton", {
		Name = props.Name or "Card",
		Text = "",
		AutoButtonColor = false,
		Size = props.Size or UDim2.fromOffset(160, 200),
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundColor3 = Colors.Panel,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Parent = props.Parent,
	}, { Create.Corner(Spacing.Radius.MD), stroke, banner, portrait, title, subtitle, badge })

	local connection = root.Activated:Connect(function()
		if props.OnClick then
			props.OnClick()
		end
	end)

	local self = {} :: Card
	self.Instance = root

	local favoriteStar: TextLabel? = nil

	function self.SetRarity(_, rarity: Types.Rarity)
		local newStyle = Rarity.get(rarity)
		banner.BackgroundColor3 = newStyle.color
		stroke.Color = newStyle.dark
		local label = banner:FindFirstChild("RarityLabel")
		if label and label:IsA("TextLabel") then
			label.Text = Strings.Rarity[rarity] or rarity
		end
	end

	function self.SetTitle(_, text: string)
		title.Text = text
	end

	function self.SetSubtitle(_, text: string)
		subtitle.Text = text
	end

	function self.SetBadge(_, text: string?)
		badge.Visible = text ~= nil and text ~= ""
		badge.Text = text or ""
	end

	function self.SetSelected(_, selected: boolean)
		stroke.Thickness = if selected then Spacing.Stroke.Thick + 3 else Spacing.Stroke.Thick
		root.BackgroundColor3 = if selected then Colors.PanelAlt else Colors.Panel
	end

	function self.SetFavorite(_, favorite: boolean)
		if favorite and not favoriteStar then
			favoriteStar = Create.Label({
				Name = "FavoriteStar",
				Size = UDim2.fromOffset(28, 28),
				Position = UDim2.fromOffset(Spacing.Space.XS, Spacing.Space.XS),
				Text = "\u{2605}", -- estrela preenchida
				Font = Typography.Fonts.Heading,
				TextSize = 20,
				TextColor3 = Colors.Primary,
				BackgroundTransparency = 0.7,
				BackgroundColor3 = Colors.Background,
				ZIndex = 10,
				Parent = root,
			})
			Create.new("UICorner", { CornerRadius = UDim.new(0, Spacing.Radius.SM), Parent = favoriteStar })
		elseif not favorite and favoriteStar then
			favoriteStar:Destroy()
			favoriteStar = nil
		end
	end

	function self.Destroy(_)
		connection:Disconnect()
		local view = modelView
		if view then
			view:Destroy()
		end
		root:Destroy()
	end

	return self
end

return Card
