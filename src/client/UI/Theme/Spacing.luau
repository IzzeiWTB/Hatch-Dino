--!strict
-- Espacamento, raios, tempos de animacao e camadas. Tudo em pixels de design.

local Spacing = {
	Space = table.freeze({ XS = 4, SM = 8, MD = 12, LG = 16, XL = 24 }),
	Radius = table.freeze({ SM = 8, MD = 14, LG = 22, Pill = 999 }),
	Stroke = table.freeze({ Thin = 2, Normal = 3, Thick = 4 }),

	-- Alvo de toque minimo. Com escala 0.75 (celular) vira 45 px reais, acima dos 44 px recomendados.
	TouchMin = 60,

	Duration = table.freeze({ Fast = 0.12, Normal = 0.2, Slow = 0.35 }),

	-- ZIndex de cada camada, para telas e avisos nao brigarem.
	Layer = table.freeze({ Hud = 10, Screen = 20, Modal = 40, Toast = 60 }),
}

return table.freeze(Spacing)
