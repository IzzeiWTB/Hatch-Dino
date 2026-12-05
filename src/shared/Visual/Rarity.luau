--!strict
-- Cores e escala visual por raridade (GDD secao 12). Fonte unica para interface e modelos 3D.
-- O nome exibido vem de Config/Strings.Rarity. Dono: ui-ux.

local Types = require(script.Parent.Parent.Types)

export type Style = {
	color: Color3,
	dark: Color3,
	-- Multiplicador de tamanho do modelo 3D.
	modelScale: number,
}

local STYLES: { [string]: Style } = {
	Common = { color = Color3.fromRGB(156, 178, 150), dark = Color3.fromRGB(96, 118, 92), modelScale = 1 },
	Rare = { color = Color3.fromRGB(70, 172, 252), dark = Color3.fromRGB(32, 104, 188), modelScale = 1.1 },
	Epic = { color = Color3.fromRGB(194, 96, 236), dark = Color3.fromRGB(122, 44, 168), modelScale = 1.25 },
	Legendary = { color = Color3.fromRGB(255, 200, 44), dark = Color3.fromRGB(212, 124, 12), modelScale = 1.4 },
}

local Rarity = {}

-- Ordem do menos para o mais raro, util para ordenar listas.
Rarity.Order = table.freeze({ "Common", "Rare", "Epic", "Legendary" } :: { Types.Rarity })
Rarity.Styles = table.freeze(STYLES)

-- Posicao na ordem (1 a 4); desconhecida vale 0.
function Rarity.rank(rarity: string?): number
	return table.find(Rarity.Order :: { any }, rarity or "") or 0
end

-- Raridade desconhecida cai em Common em vez de quebrar a tela.
function Rarity.get(rarity: string?): Style
	return STYLES[rarity or ""] or STYLES.Common
end

-- Helpers para a interface.
function Rarity.Background(rarity: string?): Color3
	return Rarity.get(rarity).color
end

function Rarity.BackgroundDark(rarity: string?): Color3
	return Rarity.get(rarity).dark
end

function Rarity.Text(rarity: string?): Color3
	return if Rarity.rank(rarity) > 2 then Color3.new(1, 1, 1) else Color3.new(0.15, 0.15, 0.15)
end

function Rarity.Border(rarity: string?): Color3
	return Rarity.get(rarity).color
end

return Rarity
