return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"
	local sandbox = Harness.new()
	local Rarity = sandbox.require(`{CLIENT}/UI/Theme/Rarity`)
	local Typography = sandbox.require(`{CLIENT}/UI/Theme/Typography`)
	local Colors = sandbox.require(`{CLIENT}/UI/Theme/Colors`)
	local Spacing = sandbox.require(`{CLIENT}/UI/Theme/Spacing`)
	local Icons = sandbox.require(`{CLIENT}/UI/Theme/Icons`)

	T.test("theme: toda raridade tem cor e cor escura", function()
		for _, name in { "Common", "Rare", "Epic", "Legendary" } do
			local style = Rarity.Styles[name]
			T.ok(style and style.color and style.dark, `raridade {name} incompleta`)
		end
		T.eq(#Rarity.Order, 4)
	end)

	T.test("theme: raridade desconhecida cai em Common", function()
		T.eq(Rarity.get("Mythic"), Rarity.Styles.Common)
		T.eq(Rarity.get(nil), Rarity.Styles.Common)
	end)

	T.test("theme: tokens existem e os tamanhos de texto sao decrescentes", function()
		local sizes = Typography.Sizes
		T.ok(sizes.Display > sizes.Title and sizes.Title > sizes.Heading)
		T.ok(sizes.Heading > sizes.Body and sizes.Body > sizes.Caption)
		T.ok(Typography.Fonts.Display and Typography.Fonts.Body)
		T.ok(Colors.Primary and Colors.Danger and Colors.Coins and Colors.Gems and Colors.Food)
		T.ok(Spacing.TouchMin >= 56)
	end)

	T.test("theme: toda moeda do HUD tem simbolo provisorio de icone", function()
		for _, currency in { "coins", "gems", "food" } do
			T.ok(Icons.Placeholders[currency], `sem simbolo para {currency}`)
		end
	end)

	T.test("theme: ids de imagem vazios nao quebram (arte ainda nao enviada)", function()
		for _, id in Icons.Images do
			T.eq(type(id), "string")
		end
	end)
end
