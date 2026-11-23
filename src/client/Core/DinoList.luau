--!strict
-- Lista de dinossauros para as telas: monta, filtra e ordena. Funcoes puras sobre o estado do Store.
-- Atributos e producao vem de Stats.derive e Production.rate; nada e calculado a mao aqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Production = require(ReplicatedStorage.Shared.Modules.Production)
local Stats = require(ReplicatedStorage.Shared.Modules.Stats)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Types = require(ReplicatedStorage.Shared.Types)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)

type PublicState = Types.PublicState

export type Entry = {
	id: string,
	speciesId: string,
	name: string,
	rarity: Types.Rarity,
	element: string,
	level: number,
	xp: number,
	nestId: string?,
	-- Coins por segundo (0 para especie desconhecida).
	rate: number,
	favorite: boolean,
	dino: Types.DinoRecord,
}

export type Filter = { rarity: string?, element: string?, favoritesOnly: boolean?, search: string? }

local DinoList = {}

-- Especie desconhecida nao quebra a tela: usa o id como nome, Common e sem elemento.
function DinoList.speciesInfo(
	speciesId: string
): { name: string, rarity: Types.Rarity, element: string, known: boolean }
	local species = Species.ById[speciesId]
	if species == nil then
		return { name = speciesId, rarity = "Common", element = "None", known = false }
	end
	return { name = species.name, rarity = species.rarity, element = species.element, known = true }
end

function DinoList.entry(state: PublicState, dino: Types.DinoRecord): Entry
	local info = DinoList.speciesInfo(dino.speciesId)
	local rate = 0
	if info.known then
		rate = Production.rate(dino.speciesId, dino.level, state.upgrades.production or 0)
	end
	return {
		id = dino.id,
		speciesId = dino.speciesId,
		name = info.name,
		rarity = info.rarity,
		element = info.element,
		level = dino.level,
		xp = dino.xp,
		nestId = dino.nestId,
		rate = rate,
		favorite = dino.favorite,
		dino = dino,
	}
end

-- Atributos finais pela formula unica; nil para especie desconhecida.
function DinoList.stats(dino: Types.DinoRecord): Types.DerivedStats?
	if Species.ById[dino.speciesId] == nil then
		return nil
	end
	return Stats.derive(dino.speciesId, dino.level, dino.individual, dino.mutationId)
end

function DinoList.build(state: PublicState?): { Entry }
	local list = {}
	if state then
		for _, dino in state.dinos do
			table.insert(list, DinoList.entry(state, dino))
		end
	end
	return list
end

-- Filtro por raridade, elemento, favoritos e busca por nome.
function DinoList.filter(entries: { Entry }, filter: Filter): { Entry }
	local result = {}
	local query = if filter.search and #filter.search > 1 then string.lower(filter.search) else nil
	for _, entry in entries do
		if
			(filter.rarity == nil or entry.rarity == filter.rarity)
			and (filter.element == nil or entry.element == filter.element)
			and (filter.favoritesOnly == nil or filter.favoritesOnly == false or entry.favorite)
			and (query == nil or string.find(string.lower(entry.name), query, 1, true) ~= nil)
		then
			table.insert(result, entry)
		end
	end
	return result
end

-- Ordena por nivel. Empate: mais raro primeiro, depois nome e id, para a ordem nao mudar a cada atualizacao.
function DinoList.sortByLevel(entries: { Entry }, descending: boolean): { Entry }
	local result = table.clone(entries)
	table.sort(result, function(a, b)
		if a.level ~= b.level then
			if descending then
				return a.level > b.level
			end
			return a.level < b.level
		end
		local rankA, rankB = Rarity.rank(a.rarity), Rarity.rank(b.rarity)
		if rankA ~= rankB then
			return rankA > rankB
		end
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return result
end

function DinoList.sortByName(entries: { Entry }): { Entry }
	local result = table.clone(entries)
	table.sort(result, function(a, b)
		if a.name ~= b.name then
			return a.name < b.name
		end
		return a.id < b.id
	end)
	return result
end

function DinoList.sortByProduction(entries: { Entry }, descending: boolean): { Entry }
	local result = table.clone(entries)
	table.sort(result, function(a, b)
		if a.rate ~= b.rate then
			if descending then
				return a.rate > b.rate
			end
			return a.rate < b.rate
		end
		return a.id < b.id
	end)
	return result
end

-- Conta quantas especies distintas o jogador possui (para a tela de colecao).
function DinoList.collectionCount(state: PublicState): { total: number, owned: number }
	local total = 0
	local owned: { [string]: boolean } = {}
	for _, dino in state.dinos do
		owned[dino.speciesId] = true
		total += 1
	end
	local speciesTotal = 0
	for _ in Species.ById do
		speciesTotal += 1
	end
	return { total = speciesTotal, owned = #table.create(#owned, nil) }
end

return DinoList
