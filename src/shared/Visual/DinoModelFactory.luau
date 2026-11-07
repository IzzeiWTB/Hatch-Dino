--!strict
-- Modelos 3D dos dinossauros, feitos so com Parts (sem assets externos). Roda no servidor e no cliente:
-- o servidor coloca o modelo no ninho e as telas o reutilizam em ViewportFrame. Dono: ui-ux.
--
-- Cada modelo tem no maximo MAX_PARTS partes, todas ancoradas e sem colisao. Fica de frente para -Z, com o
-- corpo (PrimaryPart) na origem. O atributo GroundOffset e a distancia do pivo ate o chao, para o chamador
-- apoiar o modelo no solo. Cor vem do elemento, escala e detalhe vem da raridade, proporcoes vem da especie.

local Species = require(script.Parent.Parent.Config.Species)
local Types = require(script.Parent.Parent.Types)
local Rarity = require(script.Parent.Rarity)

local MAX_PARTS = 12

type Palette = { body: Color3, belly: Color3, accent: Color3 }

local PALETTES: { [string]: Palette } = {
	Fire = {
		body = Color3.fromRGB(240, 112, 64),
		belly = Color3.fromRGB(255, 212, 150),
		accent = Color3.fromRGB(255, 176, 40),
	},
	Water = {
		body = Color3.fromRGB(70, 152, 232),
		belly = Color3.fromRGB(196, 236, 255),
		accent = Color3.fromRGB(96, 224, 232),
	},
	Nature = {
		body = Color3.fromRGB(100, 192, 80),
		belly = Color3.fromRGB(228, 246, 172),
		accent = Color3.fromRGB(56, 150, 64),
	},
	Earth = {
		body = Color3.fromRGB(172, 126, 86),
		belly = Color3.fromRGB(232, 208, 168),
		accent = Color3.fromRGB(122, 112, 106),
	},
}
local FALLBACK_PALETTE: Palette = {
	body = Color3.fromRGB(170, 170, 176),
	belly = Color3.fromRGB(226, 226, 230),
	accent = Color3.fromRGB(120, 120, 128),
}

local EYE_COLOR = Color3.fromRGB(28, 20, 24)

local DinoModelFactory = {}

DinoModelFactory.MAX_PARTS = MAX_PARTS

-- Numero estavel a partir do id, para variar proporcoes e tom entre especies do mesmo elemento.
local function hash(text: string): number
	local value = 7
	for index = 1, #text do
		value = (value * 31 + string.byte(text, index)) % 1000003
	end
	return value
end

local function addPart(
	model: Model,
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	position: Vector3,
	color: Color3,
	scale: number,
	rotation: CFrame?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size * scale
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CFrame = CFrame.new(position * scale) * (rotation or CFrame.new())
	part.Parent = model
	return part
end

local function ball(model: Model, name: string, diameter: number, position: Vector3, color: Color3, scale: number)
	return addPart(
		model,
		name,
		Enum.PartType.Ball,
		Vector3.new(diameter, diameter, diameter),
		position,
		color,
		scale,
		nil
	)
end

-- Detalhes do elemento: sempre 1 a 2 partes.
local function addElementFeatures(model: Model, element: string, palette: Palette, scale: number)
	local block = Enum.PartType.Block
	if element == "Fire" then
		local flame = ball(model, "Flame", 0.95, Vector3.new(0, 2.9, -1.5), palette.accent, scale)
		flame.Material = Enum.Material.Neon
	elseif element == "Water" then
		addPart(
			model,
			"HeadFin",
			block,
			Vector3.new(0.25, 1.1, 1.3),
			Vector3.new(0, 2.75, -1.3),
			palette.accent,
			scale,
			nil
		)
		addPart(
			model,
			"BackFin",
			block,
			Vector3.new(0.25, 1.0, 1.1),
			Vector3.new(0, 1.9, 0.6),
			palette.accent,
			scale,
			nil
		)
	elseif element == "Nature" then
		local tilt = math.rad(32)
		addPart(
			model,
			"LeafLeft",
			block,
			Vector3.new(0.3, 1.3, 0.9),
			Vector3.new(-0.5, 2.8, -1.5),
			palette.accent,
			scale,
			CFrame.Angles(0, 0, tilt)
		)
		addPart(
			model,
			"LeafRight",
			block,
			Vector3.new(0.3, 1.3, 0.9),
			Vector3.new(0.5, 2.8, -1.5),
			palette.accent,
			scale,
			CFrame.Angles(0, 0, -tilt)
		)
	elseif element == "Earth" then
		local turn = math.rad(45)
		addPart(
			model,
			"SpikeFront",
			block,
			Vector3.new(0.9, 0.9, 0.9),
			Vector3.new(0, 1.7, 0),
			palette.accent,
			scale,
			CFrame.Angles(turn, 0, turn)
		)
		addPart(
			model,
			"SpikeBack",
			block,
			Vector3.new(0.7, 0.7, 0.7),
			Vector3.new(0, 1.5, 0.9),
			palette.accent,
			scale,
			CFrame.Angles(turn, 0, turn)
		)
	end
end

-- Constroi o modelo da especie. Especie desconhecida devolve um dinossauro cinza em vez de quebrar a tela.
function DinoModelFactory.build(speciesId: string): Model
	local species = Species.ById[speciesId]
	local element: string = if species then species.element else "None"
	local rarity: Types.Rarity = if species then species.rarity else "Common"
	local palette = PALETTES[element] or FALLBACK_PALETTE
	local style = Rarity.get(rarity)
	local scale = style.modelScale

	local seed = hash(speciesId)
	-- Variacao entre especies: tom (-0.08 a +0.08), cabeca maior ou menor e cauda mais ou menos longa.
	local tone = ((seed % 5) - 2) * 0.04
	local bodyColor = if tone >= 0
		then palette.body:Lerp(Color3.new(1, 1, 1), tone)
		else palette.body:Lerp(Color3.new(0, 0, 0), -tone)
	local headSize = 2.1 + (seed % 3) * 0.2
	local tailLength = 1.6 + ((seed // 3) % 3) * 0.3

	local model = Instance.new("Model")
	model.Name = if species then species.name else "Unknown"

	local body = ball(model, "Body", 3.0, Vector3.new(0, 0, 0), bodyColor, scale)
	ball(model, "Belly", 2.4, Vector3.new(0, -0.35, -0.55), palette.belly, scale)
	ball(model, "Head", headSize, Vector3.new(0, 1.5, -1.5), bodyColor, scale)
	local eyeY = 1.6 + headSize * 0.2
	local eyeZ = -1.5 - headSize * 0.5
	ball(model, "EyeLeft", 0.55, Vector3.new(-0.6, eyeY, eyeZ), EYE_COLOR, scale)
	ball(model, "EyeRight", 0.55, Vector3.new(0.6, eyeY, eyeZ), EYE_COLOR, scale)
	local footColor = bodyColor:Lerp(Color3.new(0, 0, 0), 0.15)
	ball(model, "FootLeft", 1.0, Vector3.new(-0.8, -1.4, -0.6), footColor, scale)
	ball(model, "FootRight", 1.0, Vector3.new(0.8, -1.4, -0.6), footColor, scale)
	ball(model, "Tail", 1.5, Vector3.new(0, -0.3, tailLength + 0.1), bodyColor, scale)
	local tailTipColor = if element == "Fire" then palette.accent else bodyColor
	local tip = ball(model, "TailTip", 0.9, Vector3.new(0, 0.3, tailLength + 1.1), tailTipColor, scale)
	if element == "Fire" then
		tip.Material = Enum.Material.Neon
	end

	addElementFeatures(model, element, palette, scale)

	-- Epic e Legendary ganham uma gema brilhante na testa, na cor da raridade.
	if rarity == "Epic" or rarity == "Legendary" then
		local gem = ball(model, "Gem", 0.6, Vector3.new(0, 2.4, -2.3), style.color, scale)
		gem.Material = Enum.Material.Neon
	end

	model.PrimaryPart = body
	model:SetAttribute("SpeciesId", speciesId)
	model:SetAttribute("Element", element)
	model:SetAttribute("Rarity", rarity)
	-- Pe mais baixo: centro em -1.4 com raio 0.5.
	model:SetAttribute("GroundOffset", 1.9 * scale)
	return model
end

return DinoModelFactory
