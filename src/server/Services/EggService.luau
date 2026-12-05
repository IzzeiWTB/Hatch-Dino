--!strict
-- Ovos: criacao, incubacao e eclosao com sorteio. Unico servico que escreve em `eggs` e `stats.eggsHatched`.
-- Dono: gameplay. Contrato: docs/ARCHITECTURE.md secoes 6, 7 (Etapa 3) e GDD secao 4.
--   * O sorteio acontece so aqui, no servidor, em `Roll`, que recebe o gerador (teste deterministico).
--   * Entre validar e alterar nao ha yield. O ovo some na mesma passada que o dinossauro nasce, entao
--     nenhuma segunda requisicao consegue chocar o mesmo ovo. RequestSave vem depois da alteracao.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local StatFormula = require(ReplicatedStorage.Shared.Config.StatFormula)
local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)
local DinoService = require(script.Parent.DinoService)

local EggService = {}
EggService.Name = "EggService"

-- Sinal disparado apos um ovo chocar com sucesso: (player, speciesId)
EggService.Hatched = Signal.new()

export type Generator = { NextInteger: (self: any, min: number, max: number) -> number, [any]: any }

local generator: Generator = Random.new() :: any

-- Troca o gerador (teste). Em producao e um Random sem semente fixa.
function EggService.SetRandom(replacement: Generator?)
	generator = replacement or (Random.new() :: any)
end

-- Sorteia especie e atributos individuais de um ovo. Primeiro a especie, depois hp, attack, defense, speed.
function EggService.Roll(eggTypeId: string, random: Generator): (string, Types.Individual)
	local eggType = Eggs.ById[eggTypeId]
	if eggType == nil then
		error(`unknown egg type {eggTypeId}`, 2)
	end
	local point = random:NextInteger(1, Eggs.TotalBp)
	local speciesId = eggType.drops[#eggType.drops].speciesId
	local accumulated = 0
	for _, drop in eggType.drops do
		accumulated += drop.chanceBp
		if point <= accumulated then
			speciesId = drop.speciesId
			break
		end
	end
	local max = StatFormula.IndividualMax
	local individual: Types.Individual = {
		hp = random:NextInteger(0, max),
		attack = random:NextInteger(0, max),
		defense = random:NextInteger(0, max),
		speed = random:NextInteger(0, max),
	}
	return speciesId, individual
end

local function storedCount(data: Types.PlayerData): number
	local total = 0
	for _, egg in data.eggs do
		if egg.state == "stored" then
			total += 1
		end
	end
	return total
end

-- Quantos ovos guardados ainda cabem.
function EggService.FreeStorage(player: Player): number
	local data = DataService.Get(player)
	if data == nil then
		return 0
	end
	return math.max(0, Economy.MaxStoredEggs - storedCount(data))
end

-- Cria um ovo guardado. INVENTORY_FULL no limite de Economy.MaxStoredEggs.
function EggService.Create(player: Player, eggTypeId: string): (Types.EggRecord?, string)
	local data = DataService.Get(player)
	if data == nil then
		return nil, ErrorCodes.NOT_LOADED
	end
	if Eggs.ById[eggTypeId] == nil then
		return nil, ErrorCodes.NOT_FOUND
	end
	if storedCount(data) >= Economy.MaxStoredEggs then
		return nil, ErrorCodes.INVENTORY_FULL
	end
	local id = Guid.new()
	local egg: Types.EggRecord = { id = id, eggTypeId = eggTypeId, state = "stored" }
	data.eggs[id] = egg
	DataService.MarkDirty(player, "eggs")
	return egg, ErrorCodes.OK
end

function EggService.StartIncubation(player: Player, eggId: string, slot: number): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	local egg = data.eggs[eggId]
	if egg == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	if egg.state ~= "stored" then
		return false, ErrorCodes.EGG_BUSY
	end
	local eggType = Eggs.ById[egg.eggTypeId]
	if eggType == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	if slot < 1 or slot % 1 ~= 0 or slot > data.island.incubatorSlots then
		return false, ErrorCodes.PREREQUISITE_MISSING
	end
	for _, other in data.eggs do
		if other.state == "incubating" and other.incubatorSlot == slot then
			return false, ErrorCodes.INCUBATOR_FULL
		end
	end

	local now = DataService.Now()
	egg.state = "incubating"
	egg.incubatorSlot = slot
	egg.startedAt = now
	egg.hatchAt = now + eggType.incubationSeconds
	DataService.MarkDirty(player, "eggs")
	return true, ErrorCodes.OK
end

-- Choca o ovo. Devolve (ok, codigo, { dinoId, speciesId }). Nao cede.
function EggService.Hatch(player: Player, eggId: string): (boolean, string, { [string]: any }?)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED, nil
	end
	local egg = data.eggs[eggId]
	if egg == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end
	if egg.state ~= "incubating" or egg.hatchAt == nil or DataService.Now() < egg.hatchAt then
		return false, ErrorCodes.EGG_NOT_READY, nil
	end
	if Eggs.ById[egg.eggTypeId] == nil then
		return false, ErrorCodes.NOT_FOUND, nil
	end

	local speciesId, individual = EggService.Roll(egg.eggTypeId, generator)
	local dino, code = DinoService.Create(player, speciesId, individual)
	if dino == nil then
		return false, code, nil
	end
	data.eggs[eggId] = nil
	data.stats.eggsHatched += 1
	DataService.MarkDirty(player, "eggs")
	DataService.MarkDirty(player, "stats")

	-- Ponto critico: pede o save (agrupado, sem ceder). A resposta nao espera o DataStore.
	DataService.RequestSave(player)
	EggService.Hatched:Fire(player, speciesId)
	return true, ErrorCodes.OK, { dinoId = dino.id, speciesId = speciesId }
end

function EggService.Init()
	ActionRouter.Register(
		Actions.StartIncubation,
		Schema.object({ eggId = Schema.id(), slot = Schema.integer(1, 64) }),
		function(player, payload)
			local ok, code = EggService.StartIncubation(player, payload.eggId, payload.slot)
			return ok, code
		end
	)
	ActionRouter.Register(Actions.HatchEgg, Schema.object({ eggId = Schema.id() }), function(player, payload)
		return EggService.Hatch(player, payload.eggId)
	end)
end

return EggService
