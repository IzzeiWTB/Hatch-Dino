--!strict
-- Identificadores unicos. O servidor gera ids de dados; o cliente gera apenas requestId.

local HttpService = game:GetService("HttpService")

local Guid = {}

function Guid.new(): string
	return HttpService:GenerateGUID(false)
end

return Guid
