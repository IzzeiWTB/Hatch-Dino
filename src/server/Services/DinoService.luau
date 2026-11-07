--!strict
-- Dinossauros do jogador: criacao, consulta, XP e equipe. Unico servico que escreve em `dinos` e `team`
-- (o vinculo dino <-> ninho e escrito junto, em IslandService). Dono: gameplay.
-- Contrato: docs/ARCHITECTURE.md secoes 6 e 7.
--   * Create devolve INVENTORY_FULL em Economy.MaxDinos.
--   * Nenhuma funcao daqui cede: validar e alterar acontecem sem yield.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local StatFormula = require(ReplicatedStorage.Shared.Config.StatFormula)
local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Schema = require(ReplicatedStorage.Shared.Modules.Schema)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Xp = require(ReplicatedStorage.Shared.Modules.Xp)
local Types = require(ReplicatedStorage.Shared.Types)

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local DataService = require(script.Parent.DataService)

local DinoService = {}
DinoService.Name = "DinoService"

-- (player, dinoId, newLevel)
DinoService.LevelUp = Signal.new()

local TEAM_SIZE = 3

local battleGate: ((player: Player) -> boolean)? = nil

-- BattleService informa se o jogador esta em batalha; SetTeam e recusado com IN_BATTLE.
function DinoService.SetBattleGate(gate: ((player: Player) -> boolean)?)
	battleGate = gate
end

local function sanitizePoint(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, StatFormula.IndividualMax)
end

-- Cria um dinossauro no inventario. `individual` vem do sorteio do EggService (0 a IndividualMax).
function DinoService.Create(
	player: Player,
	speciesId: string,
	individual: Types.Individual?
): (Types.DinoRecord?, string)
	local data = DataService.Get(player)
	if data == nil then
		return nil, ErrorCodes.NOT_LOADED
	end
	local species = Species.ById[speciesId]
	if species == nil then
		return nil, ErrorCodes.NOT_FOUND
	end
	local count = 0
	for _ in data.dinos do
		count += 1
	end
	if count >= Economy.MaxDinos then
		return nil, ErrorCodes.INVENTORY_FULL
	end

	local points = individual or { hp = 0, attack = 0, defense = 0, speed = 0 }
	local id = Guid.new()
	local record: Types.DinoRecord = {
		id = id,
		speciesId = speciesId,
		level = 1,
		xp = 0,
		individual = {
			hp = sanitizePoint(points.hp),
			attack = sanitizePoint(points.attack),
			defense = sanitizePoint(points.defense),
			speed = sanitizePoint(points.speed),
		},
		skillIds = table.clone(species.skillIds),
		obtainedAt = DataService.Now(),
	}
	data.dinos[id] = record
	DataService.MarkDirty(player, "dinos")
	return record, ErrorCodes.OK
end

function DinoService.Get(player: Player, dinoId: string): Types.DinoRecord?
	local data = DataService.Get(player)
	if data == nil or type(dinoId) ~= "string" then
		return nil
	end
	return data.dinos[dinoId]
end

-- Soma XP e devolve quantos niveis subiu (0 se o id nao e do jogador ou a quantidade e invalida).
function DinoService.AddXp(player: Player, dinoId: string, amount: number): number
	local dino = DinoService.Get(player, dinoId)
	if dino == nil or type(amount) ~= "number" or amount ~= amount or amount < 1 or amount == math.huge then
		return 0
	end
	local applied = Xp.apply(dino.level, dino.xp, math.floor(amount))
	dino.level = applied.level
	dino.xp = applied.xp
	DataService.MarkDirty(player, "dinos")
	if applied.levelsGained > 0 then
		DinoService.LevelUp:Fire(player, dinoId, applied.level)
	end
	return applied.levelsGained
end

-- Valida e troca a equipe (ate 3 dinossauros do proprio jogador, sem repetir).
local function setTeam(player: Player, dinoIds: { string }): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	if battleGate ~= nil and battleGate(player) then
		return false, ErrorCodes.IN_BATTLE
	end
	if #dinoIds > TEAM_SIZE then
		return false, ErrorCodes.TEAM_INVALID
	end
	local seen: { [string]: boolean } = {}
	for _, dinoId in dinoIds do
		if data.dinos[dinoId] == nil then
			return false, ErrorCodes.NOT_FOUND
		end
		if seen[dinoId] then
			return false, ErrorCodes.TEAM_INVALID
		end
		seen[dinoId] = true
	end
	local team: { string } = {}
	for index, dinoId in dinoIds do
		team[index] = dinoId
	end
	data.team = team
	DataService.MarkDirty(player, "team")
	return true, ErrorCodes.OK
end

function DinoService.SetTeam(player: Player, dinoIds: { string }): (boolean, string)
	return setTeam(player, dinoIds)
end

function DinoService.Init()
	ActionRouter.Register(
		Actions.SetTeam,
		Schema.object({ dinoIds = Schema.array(Schema.id(), TEAM_SIZE) }),
		function(player, payload)
			local ok, code = setTeam(player, payload.dinoIds)
			return ok, code
		end
	)
end

return DinoService
