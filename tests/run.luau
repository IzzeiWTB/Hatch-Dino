-- Uso: lune run tests/run [filtro]
-- Executa todo arquivo *.spec.luau de tests/, exceto tests/lib.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")

local Harness = require("./lib/Harness")
local T = require("./lib/T")

local filter = process.args[1]

local function collect(directory: string, found: { string })
	for _, entry in fs.readDir(directory) do
		local path = `{directory}/{entry}`
		if fs.isDir(path) then
			if entry ~= "lib" then
				collect(path, found)
			end
		elseif string.sub(entry, -10) == ".spec.luau" then
			table.insert(found, path)
		end
	end
	return found
end

local specs = collect("tests", {})
table.sort(specs)

local executed = 0
for _, path in specs do
	if filter == nil or filter == "" or string.find(path, filter, 1, true) then
		executed += 1
		print(`> {path}`)
		local chunk = luau.load(fs.readFile(path), { debugName = path })
		local loaded, loadError = pcall(function()
			chunk()(T, Harness)
		end)
		if not loaded then
			T.failed += 1
			table.insert(T.failures, { name = `{path} (nao carregou)`, err = tostring(loadError) })
		end
	end
	-- Limpa erros de handler entre specs para evitar vazamento.
	Harness.takeHandlerErrors()
end

-- Da um instante para threads pendentes terminarem e cobra erros ocorridos dentro de handlers.
task.wait(0.05)
for _, handlerError in Harness.takeHandlerErrors() do
	T.failed += 1
	table.insert(T.failures, { name = "erro dentro de handler", err = handlerError })
end

for _, failure in T.failures do
	print(`\nFAIL {failure.name}\n{failure.err}`)
end

print(`\n{executed} spec(s), {T.passed} passed, {T.failed} failed`)

if executed == 0 and (filter == nil or filter == "") then
	print("Nenhum spec encontrado")
	process.exit(1)
end

process.exit(if T.failed > 0 then 1 else 0)
