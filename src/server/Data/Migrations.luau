--!strict
-- Migracoes sequenciais do formato do save. Modulo puro. Dono: gameplay.
-- Para mudar o formato: aumente CURRENT, adicione steps[versaoAntiga] e um teste da migracao.
-- Cada passo recebe os dados na versao N e devolve os dados na versao N+1.

export type Step = (data: { [string]: any }) -> { [string]: any }

local Migrations = {}

Migrations.CURRENT = 2

Migrations.steps = {} :: { [number]: Step }

-- Passo 1: adiciona o campo dex, com backfill de especies ja possuidas.
Migrations.steps[1] = function(data: { [string]: any }): { [string]: any }
	-- Preserva saves que ja tenham dex (parciais ou testes).
	if data.dex == nil then
		data.dex = {
			discovered = {},
			unlocked = {},
			rewardsClaimed = {},
		}
	end
	-- Garante que as tres sub-tabelas existem.
	if data.dex.discovered == nil then
		data.dex.discovered = {}
	end
	if data.dex.unlocked == nil then
		data.dex.unlocked = {}
	end
	if data.dex.rewardsClaimed == nil then
		data.dex.rewardsClaimed = {}
	end

	-- Backfill: marca como descobertas as especies que o jogador ja possui.
	if data.dinos ~= nil and type(data.dinos) == "table" then
		for _, dino in data.dinos do
			if type(dino) == "table" and type(dino.speciesId) == "string" then
				data.dex.discovered[dino.speciesId] = true
			end
		end
	end

	data.schemaVersion = 2
	return data
end

export type Result = { ok: true, data: { [string]: any }, migrated: boolean } | { ok: false, reason: string }

-- `steps` e `current` existem para teste; em producao use os padroes.
function Migrations.run(data: any, steps: { [number]: Step }?, current: number?): Result
	local table_steps = steps or Migrations.steps
	local target = current or Migrations.CURRENT

	if type(data) ~= "table" then
		return { ok = false, reason = "data is not a table" }
	end
	local version = data.schemaVersion
	if type(version) ~= "number" or version % 1 ~= 0 or version < 1 then
		return { ok = false, reason = "schemaVersion is invalid" }
	end
	if version > target then
		-- Save de uma versao mais nova do jogo: nunca rebaixar, para nao destruir campos.
		return { ok = false, reason = "save is from a newer version" }
	end

	local migrated = false
	while version < target do
		local step = table_steps[version]
		if step == nil then
			return { ok = false, reason = `missing migration from version {version}` }
		end
		local ok, result = pcall(step, data)
		if not ok or type(result) ~= "table" then
			return { ok = false, reason = `migration from version {version} failed` }
		end
		data = result
		version += 1
		data.schemaVersion = version
		migrated = true
	end
	return { ok = true, data = data, migrated = migrated }
end

return Migrations
