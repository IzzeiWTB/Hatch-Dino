--!strict
-- Layout responsivo para celular e PC (console fora do escopo).
-- compute() e puro. bind() liga um ScreenGui: calcula a escala, aplica em UIScale e avisa mudancas.
--
-- Como funciona: todo tamanho de componente e dado em "pixels de design". A raiz da interface e um Frame
-- com UIScale; o Frame recebe Size = 1/escala para continuar cobrindo a tela inteira.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

export type Form = "phone" | "tablet" | "desktop"

export type Layout = {
	width: number, -- pixels reais
	height: number,
	form: Form,
	portrait: boolean,
	scale: number,
	virtualWidth: number, -- pixels de design (largura / escala)
	virtualHeight: number,
	compact: boolean, -- virtualWidth estreita: empilhar elementos
}

local Responsive = {}

Responsive.MIN_SCALE = 0.6
Responsive.MAX_SCALE = 1.6
Responsive.COMPACT_WIDTH = 600
Responsive.FALLBACK_WIDTH = 1280
Responsive.FALLBACK_HEIGHT = 720

-- Menor lado de referencia, em pixels reais, em que a escala vale 1.
local REFERENCE = { phone = 480, tablet = 720, desktop = 720 }

function Responsive.compute(width: number, height: number, touch: boolean): Layout
	if not (width > 0 and height > 0) then
		width, height = Responsive.FALLBACK_WIDTH, Responsive.FALLBACK_HEIGHT
	end
	local shortSide = math.min(width, height)
	local form: Form = "desktop"
	if touch then
		form = if shortSide < 600 then "phone" else "tablet"
	end
	local scale = math.clamp(shortSide / REFERENCE[form], Responsive.MIN_SCALE, Responsive.MAX_SCALE)
	local virtualWidth = width / scale
	return {
		width = width,
		height = height,
		form = form,
		portrait = height > width,
		scale = scale,
		virtualWidth = virtualWidth,
		virtualHeight = height / scale,
		compact = virtualWidth < Responsive.COMPACT_WIDTH,
	}
end

export type Binding = {
	Layout: Layout,
	Changed: Signal.Signal,
	Destroy: (self: Binding) -> (),
}

-- Mantem `root` (Frame filho de `screenGui`) e `uiScale` (filho de `root`) em dia com o tamanho da tela.
function Responsive.bind(screenGui: ScreenGui, root: Frame, uiScale: UIScale, isTouch: () -> boolean): Binding
	local changed = Signal.new()
	local binding: Binding = {
		Layout = Responsive.compute(0, 0, false),
		Changed = changed,
		Destroy = function() end,
	}

	local function refresh()
		local size = screenGui.AbsoluteSize
		local layout = Responsive.compute(size.X, size.Y, isTouch())
		uiScale.Scale = layout.scale
		root.Size = UDim2.fromScale(1 / layout.scale, 1 / layout.scale)
		binding.Layout = layout
		changed:Fire(layout)
	end

	local connection = screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	binding.Destroy = function()
		connection:Disconnect()
	end
	refresh()
	return binding
end

return Responsive
