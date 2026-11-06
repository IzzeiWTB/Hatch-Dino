-- Componente recusa argumento desconhecido (ex.: OnClik no lugar de OnClick), citando componente e chave.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function setup()
		local sandbox = Harness.new()
		local root = sandbox.environment.Instance.new("Frame")
		return sandbox, root
	end

	local cases = {
		{ "Button", "UI/Components/Button", { Text = "x" }, "OnClik" },
		{ "Panel", "UI/Components/Panel", {}, "AnchorPointt" },
		{ "Modal", "UI/Components/Modal", { Title = "x" }, "OnClse" },
		{ "ProgressBar", "UI/Components/ProgressBar", {}, "Valeu" },
		{ "Tabs", "UI/Components/Tabs", { Tabs = {} }, "OnChange" },
		{ "CurrencyPill", "UI/Components/CurrencyPill", { Currency = "coins" }, "Sizee" },
		{ "Card", "UI/Components/Card", { Title = "x" }, "Rarty" },
		{ "ScrollList", "UI/Components/ScrollList", {}, "CellSise" },
	}

	for _, case in cases do
		local name, path, validProps, invented = case[1], case[2], case[3], case[4]

		T.test(`props: {name} aceita props validas`, function()
			local sandbox, root = setup()
			local props = table.clone(validProps)
			props.Parent = root
			sandbox.require(`{CLIENT}/{path}`).new(props)
		end)

		T.test(`props: {name} recusa prop desconhecida e cita componente e chave`, function()
			local sandbox, root = setup()
			local props = table.clone(validProps)
			props.Parent = root
			props[invented] = true
			local ok, err = pcall(function()
				sandbox.require(`{CLIENT}/{path}`).new(props)
			end)
			T.no(ok, `{name} aceitou a chave inventada {invented}`)
			T.ok(string.find(tostring(err), name, 1, true), "erro nao cita o componente")
			T.ok(string.find(tostring(err), invented, 1, true), "erro nao cita a chave")
		end)
	end

	T.test("props: Hud recusa dependencia desconhecida", function()
		local sandbox, root = setup()
		local Store = sandbox.require(`{CLIENT}/Core/Store`)
		local Nav = sandbox.require(`{CLIENT}/Controllers/NavigationController`)
		local Toast = sandbox.require(`{CLIENT}/UI/Components/Toast`)
		local Hud = sandbox.require(`{CLIENT}/UI/Screens/Hud`)
		local deps = {
			Parent = root,
			Store = Store.new({ requestSnapshot = function() end }),
			Navigation = Nav.new(),
			Toast = Toast.new(root),
			GetServerTime = function()
				return 0
			end,
			GetServerTyme = true,
		}
		local ok, err = pcall(Hud.new, deps)
		T.no(ok)
		T.ok(string.find(tostring(err), "Hud", 1, true) and string.find(tostring(err), "GetServerTyme", 1, true))
	end)

	T.test("props: Toast recusa pai que nao e uma instancia", function()
		local sandbox = setup()
		local Toast = sandbox.require(`{CLIENT}/UI/Components/Toast`)
		T.throws(function()
			Toast.new({ Parent = true })
		end, "Toast")
	end)

	T.test("props: argumento que nao e tabela tambem e recusado", function()
		local sandbox = setup()
		local Button = sandbox.require(`{CLIENT}/UI/Components/Button`)
		T.throws(function()
			Button.new("Play")
		end, "Button")
	end)
end
