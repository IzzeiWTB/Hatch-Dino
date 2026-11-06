--!strict
-- Cores dos cartoes de raridade (GDD secao 12). O texto exibido vem de Config/Strings.Rarity.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Style = { color: Color3, dark: Color3 }

local STYLES: { [string]: Style } = {
	Common = { color = Color3.fromRGB(156, 178, 150), dark = Color3.fromRGB(96, 118, 92) },
	Rare = { color = Color3.fromRGB(70, 172, 252), dark = Color3.fromRGB(32, 104, 188) },
	Epic = { color = Color3.fromRGB(194, 96, 236), dark = Color3.fromRGB(122, 44, 168) },
	Legendary = { color = Color3.fromRGB(255, 200, 44), dark = Color3.fromRGB(212, 124, 12) },
}

local Rarity = {}

-- Ordem do menos para o mais raro, util para ordenar listas.
Rarity.Order = table.freeze({ "Common", "Rare", "Epic", "Legendary" } :: { Types.Rarity })
Rarity.Styles = table.freeze(STYLES)

-- Raridade desconhecida cai em Common em vez de quebrar a tela.
function Rarity.get(rarity: string?): Style
	return STYLES[rarity or ""] or STYLES.Common
end

return Rarity
