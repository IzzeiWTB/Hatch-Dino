--!strict
-- Ordem de resolucao de uma rodada: defesa primeiro, depois maior velocidade. Empates pela RNG.

local Rng = require(script.Parent.Rng)

export type Entry = { unitId: string, speed: number, guard: boolean }

local TurnOrder = {}

-- Devolve os unitIds em ordem de acao. Nao altera a lista recebida.
function TurnOrder.sort(entries: { Entry }, rng: Rng.Rng): { string }
	-- Ordem inicial estavel para que o sorteio dos empates nao dependa da ordem de entrada.
	local items = table.clone(entries)
	table.sort(items, function(a, b)
		return a.unitId < b.unitId
	end)

	local keyed = {}
	for _, entry in items do
		table.insert(keyed, { entry = entry, tiebreak = rng:next() })
	end

	table.sort(keyed, function(a, b)
		if a.entry.guard ~= b.entry.guard then
			return a.entry.guard
		end
		if a.entry.speed ~= b.entry.speed then
			return a.entry.speed > b.entry.speed
		end
		return a.tiebreak < b.tiebreak
	end)

	local order = {}
	for _, item in keyed do
		table.insert(order, item.entry.unitId)
	end
	return order
end

return TurnOrder
