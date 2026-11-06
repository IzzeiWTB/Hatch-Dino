--!strict
-- Unica porta para mudar Coins, Gems e Food. Dono: gameplay.
--   * Spend nunca deixa saldo negativo e so aceita inteiros positivos.
--   * Add satura no teto de Economy.MaxWallet.
--   * Grant e atomica e unica por grantId: repetir o mesmo id nao credita de novo.
--
-- Nota: o credito de XP em Grant escreve em `dinos` aqui, porque ainda nao existe DinoService.
-- Quando existir, ele deve assumir essa escrita (pedir ao team-lead antes de mudar o contrato).
-- Grant nao salva sozinho: grantId e saldo entram juntos no mesmo registro, entao uma queda antes
-- do proximo save perde as duas coisas, nunca so uma. Use DataService.SaveNow em pontos criticos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)
local Xp = require(ReplicatedStorage.Shared.Modules.Xp)
local Types = require(ReplicatedStorage.Shared.Types)

local DataService = require(script.Parent.DataService)

local EconomyService = {}
EconomyService.Name = "EconomyService"

-- (player, currency, newBalance, reason)
EconomyService.Changed = Signal.new()

local LIFETIME_CAP = 2 ^ 53 - 1
local REWARD_KEYS = { coins = true, gems = true, food = true, dinoXp = true }
local CURRENCIES = { coins = true, gems = true, food = true }

local function isAmount(value: any): boolean
	return type(value) == "number" and value == value and value >= 1 and value % 1 == 0 and value <= Economy.MaxWallet
end

local function isGrantId(value: any): boolean
	return type(value) == "string"
		and #value >= 1
		and #value <= Economy.GrantIdMaxLength
		and string.find(value, "^[%w_:%-%.]+$") ~= nil
end

function EconomyService.Balance(player: Player, currency: string): number?
	local data = DataService.Get(player)
	if data == nil or not CURRENCIES[currency] then
		return nil
	end
	return (data.wallet :: any)[currency]
end

-- Muda o saldo (ja validado) e as estatisticas ligadas. Nao dispara sinais.
local function credit(player: Player, data: Types.PlayerData, currency: string, amount: number): number
	local wallet = data.wallet :: any
	local before = wallet[currency]
	local after = math.min(Economy.MaxWallet, before + amount)
	wallet[currency] = after
	if currency == "coins" then
		data.stats.lifetimeCoins = math.min(LIFETIME_CAP, data.stats.lifetimeCoins + (after - before))
		DataService.MarkDirty(player, "stats")
	end
	DataService.MarkDirty(player, "wallet")
	return after
end

function EconomyService.Spend(player: Player, currency: string, amount: number, reason: string): boolean
	local data = DataService.Get(player)
	if data == nil or not CURRENCIES[currency] or not isAmount(amount) then
		return false
	end
	local wallet = data.wallet :: any
	if wallet[currency] < amount then
		return false
	end
	wallet[currency] -= amount
	DataService.MarkDirty(player, "wallet")
	EconomyService.Changed:Fire(player, currency, wallet[currency], reason)
	return true
end

function EconomyService.Add(player: Player, currency: string, amount: number, reason: string): boolean
	local data = DataService.Get(player)
	if data == nil or not CURRENCIES[currency] or not isAmount(amount) then
		return false
	end
	local balance = credit(player, data, currency, amount)
	EconomyService.Changed:Fire(player, currency, balance, reason)
	return true
end

function EconomyService.HasGrant(player: Player, grantId: string): boolean
	local data = DataService.Get(player)
	return data ~= nil and table.find(data.grants, grantId) ~= nil
end

-- Valida tudo antes de mudar qualquer coisa; assim a concessao e tudo-ou-nada.
local function validateRewards(data: Types.PlayerData, rewards: any): boolean
	if type(rewards) ~= "table" then
		return false
	end
	for key, value in rewards do
		if REWARD_KEYS[key] == nil then
			return false
		end
		if key == "dinoXp" then
			if type(value) ~= "table" then
				return false
			end
			for dinoId, amount in value do
				if type(dinoId) ~= "string" or data.dinos[dinoId] == nil or not isAmount(amount) then
					return false
				end
			end
		elseif value ~= 0 and not isAmount(value) then
			return false
		end
	end
	return true
end

function EconomyService.Grant(player: Player, grantId: string, rewards: Types.Rewards): boolean
	local data = DataService.Get(player)
	if data == nil or not isGrantId(grantId) then
		return false
	end
	if table.find(data.grants, grantId) ~= nil then
		return false
	end
	if not validateRewards(data, rewards) then
		warn(`EconomyService: grant {grantId} rejected: invalid rewards`)
		return false
	end

	local rewardMap = rewards :: { [string]: any }
	for _, currency in { "coins", "gems", "food" } do
		local amount = rewardMap[currency]
		if amount ~= nil and amount > 0 then
			credit(player, data, currency, amount)
		end
	end
	if rewards.dinoXp then
		for dinoId, amount in rewards.dinoXp do
			local dino = data.dinos[dinoId]
			local applied = Xp.apply(dino.level, dino.xp, amount)
			dino.level = applied.level
			dino.xp = applied.xp
		end
		DataService.MarkDirty(player, "dinos")
	end

	table.insert(data.grants, grantId)
	while #data.grants > Economy.GrantHistoryLimit do
		table.remove(data.grants, 1)
	end

	for _, currency in { "coins", "gems", "food" } do
		local amount = rewardMap[currency]
		if amount ~= nil and amount > 0 then
			EconomyService.Changed:Fire(player, currency, (data.wallet :: any)[currency], `grant:{grantId}`)
		end
	end
	return true
end

return EconomyService
