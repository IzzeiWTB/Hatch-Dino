return function(T, Harness)
	-- O harness monta a arvore a partir de default.project.json, entao isto prova o que vai no build final.
	local function walk(node, found)
		for _, child in node:GetChildren() do
			table.insert(found, child)
			walk(child, found)
		end
		return found
	end

	T.test("build: default.project.json nao contem dev, mock nem painel de teste", function()
		local sandbox = Harness.new()
		local suspicious = {}
		for _, node in walk(sandbox.game, {}) do
			local name = string.lower(node.Name)
			if string.find(name, "mock", 1, true) or string.find(name, "devpanel", 1, true) or name == "dev" then
				table.insert(suspicious, node:GetFullName())
			end
		end
		T.eq(#suspicious, 0, `itens de dev no build final: {table.concat(suspicious, ", ")}`)
	end)

	T.test("build: a arvore do cliente tem os modulos da etapa 2", function()
		local sandbox = Harness.new()
		local client = sandbox.game:GetService("StarterPlayer").StarterPlayerScripts.Client
		for _, path in
			{
				"Core/Store",
				"Core/Net",
				"Core/Responsive",
				"Core/Tween",
				"Controllers/NavigationController",
				"UI/Screens/Hud",
			}
		do
			local node = client
			for _, segment in string.split(path, "/") do
				node = node:FindFirstChild(segment)
				T.ok(node, `faltando {path}`)
			end
		end
		for _, name in
			{
				"Button",
				"Panel",
				"Modal",
				"ProgressBar",
				"Toast",
				"Tabs",
				"CurrencyPill",
				"Card",
				"ScrollList",
			}
		do
			T.ok(client.UI.Components:FindFirstChild(name), `componente {name} faltando`)
		end
	end)
end
