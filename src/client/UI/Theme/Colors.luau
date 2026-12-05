--!strict
-- Paleta: mundo pre-historico vibrante. Folhagem, ambar de sol, lava e ceu sobre superficies cor de areia.
-- Valores provisorios ate a direcao de arte ser aprovada; todo componente le daqui.

local Colors = {
	-- Superficies
	Panel = Color3.fromRGB(255, 244, 218),
	PanelAlt = Color3.fromRGB(246, 227, 190),
	PanelStroke = Color3.fromRGB(122, 82, 50),
	Track = Color3.fromRGB(94, 64, 42),
	Overlay = Color3.fromRGB(24, 16, 10),

	-- Texto
	Text = Color3.fromRGB(72, 45, 28),
	TextMuted = Color3.fromRGB(140, 108, 84),
	TextOnColor = Color3.fromRGB(255, 255, 255),
	TextShadow = Color3.fromRGB(40, 24, 14),

	-- Marca e acoes
	Primary = Color3.fromRGB(96, 196, 72),
	PrimaryDark = Color3.fromRGB(52, 142, 48),
	Secondary = Color3.fromRGB(255, 176, 40),
	SecondaryDark = Color3.fromRGB(214, 120, 10),
	Danger = Color3.fromRGB(240, 84, 60),
	DangerDark = Color3.fromRGB(170, 44, 28),
	Info = Color3.fromRGB(70, 172, 252),
	InfoDark = Color3.fromRGB(34, 108, 192),
	Disabled = Color3.fromRGB(196, 186, 174),
	DisabledDark = Color3.fromRGB(150, 140, 128),
	Epic = Color3.fromRGB(170, 90, 240),

	-- Moedas
	Coins = Color3.fromRGB(255, 200, 40),
	CoinsDark = Color3.fromRGB(200, 140, 10),
	Gems = Color3.fromRGB(80, 224, 232),
	GemsDark = Color3.fromRGB(30, 150, 180),
	Food = Color3.fromRGB(255, 112, 82),
	FoodDark = Color3.fromRGB(190, 64, 44),

	-- Avisos
	ToastInfo = Color3.fromRGB(52, 120, 200),
	ToastSuccess = Color3.fromRGB(56, 150, 56),
	ToastError = Color3.fromRGB(196, 56, 40),

	-- Elementos estruturais
	Background = Color3.fromRGB(255, 255, 255),
	Border = Color3.fromRGB(122, 82, 50),

	-- Texto alternativo
	TextPrimary = Color3.fromRGB(72, 45, 28),
	TextDisabled = Color3.fromRGB(140, 108, 84),
}

return table.freeze(Colors)
