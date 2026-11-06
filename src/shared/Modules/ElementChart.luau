--!strict
-- Multiplicador de dano entre elementos. Funcao pura, sem estado.

local Types = require(script.Parent.Parent.Types)
local Elements = require(script.Parent.Parent.Config.Elements)

local ElementChart = {}

local function assertKnown(config: Elements.ElementsConfig, element: string)
	if table.find(config.Order, element :: Types.Element) == nil then
		error(`unknown element {element}`, 3)
	end
end

-- Forte: StrongMultiplier. Fraco: WeakMultiplier. Depois, o multiplicador defensivo do alvo.
function ElementChart.multiplier(
	attacker: Types.Element,
	defender: Types.Element,
	config: Elements.ElementsConfig?
): number
	local chart = config or Elements
	assertKnown(chart, attacker)
	assertKnown(chart, defender)

	local result = 1
	if chart.Advantage[attacker] == defender then
		result = chart.StrongMultiplier
	elseif chart.Advantage[defender] == attacker then
		result = chart.WeakMultiplier
	end

	local defense = chart.DefenseMultiplier[defender]
	if defense ~= nil then
		result *= defense
	end
	return result
end

return ElementChart
