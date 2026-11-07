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

	T.test("strings: ovos, alimento e elementos tem nome para tudo que a Config define", function()
		local Eggs = sandbox.require("ReplicatedStorage/Shared/Config/Eggs")
		local Food = sandbox.require("ReplicatedStorage/Shared/Config/Food")
		local Elements = sandbox.require("ReplicatedStorage/Shared/Config/Elements")
		for _, egg in Eggs.List do
			T.ok(Strings.EggNames[egg.id], `sem nome para o ovo {egg.id}`)
		end
		for id in Food.Items do
			T.ok(Strings.FoodNames[id], `sem nome para o alimento {id}`)
		end
		for _, element in Elements.Order do
			T.ok(Strings.Elements[element], `sem nome para o elemento {element}`)
		end
		T.ok(Strings.Elements.None)
		T.ok(Strings.World.NestAction and Strings.World.NestObject)
	end)

	T.test("strings: mensagens de expulsao do servidor", function()
		for _, key in { "Locked", "LoadFailed", "Refused", "LostLock" } do
			T.ok(type(Strings.Kick[key]) == "string" and Strings.Kick[key] ~= "", `Kick.{key}`)
		end
	end)

	T.test("strings: textos das telas existem e os formatos aceitam os argumentos usados", function()
		T.eq(string.format(Strings.Hatch.Slot, 2), "Slot 2")
		T.eq(string.format(Strings.Hatch.ChancesTitle, "Basic Egg"), "Basic Egg chances")
		T.eq(string.format(Strings.Common.Price, "100"), "100 Coins")
		T.eq(string.format(Strings.Common.Level, 3), "Lv 3")
		T.eq(string.format(Strings.Nest.Unlock, "500"), "Unlock for 500 Coins")
		T.eq(string.format(Strings.Shop.BuyMany, 10), "Buy x10")
		T.eq(string.format(Strings.Inventory.CountFiltered, 1, 3), "1 of 3 dinos")
		T.eq(string.format(Strings.OfflineReward.Away, "1h 00m"), "You were away for 1h 00m")
		T.ok(Strings.Screens.NestPanel)
	end)
end
