--!strict
-- Ids de imagem (rbxassetid://...). Nao ha arte no repositorio e publicar imagens exige o usuario.
-- Enquanto o id for vazio, os componentes desenham um icone provisorio (circulo com simbolo).
-- Para trocar: cole o id aqui, sem mexer nos componentes.

local Icons = {
	coins = "",
	gems = "",
	food = "",
	inventory = "",
	hatch = "",
	battle = "",
	shop = "",
}

-- Simbolo de texto usado no icone provisorio.
local Placeholders = {
	coins = "$",
	gems = "*",
	food = "F",
	inventory = "I",
	hatch = "E",
	battle = "B",
	shop = "S",
}

return table.freeze({
	Images = table.freeze(Icons) :: { [string]: string },
	Placeholders = table.freeze(Placeholders) :: { [string]: string },
})
