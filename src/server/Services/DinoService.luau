--!strict
-- Dinossauros do jogador: criacao, consulta, XP, equipe, favoritos e fusao. Unico servico que escreve em `dinos` e `team`
-- (o vinculo dino <-> ninho e escrito junto, em IslandService). Dono: gameplay.
-- Contrato: docs/ARCHITECTURE.md secoes 6 e 7.
--   * Create devolve INVENTORY_FULL em Economy.MaxDinos.
--   * Nenhuma funcao daqui cede: validar e alterar acontecem sem yield.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local RemoteNames = require(ReplicatedStorage.Shared.Constants.RemoteNames)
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
local Remotes = require(script.Parent.Parent.Net.Remotes)

-- EconomyService e carregado sob demanda para evitar dependencia ciclica.
local _EconomyService: any = nil
local function getEconomyService()
	if _EconomyService == nil then
		_EconomyService = (require :: any)(script.Parent.EconomyService)
	end
	return _EconomyService
end

local remotes = Remotes.Setup(ReplicatedStorage)

local FUSION_COST = 250

local DinoService = {}
DinoService.Name = "DinoService"

-- (player, dinoId, newLevel)
DinoService.LevelUp = Signal.new()

local TEAM_SIZE = 3

local battleGate: ((player: Player) -> boolean) | nil = nil

-- BattleService informa se o jogador esta em batalha; SetTeam e recusado com IN_BATTLE.
function DinoService.SetBattleGate(gate: ((player: Player) -> boolean) | nil)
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
		mutationId = nil,
		skillIds = table.clone(species.skillIds),
		nestId = nil,
		obtainedAt = DataService.Now(),
		favorite = false,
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
	local team = table.clone(dinoIds)
	data.team = team
	DataService.MarkDirty(player, "team")
	return true, ErrorCodes.OK
end

function DinoService.SetTeam(player: Player, dinoIds: { string }): (boolean, string)
	return setTeam(player, dinoIds)
end

-- Alterna o favorito de um dinossauro.
function DinoService.SetFavorite(player: Player, dinoId: string, favorite: boolean): (boolean, string)
	local data = DataService.Get(player)
	if data == nil then
		return false, ErrorCodes.NOT_LOADED
	end
	local dino = data.dinos[dinoId]
	if dino == nil then
		return false, ErrorCodes.NOT_FOUND
	end
	dino.favorite = favorite
	DataService.MarkDirty(player, "dinos")
	return true, ErrorCodes.OK
end

-- Fusao: combina dois dinossauros da MESMA especie.
-- Requisitos:
--   - Ambos sao do jogador
--   - Nao estao em nenhum ninho
--   - Estao abaixo do nivel maximo
-- Resultado: um dino com pontos individuais redistribuidos (0-IndividualMax cada) e uma mutacao aleatoria.
-- O segundo dino e removido do inventario (consumido).
local MUTATION_IDS =
	table.freeze({ "balanced", "strong_hp", "strong_atk", "strong_def", "strong_spd", "elite", "ancient", "swift" })
local RNG = Random.new() -- seeded RNG for deterministic merge outcomes

function DinoService.Merge(player: Player, dinoAId: string, dinoBId: string): (Types.DinoRecord?, string)
	local data = DataService.Get(player)
	if data == nil then
		return nil, ErrorCodes.NOT_LOADED
	end

	local dinoA = data.dinos[dinoAId]
	local dinoB = data.dinos[dinoBId]
	if dinoA == nil or dinoB == nil then
		return nil, ErrorCodes.NOT_FOUND
	end

	if dinoA.speciesId ~= dinoB.speciesId then
		return nil, ErrorCodes.SAME_SPECIES_REQUIRED
	end

	if dinoA.nestId ~= nil or dinoB.nestId ~= nil then
		return nil, ErrorCodes.DINO_IN_NEST_MERGE
	end

	if dinoA.level >= Economy.MaxLevel or dinoB.level >= Economy.MaxLevel then
		return nil, ErrorCodes.MAX_LEVEL_MERGE
	end

	-- Custo em gems
	if not getEconomyService().Spend(player, "gems", FUSION_COST, "fusion") then
		return nil, ErrorCodes.INSUFFICIENT_GEMS_MERGE
	end

	-- Escolhe o dino que fica (o de nivel mais alto; empate: dinoA)
	local keeper = if dinoB.level > dinoA.level then dinoB else dinoA
	local consumed = if dinoB.level > dinoA.level then dinoA else dinoB

	-- Redistribui pontos individuais (1 a IndividualMax por atributo)
	local rollPoint: (number, number) -> number = function(prev: number, other: number): number
		local newTotal = prev + other + RNG:NextInteger(1, StatFormula.IndividualMax)
		return math.min(math.floor(newTotal / 2), StatFormula.IndividualMax)
	end

	keeper.individual = {
		hp = rollPoint(keeper.individual.hp, consumed.individual.hp),
		attack = rollPoint(keeper.individual.attack, consumed.individual.attack),
		defense = rollPoint(keeper.individual.defense, consumed.individual.defense),
		speed = rollPoint(keeper.individual.speed, consumed.individual.speed),
	}

	-- Mutacao aleatoria (pode repetir)
	local pool = table.clone(MUTATION_IDS)
	for i = #pool, 2, -1 do
		local j = RNG:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	keeper.mutationId = pool[RNG:NextInteger(1, #pool)]

	data.dinos[consumed.id] = nil
	DataService.MarkDirty(player, "dinos")

	return keeper, ErrorCodes.OK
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
	ActionRouter.Register(Actions.FavoriteDino, Schema.object({ dinoId = Schema.id() }), function(player, payload)
		local data = DataService.Get(player)
		if data == nil then
			return false, ErrorCodes.NOT_LOADED
		end
		local dino = data.dinos[payload.dinoId]
		if dino == nil then
			return false, ErrorCodes.NOT_FOUND
		end
		local ok, code = DinoService.SetFavorite(player, payload.dinoId, not dino.favorite)
		return ok, code
	end)
	ActionRouter.Register(
		Actions.MergeDinos,
		Schema.object({ dinoAId = Schema.id(), dinoBId = Schema.id() }),
		function(player, payload)
			local dino, code = DinoService.Merge(player, payload.dinoAId, payload.dinoBId)
			return dino ~= nil, code
		end
	)

	-- Level up: envia GameEvent para o cliente exibir notificacao.
	DinoService.LevelUp:Connect(function(player: Player, dinoId: string, newLevel: number)
		local remote = remotes[RemoteNames.GameEvent]
		if remote then
			remote:FireClient(player, {
				kind = "levelUp",
				payload = { dinoId = dinoId, level = newLevel },
			})
		end
	end)
end

return DinoService
