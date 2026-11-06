--!strict
-- Ordem de inicializacao: todos os Init (registram acoes e sinais) e depois todos os Start.
-- Init nao pode depender de outro servico ja iniciado.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)

export type Service = {
	Name: string?,
	Init: (() -> ())?,
	Start: (() -> ())?,
}

local Bootstrap = {}

local actionCount = 0
for _ in Actions do
	actionCount += 1
end
Bootstrap.ActionCount = actionCount

function Bootstrap.Collect(folder: Instance?): { Service }
	local services: { Service } = {}
	if folder == nil then
		warn("Bootstrap: Services folder not found, no service will run")
		return services
	end
	local children = folder:GetChildren()
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)
	for _, child in children do
		if child:IsA("ModuleScript") then
			local service = (require :: any)(child)
			service.Name = service.Name or child.Name
			table.insert(services, service)
		end
	end
	return services
end

function Bootstrap.Run(services: { Service })
	for _, service in services do
		if service.Init then
			local ok, err = pcall(service.Init :: () -> any)
			if not ok then
				error(`{service.Name or "Service"} failed to Init: {err}`, 0)
			end
		end
	end
	for _, service in services do
		if service.Start then
			task.spawn(service.Start)
		end
	end
end

return Bootstrap
