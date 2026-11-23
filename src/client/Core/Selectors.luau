--!strict
-- Leituras derivadas do estado publico. Funcoes puras: a interface nunca calcula regra de jogo,
-- so escolhe o que mostrar a partir de dados que o servidor ja enviou.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Island = require(ReplicatedStorage.Shared.Config.Island)

type PublicState = Types.PublicState

local Selectors = {}

function Selectors.wallet(state: PublicState?, currency: Types.Currency): number?
	if state == nil then
		return nil
	end
	return state.wallet[currency]
end

-- Ovos incubando cujo `hatchAt` (relogio do servidor) ja passou. Usado apenas para o selo do botao Hatch;
-- quem decide se o ovo pode abrir e o servidor em HatchEgg.
function Selectors.readyEggCount(state: PublicState?, now: number): number
	if state == nil then
		return 0
	end
	local count = 0
	for _, egg in state.eggs do
		local hatchAt = egg.hatchAt
		if egg.state == "incubating" and hatchAt ~= nil and hatchAt <= now then
			count += 1
		end
	end
	return count
end

-- Nivel da melhoria de producao (0 sem melhoria).
function Selectors.productionLevel(state: PublicState?): number
	if state == nil then
		return 0
	end
	return state.upgrades.production or 0
end

-- Nivel da melhoria de incubadora (0 sem melhoria).
function Selectors.incubatorLevel(state: PublicState?): number
	if state == nil then
		return 0
	end
	return state.upgrades.incubator or 0
end

-- Ovos guardados, em ordem estavel (por id).
function Selectors.storedEggs(state: PublicState?): { Types.EggRecord }
	local list = {}
	if state then
		for _, egg in state.eggs do
			if egg.state == "stored" then
				table.insert(list, egg)
			end
		end
	end
	table.sort(list, function(a, b)
		return a.id < b.id
	end)
	return list
end

-- Ovo incubando em cada vaga da incubadora (indice = vaga). Vagas livres ficam sem valor.
function Selectors.incubatorSlots(state: PublicState?): { [number]: Types.EggRecord }
	local slots: { [number]: Types.EggRecord } = {}
	if state then
		for _, egg in state.eggs do
			local slot = egg.incubatorSlot
			if egg.state == "incubating" and slot ~= nil then
				slots[slot] = egg
			end
		end
	end
	return slots
end

-- Primeira vaga livre da incubadora, ou nil se todas estiverem ocupadas.
function Selectors.freeIncubatorSlot(state: PublicState?): number?
	if state == nil then
		return nil
	end
	local used = Selectors.incubatorSlots(state)
	for slot = 1, state.island.incubatorSlots do
		if used[slot] == nil then
			return slot
		end
	end
	return nil
end

export type NestInfo = { id: string, index: number, record: Types.NestRecord?, unlocked: boolean }

-- Os ninhos da ilha na ordem de Config/Island. Ninho sem registro conta como bloqueado.
function Selectors.nests(state: PublicState?): { NestInfo }
	local list = {}
	for index, id in Island.NestIds do
		local record = if state then state.island.nests[id] else nil
		table.insert(list, { id = id, index = index, record = record, unlocked = record ~= nil and record.unlocked })
	end
	return list
end

return Selectors
