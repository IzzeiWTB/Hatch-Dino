--!strict
-- Cores de cada ovo (sem arte no repositorio, o ovo e desenhado por EggIcon). Ovo desconhecido usa a cor neutra.

export type Style = { body: Color3, spot: Color3, glow: Color3 }

local STYLES: { [string]: Style } = {
	basic_egg = {
		body = Color3.fromRGB(246, 232, 196),
		spot = Color3.fromRGB(156, 178, 150),
		glow = Color3.fromRGB(255, 236, 160),
	},
	forest_egg = {
		body = Color3.fromRGB(140, 208, 108),
		spot = Color3.fromRGB(60, 140, 70),
		glow = Color3.fromRGB(176, 244, 140),
	},
	volcano_egg = {
		body = Color3.fromRGB(244, 128, 88),
		spot = Color3.fromRGB(122, 52, 40),
		glow = Color3.fromRGB(255, 176, 96),
	},
}

local FALLBACK: Style = {
	body = Color3.fromRGB(226, 218, 206),
	spot = Color3.fromRGB(160, 150, 140),
	glow = Color3.fromRGB(255, 244, 214),
}

local EggStyles = {}

function EggStyles.get(eggTypeId: string?): Style
	return STYLES[eggTypeId or ""] or FALLBACK
end

return EggStyles
