return function(T, Harness)
	local sandbox = Harness.new()
	local Strings = sandbox.require("ReplicatedStorage/Shared/Config/Strings")
	local ErrorCodes = sandbox.require("ReplicatedStorage/Shared/Constants/ErrorCodes")
	local Navigation = sandbox.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/NavigationController")
	local Net = sandbox.require("StarterPlayer/StarterPlayerScripts/Client/Core/Net")

	T.test("strings: todo codigo de ErrorCodes tem texto", function()
		local missing = {}
		for _, code in ErrorCodes do
			local text = Strings.Errors[code]
			if type(text) ~= "string" or text == "" then
				table.insert(missing, code)
			end
		end
		T.eq(#missing, 0, `codigos sem texto: {table.concat(missing, ", ")}`)
	end)

	T.test("strings: codigos de cliente do Net tem texto", function()
		T.ok(Strings.ClientErrors[Net.TIMEOUT_CODE])
		T.ok(Strings.ClientErrors[Net.SEND_FAILED_CODE])
	end)

	T.test("strings: errorText cobre servidor, cliente e codigo desconhecido", function()
		T.eq(Strings.errorText("INSUFFICIENT_COINS"), Strings.Errors.INSUFFICIENT_COINS)
		T.eq(Strings.errorText(Net.TIMEOUT_CODE), Strings.ClientErrors.CLIENT_TIMEOUT)
		T.eq(Strings.errorText("CODIGO_NOVO"), Strings.FallbackError)
	end)

	T.test("strings: todo menu do GDD tem titulo", function()
		for id in Navigation.ScreenIds do
			T.ok(Strings.Screens[id], `sem titulo para a tela {id}`)
		end
	end)

	T.test("strings: moedas e raridades tem nome", function()
		for _, currency in { "coins", "gems", "food" } do
			T.ok(Strings.Currency[currency])
		end
		for _, rarity in { "Common", "Rare", "Epic", "Legendary" } do
			T.ok(Strings.Rarity[rarity])
		end
	end)

	T.test("strings: mensagem de em breve aceita o nome da tela", function()
		T.eq(string.format(Strings.Hud.ComingSoon, "Shop"), "Shop is coming soon!")
	end)
end
