--!strict
-- Ovo desenhado com Frames (sem arte no repositorio): casca na cor do ovo, manchas, brilho e rachaduras.
-- SetCrack(0 a 3) mostra mais rachaduras a cada nivel e e usado pela animacao de abertura.

local UI = script.Parent.Parent

local Colors = require(UI.Theme.Colors)
local EggStyles = require(UI.Theme.EggStyles)
local Create = require(script.Parent.Create)

export type Props = {
	EggTypeId: string?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	Name: string?,
	Parent: Instance?,
}

export type EggIcon = {
	Instance: Frame,
	-- Casca (o Frame oval), para animar rotacao e escala.
	Shell: Frame,
	SetCrack: (self: EggIcon, level: number) -> (),
	GetCrack: (self: EggIcon) -> number,
	Destroy: (self: EggIcon) -> (),
}

-- Cada segmento: posicao e tamanho em fracao da casca, rotacao em graus, nivel em que aparece.
type Segment = { x: number, y: number, w: number, h: number, rot: number, level: number }

local SEGMENTS: { Segment } = {
	{ x = 0.5, y = 0.3, w = 0.05, h = 0.14, rot = 20, level = 1 },
	{ x = 0.56, y = 0.4, w = 0.05, h = 0.12, rot = -35, level = 1 },
	{ x = 0.46, y = 0.47, w = 0.05, h = 0.14, rot = 30, level = 2 },
	{ x = 0.38, y = 0.58, w = 0.05, h = 0.12, rot = -40, level = 2 },
	{ x = 0.62, y = 0.52, w = 0.05, h = 0.14, rot = 25, level = 2 },
	{ x = 0.5, y = 0.62, w = 0.06, h = 0.16, rot = -20, level = 3 },
	{ x = 0.3, y = 0.4, w = 0.05, h = 0.16, rot = 45, level = 3 },
	{ x = 0.7, y = 0.66, w = 0.05, h = 0.14, rot = -30, level = 3 },
}

local SPOTS = {
	{ x = 0.28, y = 0.62, size = 0.2 },
	{ x = 0.68, y = 0.45, size = 0.16 },
	{ x = 0.6, y = 0.78, size = 0.13 },
}

local MAX_CRACK = 3

local VALID_PROPS = { "EggTypeId", "Size", "Position", "AnchorPoint", "LayoutOrder", "Name", "Parent" }

local EggIcon = {}

EggIcon.MAX_CRACK = MAX_CRACK

function EggIcon.new(props: Props): EggIcon
	Create.checkProps("EggIcon", props, VALID_PROPS)
	local style = EggStyles.get(props.EggTypeId)
	local crackLevel = 0

	local shell: Frame = Create.new("Frame", {
		Name = "Shell",
		Size = UDim2.fromScale(0.78, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = style.body,
		BorderSizePixel = 0,
	}, {
		Create.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }),
		Create.Stroke(style.spot, 3),
	})

	for index, spot in SPOTS do
		Create.new("Frame", {
			Name = `Spot{index}`,
			Size = UDim2.fromScale(spot.size, spot.size * 0.78),
			Position = UDim2.fromScale(spot.x, spot.y),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = style.spot,
			BorderSizePixel = 0,
			Parent = shell,
		}, { Create.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })
	end

	Create.new("Frame", {
		Name = "Shine",
		Size = UDim2.fromScale(0.12, 0.2),
		Position = UDim2.fromScale(0.3, 0.25),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = 20,
		BackgroundColor3 = Colors.TextOnColor,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Parent = shell,
	}, { Create.new("UICorner", { CornerRadius = UDim.new(0.5, 0) }) })

	local cracks: { Frame } = {}
	for index, segment in SEGMENTS do
		local crack: Frame = Create.new("Frame", {
			Name = `Crack{index}`,
			Size = UDim2.fromScale(segment.w, segment.h),
			Position = UDim2.fromScale(segment.x, segment.y),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Rotation = segment.rot,
			BackgroundColor3 = Colors.TextShadow,
			BorderSizePixel = 0,
			Visible = false,
			Parent = shell,
		})
		cracks[index] = crack
	end

	local root: Frame = Create.new("Frame", {
		Name = props.Name or "EggIcon",
		Size = props.Size or UDim2.fromOffset(72, 72),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = props.Parent,
	}, { shell })

	local self = {} :: EggIcon
	self.Instance = root
	self.Shell = shell

	function self.SetCrack(_, level: number)
		crackLevel = math.clamp(math.floor(level), 0, MAX_CRACK)
		for index, segment in SEGMENTS do
			cracks[index].Visible = segment.level <= crackLevel
		end
	end

	function self.GetCrack(_)
		return crackLevel
	end

	function self.Destroy(_)
		root:Destroy()
	end

	return self
end

return EggIcon
