-- Visto no Studio real: o Rojo em sessao de edicao ao vivo deixou uma copia de um servico, a segunda copia
-- registrou a mesma acao de novo e o servidor inteiro nao subiu. Uma copia a mais nao pode derrubar o jogo.
return function(T, Harness)
	local function setup()
		local sandbox = Harness.new()
		local Bootstrap = sandbox.require("ServerScriptService/Server/Bootstrap")
		local node = sandbox.game:FindFirstChild("ServerScriptService").Server.Services.NetService
		return Bootstrap, node
	end

	local function folderWith(children)
		return {
			GetChildren = function()
				return children
			end,
			FindFirstChild = function(_, name)
				for _, child in children do
					if child.Name == name then
						return child
					end
				end
				return nil
			end,
		}
	end

	T.test("bootstrap: servico duplicado no Studio entra uma vez so", function()
		local Bootstrap, node = setup()
		local services = Bootstrap.Collect(folderWith({ node, node }))
		T.eq(#services, 1)
	end)

	T.test("bootstrap: usa a mesma instancia que script.Parent.X resolve", function()
		local Bootstrap, node = setup()
		local requested = {}
		local stale = setmetatable({}, { __index = node })
		local folder = folderWith({ node, stale })
		local original = folder.FindFirstChild
		folder.FindFirstChild = function(self, name)
			table.insert(requested, name)
			return original(self, name)
		end
		Bootstrap.Collect(folder)
		T.deepEq(requested, { "NetService" })
	end)

	T.test("bootstrap: todos os servicos reais entram uma vez", function()
		local sandbox = Harness.new()
		local Bootstrap = sandbox.require("ServerScriptService/Server/Bootstrap")
		local folder = sandbox.game:FindFirstChild("ServerScriptService").Server.Services
		local names = {}
		for _, service in Bootstrap.Collect(folder) do
			T.no(names[service.Name], `{service.Name} repetido`)
			names[service.Name] = true
		end
		T.ok(names.DataService and names.DinoService and names.IslandService)
	end)
end
