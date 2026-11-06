--!strict
-- Limites de rede lidos de Config/Economy.RateLimits (fonte unica, compartilhada com a documentacao).
-- Dono: gameplay.

local Economy = require(game:GetService("ReplicatedStorage").Shared.Config.Economy)

local limits = Economy.RateLimits

return table.freeze({
	Global = limits.Global,
	Default = limits.Default,
	Rules = limits.Rules,
	RecentRequestIds = limits.RecentRequestIds,
})
