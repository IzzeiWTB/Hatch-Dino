--!strict
-- Valores padrao, completar campos faltantes, validacao de invariantes e visao publica do save.
-- Modulo puro (sem API do motor). Contrato: docs/ARCHITECTURE.md secoes 5 e 6. Dono: gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local StatFormula = require(ReplicatedStorage.Shared.Config.StatFormula)
local Types = require(ReplicatedStorage.Shared.Types)

export type PlayerData = Types.PlayerData
export type PublicState = Types.PublicState

local PlayerData = {}

-- Versao atual do formato. Migrations.CURRENT precisa ser igual (verificado em teste).
PlayerData.SCHEMA_VERSION = 2

-- Chaves de PlayerData enviadas ao cliente (PublicState).
PlayerData.PUBLIC_KEYS = table.freeze({
	"wallet",
	"dinos",
	"eggs",
	"team",
	"island",
	"upgrades",
	"cosmetics",
	"tutorial",
	"stats",
	"settings",
	"dex",
})

function PlayerData.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value :: any do
		copy[key] = PlayerData.deepCopy(item)
	end
	return copy :: any
end

local function newNests(now: number): { [string]: Types.NestRecord }
	local nests: { [string]: Types.NestRecord } = {}
	for index, nestId in Island.NestIds do
		nests[nestId] = { dinoId = nil, lastCollectedAt = now, unlocked = index <= Island.StartingUnlockedNests }
	end
	return nests
end

-- Perfil novo. Com `newId`, nasce com o primeiro ovo (Basic Egg guardado); sem ele, nenhum ovo.
function PlayerData.new(now: number, newId: (() -> string)?): PlayerData
	local eggs: { [string]: Types.EggRecord } = {}
	if newId ~= nil then
		local eggId = newId()
		eggs[eggId] = { id = eggId, eggTypeId = Eggs.TutorialEggId, state = "stored" }
	end
	return {
		schemaVersion = PlayerData.SCHEMA_VERSION,
		wallet = {
			coins = Economy.Starting.coins,
			gems = Economy.Starting.gems,
			food = Economy.Starting.food,
		},
		dinos = {},
		eggs = eggs,
		team = {},
		island = {
			tier = Island.StartingTier,
			expansions = {},
			decorations = {},
			nests = newNests(now),
			incubatorSlots = Island.StartingIncubatorSlots,
		},
		upgrades = {},
		cosmetics = { owned = {}, equipped = {} },
		tutorial = { step = 0, completed = false, rewarded = {} },
		stats = {
			lifetimeCoins = 0,
			eggsHatched = 0,
			battlesPlayed = 0,
			battlesWon = 0,
			battleScore = 0,
			seasonBest = {},
		},
		settings = { musicVolume = 0.5, sfxVolume = 0.5, fastHatch = false },
		grants = {},
		dex = { discovered = {}, unlocked = {}, rewardsClaimed = {} },
		meta = { createdAt = now, lastSavedAt = now, lastSeenAt = now },
	}
end

-- Preenche campos que faltam (save antigo ou parcial) sem tocar no que ja existe.
-- Mapas abertos (dinos, eggs, upgrades, grants, team) nunca recebem entradas padrao.
local function fill(target: { [any]: any }, defaults: { [any]: any })
	for key, defaultValue in defaults do
		local current = target[key]
		if current == nil then
			target[key] = PlayerData.deepCopy(defaultValue)
		elseif type(current) == "table" and type(defaultValue) == "table" and next(defaultValue) ~= nil then
			fill(current, defaultValue)
		end
	end
end

local OPEN_MAPS = { dinos = true, eggs = true, upgrades = true, grants = true, team = true, dex = true }

function PlayerData.reconcile(data: any, now: number): PlayerData
	local defaults: any = PlayerData.new(now)
	for key, defaultValue in defaults do
		if data[key] == nil then
			data[key] = defaultValue
		elseif not OPEN_MAPS[key] and type(defaultValue) == "table" and type(data[key]) == "table" then
			fill(data[key], defaultValue)
		end
	end

	-- Registros dentro de mapas abertos: preenche campos que entraram depois do save
	-- (favorito, stats individuais, data de obtencao) sem criar entradas novas.
	local dinoDefaults = {
		individual = { hp = 0, attack = 0, defense = 0, speed = 0 },
		skillIds = {},
		obtainedAt = now,
		favorite = false,
	}
	for _, dino in data.dinos do
		if type(dino) == "table" then
			fill(dino, dinoDefaults)
		end
	end
	for _, egg in data.eggs do
		if type(egg) == "table" then
			fill(egg, { state = "stored" })
		end
	end
	return data
end

-- Numero finito: rejeita NaN e infinito, que quebram contas e comparacoes.
local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value < math.huge and value > -math.huge
end

local function isMoney(value: any): boolean
	return isFinite(value) and value >= 0 and value % 1 == 0 and value <= Economy.MaxWallet
end

local function isCount(value: any): boolean
	return isFinite(value) and value >= 0 and value % 1 == 0 and value < 2 ^ 53
end

-- Inteiro dentro de um intervalo fechado.
local function isIntInRange(value: any, min: number, max: number): boolean
	return isCount(value) and value >= min and value <= max
end

local function isFlag(value: any): boolean
	return type(value) == "boolean"
end

-- Mapa cujos valores sao todos booleanos.
local function isFlagMap(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for _, item in value do
		if not isFlag(item) then
			return false
		end
	end
	return true
end

-- Mapa cujos valores sao todos inteiros nao negativos.
local function isCountMap(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for _, item in value do
		if not isCount(item) then
			return false
		end
	end
	return true
end

-- Lista de strings.
local function isStringList(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	for _, item in value do
		if type(item) ~= "string" then
			return false
		end
	end
	return true
end

-- Confere as invariantes da secao 6. Devolve false e o motivo quando o save nao e confiavel.
function PlayerData.validate(data: any): (boolean, string?)
	if type(data) ~= "table" then
		return false, "data is not a table"
	end
	if data.schemaVersion ~= PlayerData.SCHEMA_VERSION then
		return false, "unexpected schemaVersion"
	end
	for _, key in
		{
			"wallet",
			"dinos",
			"eggs",
			"team",
			"island",
			"upgrades",
			"cosmetics",
			"tutorial",
			"stats",
			"settings",
			"meta",
			"grants",
			"dex",
		}
	do
		if type(data[key]) ~= "table" then
			return false, `{key} is missing`
		end
	end

	for _, currency in { "coins", "gems", "food" } do
		if not isMoney(data.wallet[currency]) then
			return false, `wallet.{currency} is invalid`
		end
	end
	for _, key in { "lifetimeCoins", "eggsHatched", "battlesPlayed", "battlesWon", "battleScore" } do
		if not isCount(data.stats[key]) then
			return false, `stats.{key} is invalid`
		end
	end
	if not isCountMap(data.stats.seasonBest) then
		return false, "stats.seasonBest is invalid"
	end

	-- Ajustes: volume entre 0 e 1 e a flag de incubacao rapida.
	for _, key in { "musicVolume", "sfxVolume" } do
		local volume = data.settings[key]
		if not isFinite(volume) or volume < 0 or volume > 1 then
			return false, `settings.{key} is invalid`
		end
	end
	if not isFlag(data.settings.fastHatch) then
		return false, "settings.fastHatch is invalid"
	end

	-- Tutorial: passo, flag e mapa de recompensas ja resgatadas.
	if not isCount(data.tutorial.step) then
		return false, "tutorial.step is invalid"
	end
	if not isFlag(data.tutorial.completed) then
		return false, "tutorial.completed is invalid"
	end
	if not isFlagMap(data.tutorial.rewarded) then
		return false, "tutorial.rewarded is invalid"
	end

	-- Cosméticos: posse em flags, equipado em id de texto.
	if not isFlagMap(data.cosmetics.owned) then
		return false, "cosmetics.owned is invalid"
	end
	for _, item in data.cosmetics.equipped do
		if type(item) ~= "string" then
			return false, "cosmetics.equipped is invalid"
		end
	end

	-- Melhorias: id de texto e nivel inteiro.
	for upgradeId, level in data.upgrades do
		if type(upgradeId) ~= "string" or not isCount(level) then
			return false, "upgrades is invalid"
		end
	end

	-- Ilha: tier, vagas de incubadora e mapas de expansao/decoracao.
	if not isCount(data.island.tier) then
		return false, "island.tier is invalid"
	end
	if not isCount(data.island.incubatorSlots) then
		return false, "island.incubatorSlots is invalid"
	end
	if not isFlagMap(data.island.expansions) or not isFlagMap(data.island.decorations) then
		return false, "island maps are invalid"
	end

	-- Carimbo de tempo: os tres campos sao epoch em segundos.
	for _, key in { "createdAt", "lastSavedAt", "lastSeenAt" } do
		if not isCount(data.meta[key]) then
			return false, `meta.{key} is invalid`
		end
	end

	-- Historico de concessoes: lista de ids em texto.
	for _, grantId in data.grants do
		if type(grantId) ~= "string" then
			return false, "grants contains an invalid id"
		end
	end

	local dinoCount = 0
	for _ in data.dinos do
		dinoCount += 1
	end
	if dinoCount > Economy.MaxDinos then
		return false, "too many dinos"
	end
	local storedEggs = 0
	for eggId, egg in data.eggs do
		if type(egg) ~= "table" or egg.id ~= eggId then
			return false, "egg id mismatch"
		end
		if type(egg.eggTypeId) ~= "string" then
			return false, "egg type is invalid"
		end
		if egg.state ~= "stored" and egg.state ~= "incubating" then
			return false, "egg state is invalid"
		end
		if egg.incubatorSlot ~= nil and not isCount(egg.incubatorSlot) then
			return false, "egg incubatorSlot is invalid"
		end
		if egg.startedAt ~= nil and not isCount(egg.startedAt) then
			return false, "egg startedAt is invalid"
		end
		if egg.hatchAt ~= nil and not isCount(egg.hatchAt) then
			return false, "egg hatchAt is invalid"
		end
		if egg.state == "stored" then
			storedEggs += 1
		end
	end
	if storedEggs > Economy.MaxStoredEggs then
		return false, "too many stored eggs"
	end

	local nests = data.island.nests
	if type(nests) ~= "table" then
		return false, "island.nests is missing"
	end

	for dinoId, dino in data.dinos do
		if type(dinoId) ~= "string" or type(dino) ~= "table" or dino.id ~= dinoId then
			return false, "dino id mismatch"
		end
		if not isIntInRange(dino.level, 1, Economy.MaxLevel) then
			return false, "dino level out of range"
		end
		-- XP pode ser fracionario, mas nunca NaN, infinito ou negativo.
		if not isFinite(dino.xp) or dino.xp < 0 then
			return false, "dino xp invalid"
		end
		if type(dino.speciesId) ~= "string" then
			return false, "dino speciesId is invalid"
		end
		if dino.nickname ~= nil and type(dino.nickname) ~= "string" then
			return false, "dino nickname is invalid"
		end
		if dino.mutationId ~= nil and type(dino.mutationId) ~= "string" then
			return false, "dino mutationId is invalid"
		end
		if not isCount(dino.obtainedAt) then
			return false, "dino obtainedAt is invalid"
		end
		if not isFlag(dino.favorite) then
			return false, "dino favorite is invalid"
		end
		-- Stats individuais: inteiros de 0 ate o maximo da formula.
		if type(dino.individual) ~= "table" then
			return false, "dino individual is missing"
		end
		for _, key in { "hp", "attack", "defense", "speed" } do
			if not isIntInRange(dino.individual[key], 0, StatFormula.IndividualMax) then
				return false, `dino individual.{key} is invalid`
			end
		end
		if not isStringList(dino.skillIds) then
			return false, "dino skillIds is invalid"
		end
		if dino.nestId ~= nil then
			if type(dino.nestId) ~= "string" then
				return false, "dino nestId is invalid"
			end
			local nest = nests[dino.nestId]
			if type(nest) ~= "table" or nest.dinoId ~= dinoId then
				return false, "dino nest link is broken"
			end
		end
	end

	for nestId, nest in nests do
		if type(nestId) ~= "string" or type(nest) ~= "table" then
			return false, "nest is invalid"
		end
		if nest.dinoId ~= nil then
			if type(nest.dinoId) ~= "string" then
				return false, "nest dinoId is invalid"
			end
			local dino = data.dinos[nest.dinoId]
			if dino == nil or dino.nestId ~= nestId then
				return false, "nest dino link is broken"
			end
		end
		if not isCount(nest.lastCollectedAt) then
			return false, "nest lastCollectedAt is invalid"
		end
		if not isFlag(nest.unlocked) then
			return false, "nest unlocked is invalid"
		end
	end

	local teamSize = 0
	for _ in data.team do
		teamSize += 1
	end
	if teamSize > 3 or teamSize ~= #data.team then
		return false, "team is too large or has gaps"
	end

	local seen: { [string]: boolean } = {}
	for _, dinoId in data.team do
		if type(dinoId) ~= "string" or data.dinos[dinoId] == nil then
			return false, "team references an unknown dino"
		end
		if seen[dinoId] then
			return false, "team repeats a dino"
		end
		seen[dinoId] = true
	end

	-- Dex: garante que as sub-tabelas existem e sao mapeamentos de booleano.
	if type(data.dex) ~= "table" then
		return false, "dex is missing"
	end
	for _, key in { "discovered", "unlocked", "rewardsClaimed" } do
		if not isFlagMap(data.dex[key]) then
			return false, `dex.{key} is invalid`
		end
	end

	return true
end

-- Copia somente leitura do que o cliente pode ver (sem grants nem meta).
function PlayerData.toPublic(data: PlayerData): PublicState
	local state: { [string]: any } = {}
	for _, key in PlayerData.PUBLIC_KEYS do
		state[key] = PlayerData.deepCopy((data :: any)[key])
	end
	return state :: any
end

return PlayerData
