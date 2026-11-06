--!strict
-- Tipografia. Tamanhos em pixels de design: a escala de Core/Responsive converte para a tela real.
-- Em celular a escala fica perto de 0.75, entao Caption (18) vira cerca de 13 px reais.

local Typography = {
	Fonts = table.freeze({
		Display = Enum.Font.FredokaOne,
		Heading = Enum.Font.FredokaOne,
		Body = Enum.Font.GothamMedium,
		Strong = Enum.Font.GothamBold,
	}),

	Sizes = table.freeze({
		Display = 40,
		Title = 32,
		Heading = 26,
		Body = 22,
		Caption = 18,
	}),
}

return table.freeze(Typography)
