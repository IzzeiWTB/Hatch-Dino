--!strict
-- Gera a ilha de um jogador por codigo: terreno, area de construcao, 6 ninhos, area de incubacao,
-- estrutura principal, local de upgrades e ponto de nascimento. Dono: gameplay.
-- Sistema de coordenadas local da ilha: +z e a frente (onde o jogador nasce), a estrutura fica atras.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Island = require(ReplicatedStorage.Shared.Config.Island)
local NestView = require(script.Parent.NestView)

export type Built = {
	model: Model,
	nests: { [string]: Model },
	spawn: SpawnLocation,
	-- Onde o personagem e colocado: acima do ponto de nascimento.
	anchor: CFrame,
	center: Vector3,
}

local IslandBuilder = {}

local COLORS = {
	grass = Color3.fromRGB(95, 160, 80),
	sand = Color3.fromRGB(220, 200, 150),
	stone = Color3.fromRGB(150, 150, 155),
	wood = Color3.fromRGB(140, 100, 65),
	roof = Color3.fromRGB(170, 70, 60),
	incubator = Color3.fromRGB(235, 225, 190),
	upgrade = Color3.fromRGB(110, 170, 210),
}

local NEST_X = { -28, 0, 28 }
local NEST_Z = { 14, -10 }

-- Centro da ilha do `slot` (1 a Island.MaxIslands), no chao (y = 0).
function IslandBuilder.positionFor(slot: number): Vector3
	local layout = Island.Layout
	local index = slot - 1
	local column = index % layout.Columns
	local row = index // layout.Columns
	return Vector3.new(layout.OriginX + column * layout.Spacing, 0, layout.OriginZ + row * layout.Spacing)
end

local function newPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function buildMainStructure(parent: Instance, center: CFrame)
	local house = Instance.new("Model")
	house.Name = "MainStructure"
	local at = function(x: number, y: number, z: number): CFrame
		return center * CFrame.new(x, y, z)
	end
	local floor = newPart(house, "Floor", Vector3.new(30, 1, 20), at(0, 0.5, -42), COLORS.stone, Enum.Material.Slate)
	newPart(house, "BackWall", Vector3.new(30, 10, 1), at(0, 6, -51.5), COLORS.wood, Enum.Material.Wood)
	newPart(house, "LeftWall", Vector3.new(1, 10, 20), at(-14.5, 6, -42), COLORS.wood, Enum.Material.Wood)
	newPart(house, "RightWall", Vector3.new(1, 10, 20), at(14.5, 6, -42), COLORS.wood, Enum.Material.Wood)
	newPart(house, "Roof", Vector3.new(32, 1, 22), at(0, 11.5, -42), COLORS.roof, Enum.Material.Wood)
	house.PrimaryPart = floor
	house.Parent = parent
end

local function buildIncubationArea(parent: Instance, center: CFrame)
	local area = Instance.new("Model")
	area.Name = "IncubationArea"
	local at = function(x: number, y: number, z: number): CFrame
		return center * CFrame.new(x, y, z)
	end
	local pad = newPart(area, "Pad", Vector3.new(26, 0.4, 22), at(-40, 0.2, 40), COLORS.sand, Enum.Material.Sand)
	-- Um suporte e uma cupula por incubadora que o jogador pode ter.
	for index = 1, Island.MaxIncubatorSlots do
		local x = -48 + (index - 1) * 8
		newPart(area, `Stand{index}`, Vector3.new(5, 1, 5), at(x, 0.9, 40), COLORS.stone, Enum.Material.Slate)
		local dome = newPart(
			area,
			`Dome{index}`,
			Vector3.new(4, 4, 4),
			at(x, 3.4, 40),
			COLORS.incubator,
			Enum.Material.SmoothPlastic
		)
		dome.Shape = Enum.PartType.Ball
	end
	area.PrimaryPart = pad
	area.Parent = parent
end

-- Constroi a ilha. `ownerUserId` vai como atributo em tudo que o cliente precisa reconhecer.
-- `unlocked` diz quais ninhos ja estao abertos; `nestOptions` define os textos do prompt.
function IslandBuilder.build(
	slot: number,
	ownerUserId: number,
	unlocked: { [string]: boolean }?,
	nestOptions: NestView.Options?
): Built
	local center = IslandBuilder.positionFor(slot)
	local origin = CFrame.new(center)
	local at = function(x: number, y: number, z: number): CFrame
		return origin * CFrame.new(x, y, z)
	end

	local model = Instance.new("Model")
	model.Name = `Island_{slot}`
	model:SetAttribute("Slot", slot)
	model:SetAttribute("OwnerUserId", ownerUserId)

	local size = Island.Layout.Size
	local terrain =
		newPart(model, "Terrain", Vector3.new(size, 4, size), at(0, -2, 0), COLORS.grass, Enum.Material.Grass)
	model.PrimaryPart = terrain

	-- Area livre para construir e local reservado para futuros upgrades.
	newPart(model, "BuildArea", Vector3.new(30, 0.4, 24), at(42, 0.2, -38), COLORS.sand, Enum.Material.Sand)
	newPart(
		model,
		"UpgradeArea",
		Vector3.new(24, 0.4, 20),
		at(42, 0.2, 42),
		COLORS.upgrade,
		Enum.Material.SmoothPlastic
	)

	buildMainStructure(model, origin)
	buildIncubationArea(model, origin)

	local nests: { [string]: Model } = {}
	for index, nestId in Island.NestIds do
		local column = (index - 1) % 3 + 1
		local row = (index - 1) // 3 + 1
		local isOpen = if unlocked then unlocked[nestId] == true else index <= Island.StartingUnlockedNests
		local nest = NestView.build(nestId, ownerUserId, at(NEST_X[column], 0, NEST_Z[row]), isOpen, nestOptions)
		nest.Parent = model
		nests[nestId] = nest
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(8, 1, 8)
	spawn.CFrame = at(0, 0.5, 36)
	spawn.Color = COLORS.stone
	spawn.Material = Enum.Material.Slate
	spawn.Parent = model

	return {
		model = model,
		nests = nests,
		spawn = spawn,
		anchor = at(0, 4, 36),
		center = center,
	}
end

return IslandBuilder
