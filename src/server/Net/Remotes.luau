--!strict
-- Cria os RemoteEvents em ReplicatedStorage.Remotes (nomes em Constants/RemoteNames). Dono: gameplay.
-- Servicos nunca criam RemoteEvent proprio: toda acao do cliente passa pelo ActionRouter.

local RemoteNames = require(game:GetService("ReplicatedStorage").Shared.Constants.RemoteNames)

local Remotes = {}

-- Idempotente: reaproveita a pasta e os eventos que ja existirem.
function Remotes.Setup(parent: Instance?): { [string]: RemoteEvent }
	local root: Instance = parent or game:GetService("ReplicatedStorage")
	local folder = root:FindFirstChild(RemoteNames.Folder)
	if folder == nil then
		local created = Instance.new("Folder")
		created.Name = RemoteNames.Folder
		created.Parent = root
		folder = created
	end
	local folderInstance = folder :: Instance

	local events: { [string]: RemoteEvent } = {}
	for key, name in RemoteNames :: { [string]: string } do
		if key ~= "Folder" then
			local event = folderInstance:FindFirstChild(name)
			if event == nil then
				local created = Instance.new("RemoteEvent")
				created.Name = name
				created.Parent = folderInstance
				event = created
			end
			events[name] = event :: RemoteEvent
		end
	end
	return events
end

return Remotes
