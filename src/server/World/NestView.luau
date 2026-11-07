--!strict
-- Um ninho no mundo: Model com ProximityPrompt e os atributos NestId e OwnerUserId.
-- O servidor so desenha; o painel e aberto pelo cliente do dono e a acao real passa pelo ActionRouter.
-- O modelo do dinossauro vem por injecao (`buildModel`), de DinoModelFactory. Dono: gameplay.

local Colors = {
	open = Color3.fromRGB(150, 110, 70),
	locked = Color3.fromRGB(80, 80, 85),
	rim = Color3.fromRGB(110, 80, 50),
}

export type ModelBuilder = (speciesId: string) -> Model

export type Options = {
	actionText: string?,
	objectText: string?,
	-- Chamado quando o DONO aciona o prompt (quem nao e dono e ignorado aqui).
	onOpen: ((player: Player, nestId: string) -> ())?,
}

local NestView = {}

NestView.DINO_NAME = "Dino"
NestView.BASE_NAME = "Base"
NestView.PROMPT_NAME = "Prompt"
-- Altura da base do ninho; o dinossauro e posto sobre ela.
local BASE_HEIGHT = 1.2
local BASE_DIAMETER = 10

local function newPart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.Wood
	part.Parent = parent
	return part
end

-- Monta um ninho vazio em `cframe` (centro da base, no chao). Comeca bloqueado ou aberto conforme `unlocked`.
function NestView.build(
	nestId: string,
	ownerUserId: number,
	cframe: CFrame,
	unlocked: boolean,
	options: Options?
): Model
	local model = Instance.new("Model")
	model.Name = nestId
	model:SetAttribute("NestId", nestId)
	model:SetAttribute("OwnerUserId", ownerUserId)
	model:SetAttribute("Occupied", false)
	model:SetAttribute("Unlocked", unlocked)

	-- Cilindro com eixo vertical: o cilindro do Roblox tem o eixo em X, entao gira 90 graus em Z.
	local base = Instance.new("Part")
	base.Name = NestView.BASE_NAME
	base.Anchored = true
	base.Shape = Enum.PartType.Cylinder
	base.Size = Vector3.new(BASE_HEIGHT, BASE_DIAMETER, BASE_DIAMETER)
	base.CFrame = cframe * CFrame.new(0, BASE_HEIGHT / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	base.Color = if unlocked then Colors.open else Colors.locked
	base.Material = Enum.Material.Wood
	base.Parent = model
	model.PrimaryPart = base

	-- Quatro pedras na borda dao forma de ninho.
	for index = 0, 3 do
		local angle = index * math.pi / 2 + math.pi / 4
		local offset = CFrame.new(math.cos(angle) * 4.6, BASE_HEIGHT + 0.5, math.sin(angle) * 4.6)
		newPart(model, `Rim{index + 1}`, Vector3.new(1.6, 1.6, 1.6), cframe * offset, Colors.rim)
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = NestView.PROMPT_NAME
	prompt.ActionText = if options and options.actionText then options.actionText else ""
	prompt.ObjectText = if options and options.objectText then options.objectText else ""
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("NestId", nestId)
	prompt:SetAttribute("OwnerUserId", ownerUserId)
	prompt.Parent = base

	-- O painel abre pelo servidor: o Triggered do cliente nao e garantido. So o dono abre.
	local onOpen = if options then options.onOpen else nil
	if onOpen ~= nil then
		prompt.Triggered:Connect(function(who: Player)
			if who.UserId == ownerUserId then
				onOpen(who, nestId)
			end
		end)
	end

	return model
end

local function removeDino(model: Model)
	local current = model:FindFirstChild(NestView.DINO_NAME)
	if current ~= nil then
		current:Destroy()
	end
end

-- Mostra a espécie no ninho (ou esvazia com nil). O modelo fica ancorado e sem colisao.
function NestView.setDino(model: Model, speciesId: string?, buildModel: ModelBuilder)
	removeDino(model)
	model:SetAttribute("Occupied", speciesId ~= nil)
	if speciesId == nil then
		return
	end
	local dino = buildModel(speciesId)
	dino.Name = NestView.DINO_NAME
	for _, descendant in dino:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
		end
	end
	local base = model.PrimaryPart
	if base ~= nil then
		-- GroundOffset (DinoModelFactory): distancia do pivo ate o chao do modelo.
		local ground = dino:GetAttribute("GroundOffset")
		local lift = if type(ground) == "number" then ground else 1.5
		dino:PivotTo(base.CFrame * CFrame.Angles(0, 0, -math.pi / 2) * CFrame.new(0, BASE_HEIGHT / 2 + lift, 0))
	end
	dino.Parent = model
end

function NestView.setUnlocked(model: Model, unlocked: boolean)
	model:SetAttribute("Unlocked", unlocked)
	local base = model.PrimaryPart
	if base ~= nil then
		base.Color = if unlocked then Colors.open else Colors.locked
	end
end

-- Texto do prompt (vem de Config/Strings, escolhido por quem monta a ilha).
function NestView.setPromptText(model: Model, actionText: string, objectText: string)
	local base = model.PrimaryPart
	local prompt = if base ~= nil then base:FindFirstChild(NestView.PROMPT_NAME) else nil
	if prompt ~= nil and prompt:IsA("ProximityPrompt") then
		prompt.ActionText = actionText
		prompt.ObjectText = objectText
	end
end

-- Modelo simples usado enquanto DinoModelFactory nao existe: uma esfera colorida por elemento.
local ELEMENT_COLORS: { [string]: Color3 } = {
	Fire = Color3.fromRGB(230, 90, 50),
	Water = Color3.fromRGB(70, 150, 230),
	Nature = Color3.fromRGB(90, 190, 90),
	Earth = Color3.fromRGB(160, 120, 80),
}

function NestView.placeholderModel(speciesId: string, element: string?): Model
	local model = Instance.new("Model")
	model.Name = speciesId
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(3.5, 3.5, 3.5)
	body.Anchored = true
	body.Color = ELEMENT_COLORS[element or ""] or Color3.fromRGB(200, 200, 200)
	body.Parent = model
	model.PrimaryPart = body
	return model
end

return NestView
