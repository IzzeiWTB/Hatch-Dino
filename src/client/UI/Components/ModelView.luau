--!strict
-- Dinossauro em 3D dentro de um ViewportFrame, usando a mesma DinoModelFactory do servidor.
-- O modelo fica na origem olhando para -Z; a camera enquadra pela escala da raridade.
-- Spin gira o modelo devagar e o faz "respirar"; sem Spin a imagem fica parada (barato para listas).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DinoModelFactory = require(ReplicatedStorage.Shared.Visual.DinoModelFactory)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Create = require(script.Parent.Create)

export type Props = {
	SpeciesId: string,
	Spin: boolean?,
	Size: UDim2?,
	Position: UDim2?,
	AnchorPoint: Vector2?,
	LayoutOrder: number?,
	ZIndex: number?,
	Name: string?,
	Parent: Instance?,
}

export type ModelView = {
	Instance: ViewportFrame,
	SetSpecies: (self: ModelView, speciesId: string) -> (),
	GetSpecies: (self: ModelView) -> string,
	Destroy: (self: ModelView) -> (),
}

local FIELD_OF_VIEW = 40
-- Posicao da camera e do alvo para um modelo de escala 1 (multiplicados pela escala da raridade).
local CAMERA_OFFSET = Vector3.new(5, 3.2, -11.5)
local CAMERA_TARGET = Vector3.new(0, 0.5, 0.8)
local SPIN_SPEED = 0.7
local BOB_HEIGHT = 0.12
local BOB_SPEED = 2.4

local VALID_PROPS =
	{ "SpeciesId", "Spin", "Size", "Position", "AnchorPoint", "LayoutOrder", "ZIndex", "Name", "Parent" }

local ModelView = {}

function ModelView.new(props: Props): ModelView
	Create.checkProps("ModelView", props, VALID_PROPS)
	local speciesId = props.SpeciesId
	local model: Model? = nil
	local angle = 0
	local elapsed = 0

	local worldModel = Create.new("WorldModel", { Name = "World" })
	local camera = Create.new("Camera", { Name = "Camera", FieldOfView = FIELD_OF_VIEW })
	local viewport: ViewportFrame = Create.new("ViewportFrame", {
		Name = props.Name or "ModelView",
		Size = props.Size or UDim2.fromOffset(160, 160),
		Position = props.Position or UDim2.new(),
		AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0,
		ZIndex = props.ZIndex or 1,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(190, 190, 190),
		LightColor = Color3.fromRGB(255, 244, 228),
		LightDirection = Vector3.new(-0.6, -1, 0.5),
		Parent = props.Parent,
	}, { worldModel, camera })
	viewport.CurrentCamera = camera

	local function build()
		if model then
			model:Destroy()
		end
		local built = DinoModelFactory.build(speciesId)
		local scale = Rarity.get(built:GetAttribute("Rarity") :: string?).modelScale
		built:PivotTo(CFrame.new())
		built.Parent = worldModel
		camera.CFrame = CFrame.lookAt(CAMERA_OFFSET * scale, CAMERA_TARGET * scale)
		model = built
	end
	build()

	local connection: RBXScriptConnection? = nil
	if props.Spin then
		connection = RunService.Heartbeat:Connect(function(dt: number?)
			local step = dt or 1 / 60
			angle += step * SPIN_SPEED
			elapsed += step
			local current = model
			if current then
				current:PivotTo(
					CFrame.new(0, math.sin(elapsed * BOB_SPEED) * BOB_HEIGHT, 0) * CFrame.Angles(0, angle, 0)
				)
			end
		end)
	end

	local self = {} :: ModelView
	self.Instance = viewport

	function self.SetSpecies(_, newSpeciesId: string)
		if newSpeciesId ~= speciesId then
			speciesId = newSpeciesId
			build()
		end
	end

	function self.GetSpecies(_)
		return speciesId
	end

	function self.Destroy(_)
		local active = connection
		if active then
			active:Disconnect()
			connection = nil
		end
		viewport:Destroy()
	end

	return self
end

return ModelView
