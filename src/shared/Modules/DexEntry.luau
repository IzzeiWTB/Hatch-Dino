--!strict
-- Logica pura do DinoDex: contagem de progresso e avaliacao de recompensas.
-- Nenhuma API do motor, nenhum servico. Usado por DexService (servidor) e pela UI (cliente).

local Species = require(script.Parent.Parent.Config.Species)
local Types = require(script.Parent.Parent.Types)

export type DexProgress = Types.DexProgress

-- Os ids de requisito usam minuscula ("rarity_common_complete"), mas o catalogo de especies
-- usa a forma canonica ("Common", "Fire"). Estes mapas ligam um ao outro.
local CANON_RARITY: { [string]: string } = {}
local CANON_ELEMENT: { [string]: string } = {}
for _, species in Species.List do
	CANON_RARITY[string.lower(species.rarity)] = species.rarity
	CANON_ELEMENT[string.lower(species.element)] = species.element
end

-- Contagem de especies descobertas, por elemento e raridade.
-- Usa o catologo real (Species.List) para totais; discovered e um mapa {speciesId = true}.
function progress(discovered: { [string]: boolean }): DexProgress
	local total = #Species.List
	local found = 0
	local byElement: { [string]: number } = {}
	local byRarity: { [string]: number } = {}

	-- Inicializa ZERO para todos os elementos e raridades do catalogo.
	for _, species in Species.List do
		byElement[species.element] = 0
		byRarity[species.rarity] = 0
	end

	-- Só incrementa quando descoberto.
	for _, species in Species.List do
		if discovered[species.id] then
			found += 1
			byElement[species.element] += 1
			byRarity[species.rarity] += 1
		end
	end

	return {
		total = total,
		discovered = found,
		byElement = byElement,
		byRarity = byRarity,
	}
end

-- Mapa de requirement -> total de especies necessarias (dinamico, do catalogo).
local REQUIREMENT_TOTALS: { [string]: number } = {}

-- Rarity totals: quantas especies existem por raridade. O id usa minuscula, igual ao catalogo de recompensas.
for _, species in Species.List do
	local key = `rarity_{string.lower(species.rarity)}_complete`
	if REQUIREMENT_TOTALS[key] == nil then
		local count = 0
		for _, s in Species.List do
			if s.rarity == species.rarity then
				count += 1
			end
		end
		REQUIREMENT_TOTALS[key] = count
	end
end

-- Element totals: quantas especies existem por elemento. O id usa minuscula, igual ao catalogo de recompensas.
for _, species in Species.List do
	local key = `element_{string.lower(species.element)}_complete`
	if REQUIREMENT_TOTALS[key] == nil then
		local count = 0
		for _, s in Species.List do
			if s.element == species.element then
				count += 1
			end
		end
		REQUIREMENT_TOTALS[key] = count
	end
end

REQUIREMENT_TOTALS["dex_complete"] = #Species.List

-- Avalia recompensas pendentes baseadas nas especies descobertas.
-- Devolve um mapa { requirement = true } para recompensas que devem ser desbloqueadas.
function evaluateRewards(discovered: { [string]: boolean }): { [string]: boolean }
	local unlocked: { [string]: boolean } = {}
	local prog = progress(discovered)

	-- First discovery por especie.
	for _, species in Species.List do
		if discovered[species.id] then
			local req = `first_{species.id}`
			unlocked[req] = true
		end
	end

	-- First discovery por raridade: qualquer especie daquela raridade descoberta vale.
	for _, species in Species.List do
		if discovered[species.id] then
			unlocked[`first_{species.rarity}`] = true
		end
	end

	-- Rarity complete.
	for rarity in REQUIREMENT_TOTALS do
		if string.match(rarity, "^rarity_(.+)_complete$") then
			local rName = string.match(rarity, "^rarity_(.+)_complete$")
			if rName then
				local total = REQUIREMENT_TOTALS[rarity]
				local canonical = CANON_RARITY[string.lower(rName)]
				if canonical and prog.byRarity[canonical] >= total then
					unlocked[rarity] = true
				end
			end
		end
	end

	-- Element complete.
	for element in REQUIREMENT_TOTALS do
		if string.match(element, "^element_(.+)_complete$") then
			local eName = string.match(element, "^element_(.+)_complete$")
			if eName then
				local total = REQUIREMENT_TOTALS[element]
				local canonical = CANON_ELEMENT[string.lower(eName)]
				if canonical and prog.byElement[canonical] >= total then
					unlocked[element] = true
				end
			end
		end
	end

	-- Dex complete.
	if prog.discovered >= prog.total then
		unlocked["dex_complete"] = true
	end

	return unlocked
end

-- Verifica se um requisito especifico foi atendido.
function requirementMet(requirement: string, discovered: { [string]: boolean }): boolean
	local prog = progress(discovered)

	-- First discovery: por especie ("first_mossling") ou por raridade ("first_Common").
	local firstId = string.match(requirement, "^first_(.+)$")
	if firstId then
		if Species.ById[firstId] then
			return discovered[firstId] == true
		end
		local canonical = CANON_RARITY[string.lower(firstId)]
		if canonical then
			for _, species in Species.List do
				if species.rarity == canonical and discovered[species.id] then
					return true
				end
			end
		end
		return false
	end

	-- Rarity complete.
	local rName = string.match(requirement, "^rarity_(.+)_complete$")
	if rName then
		local total = REQUIREMENT_TOTALS[requirement] or 0
		local canonical = CANON_RARITY[string.lower(rName)]
		if canonical == nil then
			return false
		end
		return prog.byRarity[canonical] >= total
	end

	-- Element complete.
	local eName = string.match(requirement, "^element_(.+)_complete$")
	if eName then
		local total = REQUIREMENT_TOTALS[requirement] or 0
		local canonical = CANON_ELEMENT[string.lower(eName)]
		if canonical == nil then
			return false
		end
		return prog.byElement[canonical] >= total
	end

	-- Dex complete.
	if requirement == "dex_complete" then
		return prog.discovered >= prog.total
	end

	return false
end

return {
	progress = progress,
	evaluateRewards = evaluateRewards,
	requirementMet = requirementMet,
}
