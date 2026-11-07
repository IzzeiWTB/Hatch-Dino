--!strict
-- Valores padrao, completar campos faltantes, validacao de invariantes e visao publica do save.
-- Modulo puro (sem API do motor). Contrato: docs/ARCHITECTURE.md secoes 5 e 6. Dono: gameplay.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Eggs = require(ReplicatedStorage.Shared.Config.Eggs)
local Island = require(ReplicatedStorage.Shared.Config.Island)
local Types = require(ReplicatedStorage.Shared.Types)

export type PlayerData = Types.PlayerData
export type PublicState = Types.PublicState

local PlayerData = {}

-- Versao atual do formato. Migrations.CURRENT precisa ser igual (verificado em teste).
PlayerData.SCHEMA_VERSION = 1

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

local OPEN_MAPS = { dinos = true, eggs = true, upgrades = true, grants = true, team = true }

function PlayerData.reconcile(data: any, now: number): PlayerData
	local defaults: any = PlayerData.new(now)
	for key, defaultValue in defaults do
		if data[key] == nil then
			data[key] = defaultValue
		elseif not OPEN_MAPS[key] and type(defaultValue) == "table" and type(data[key]) == "table" then
			fill(data[key], defaultValue)
		end
	end
	return data
end

local function isMoney(value: any): boolean
	return type(value) == "number" and value == value and value >= 0 and value % 1 == 0 and value <= Economy.MaxWallet
end

local function isCount(value: any): boolean
	return type(value) == "number" and value == value and value >= 0 and value % 1 == 0 and value < 2 ^ 53
end

-- Confere as invariantes da secao 6. Devolve false e o motivo quando o save nao e confiavel.
function PlayerData.validate(data: any): (boolean, string?)
	if type(data) ~= "table" then
		return false, "data is not a table"
	end
	if data.schemaVersion ~= PlayerData.SCHEMA_VERSION then
		return false, "unexpected schemaVersion"
	end
	for _, key in { "wallet", "dinos", "eggs", "team", "island", "upgrades", "stats", "settings", "meta", "grants" } do
		if type(data[key]) ~= "table" then
			return false, `{key} is missing`
		end
	end

	for _, currency in { "coins", "gems", "food" } do
		if not isMoney(data.wallet[currency]) then
			return false, `wallet.{currency} is invalid`
		end
	end
	if not isCount(data.stats.lifetimeCoins) then
		return false, "stats.lifetimeCoins is invalid"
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
		if type(dino.level) ~= "number" or dino.level % 1 ~= 0 or dino.level < 1 or dino.level > Economy.MaxLevel then
			return false, "dino level out of range"
		end
		if type(dino.xp) ~= "number" or dino.xp < 0 then
			return false, "dino xp invalid"
		end
		if dino.nestId ~= nil then
			local nest = nests[dino.nestId]
			if type(nest) ~= "table" or nest.dinoId ~= dinoId then
				return false, "dino nest link is broken"
			end
		end
	end

	for nestId, nest in nests do
		if type(nest) ~= "table" then
			return false, "nest is invalid"
		end
		if nest.dinoId ~= nil then
			local dino = data.dinos[nest.dinoId]
			if dino == nil or dino.nestId ~= nestId then
				return false, "nest dino link is broken"
			end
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
