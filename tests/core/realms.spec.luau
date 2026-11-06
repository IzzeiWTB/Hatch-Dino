local fs = require("@lune/fs")

-- O harness nao separa cliente e servidor, entao esta barreira e estatica:
-- no Roblox, ServerScriptService nem chega ao cliente.
local SERVER_ONLY = { "ServerScriptService", "ServerStorage", "DataStoreService", "MemoryStoreService" }
local CLIENT_ONLY = { "LocalPlayer", "PlayerGui", "StarterPlayerScripts" }

local function collect(directory, found)
	if not fs.isDir(directory) then
		return found
	end
	for _, entry in fs.readDir(directory) do
		local path = `{directory}/{entry}`
		if fs.isDir(path) then
			collect(path, found)
		elseif string.sub(entry, -5) == ".luau" then
			table.insert(found, path)
		end
	end
	return found
end

local function violations(directory, forbidden)
	local hits = {}
	for _, path in collect(directory, {}) do
		local source = fs.readFile(path)
		for _, word in forbidden do
			if string.find(source, word, 1, true) then
				table.insert(hits, `{path} usa {word}`)
			end
		end
	end
	return hits
end

return function(T)
	T.test("realms: cliente nao referencia nada exclusivo do servidor", function()
		T.deepEq(violations("src/client", SERVER_ONLY), {})
	end)

	T.test("realms: shared nao referencia servidor nem cliente", function()
		T.deepEq(violations("src/shared", SERVER_ONLY), {})
		T.deepEq(violations("src/shared", CLIENT_ONLY), {})
	end)

	T.test("realms: servidor nao referencia nada exclusivo do cliente", function()
		T.deepEq(violations("src/server", CLIENT_ONLY), {})
	end)

	T.test("realms: dev nunca entra no mapeamento de producao", function()
		T.no(string.find(fs.readFile("default.project.json"), '"dev', 1, true))
	end)
end
