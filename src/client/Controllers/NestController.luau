--!strict
-- Abre o painel do ninho quando o dono aciona o ProximityPrompt de um ninho da propria ilha.
-- O ninho e um Model com os atributos NestId e OwnerUserId (docs/ARCHITECTURE.md, Etapa 3). O prompt pode
-- estar dentro de uma Part do modelo, entao os atributos sao procurados no prompt e nos ancestrais.
-- A autorizacao de verdade e do servidor (AssignNest, CollectNest etc. validam contra os dados de quem envia);
-- aqui so evitamos abrir o painel de uma ilha alheia.

local NavigationController = require(script.Parent.NavigationController)

export type Dependencies = {
	-- ProximityPromptService.PromptTriggered: (prompt, player).
	PromptTriggered: { Connect: (self: any, handler: (prompt: Instance, player: any) -> ()) -> any },
	LocalUserId: number,
	Navigation: NavigationController.NavigationController,
}

export type NestController = {
	-- Trata um disparo de prompt. Devolve true se abriu o painel.
	Handle: (self: NestController, prompt: Instance, player: any) -> boolean,
	Destroy: (self: NestController) -> (),
}

local ATTRIBUTE_NEST = "NestId"
local ATTRIBUTE_OWNER = "OwnerUserId"
-- Profundidade maxima da busca (prompt -> Part -> Model...).
local MAX_DEPTH = 6

local NestController = {}

-- Procura o atributo subindo pela hierarquia a partir do prompt.
local function findAttribute(start: Instance, name: string): any
	local node: Instance? = start
	local depth = 0
	while node ~= nil and depth < MAX_DEPTH do
		local value = node:GetAttribute(name)
		if value ~= nil then
			return value
		end
		node = node.Parent
		depth += 1
	end
	return nil
end

-- Devolve nestId e dono do ninho a que o prompt pertence, se for um prompt de ninho.
function NestController.read(prompt: Instance): (string?, number?)
	local nestId = findAttribute(prompt, ATTRIBUTE_NEST)
	local owner = findAttribute(prompt, ATTRIBUTE_OWNER)
	if type(nestId) ~= "string" or type(owner) ~= "number" then
		return nil, nil
	end
	return nestId, owner
end

function NestController.new(deps: Dependencies): NestController
	local self = {} :: NestController

	function self.Handle(_, prompt: Instance, player: any): boolean
		if player == nil or player.UserId ~= deps.LocalUserId then
			return false
		end
		local nestId, owner = NestController.read(prompt)
		if nestId == nil or owner ~= deps.LocalUserId then
			return false
		end
		return deps.Navigation:Open(NavigationController.ScreenIds.NestPanel, { nestId = nestId })
	end

	local connection = deps.PromptTriggered:Connect(function(prompt: Instance, player: any)
		self:Handle(prompt, player)
	end)

	function self.Destroy(_)
		connection:Disconnect()
	end

	return self
end

return NestController
