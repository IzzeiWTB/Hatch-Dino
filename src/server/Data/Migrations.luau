--!strict
-- Migracoes sequenciais do formato do save. Modulo puro. Dono: gameplay.
-- Para mudar o formato: aumente CURRENT, adicione steps[versaoAntiga] e um teste da migracao.
-- Cada passo recebe os dados na versao N e devolve os dados na versao N+1.

export type Step = (data: { [string]: any }) -> { [string]: any }

local Migrations = {}

Migrations.CURRENT = 1

-- Nenhum passo ainda: a versao 1 e o formato inicial.
Migrations.steps = {} :: { [number]: Step }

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
