--!strict
-- Construtor de instancias de interface: Create.new("Frame", {props}, {filhos}). Parent e aplicado por ultimo.
-- Tambem concentra os enfeites repetidos (cantos, contorno, margem) para os componentes ficarem curtos.

local Create = {}

local function build(className: string, props: { [string]: any }?, children: { any }?): any
	local instance = (Instance :: any).new(className)
	local parent = nil
	if props then
		for key, value in props do
			if key == "Parent" then
				parent = value
			else
				instance[key] = value
			end
		end
	end
	if children then
		for _, child in children do
			child.Parent = instance
		end
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

-- Create.new("Frame", {props}, {filhos})
function Create.new(className: string, props: { [string]: any }?, children: { any }?): any
	return build(className, props, children)
end

function Create.Corner(radius: number): any
	return build("UICorner", { CornerRadius = UDim.new(0, radius) })
end

function Create.Stroke(color: Color3, thickness: number): any
	return build("UIStroke", {
		Color = color,
		Thickness = thickness,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Create.Padding(all: number): any
	local unit = UDim.new(0, all)
	return build("UIPadding", { PaddingTop = unit, PaddingBottom = unit, PaddingLeft = unit, PaddingRight = unit })
end

-- Lista horizontal ou vertical com espacamento fixo.
function Create.List(horizontal: boolean, gap: number): any
	return build("UIListLayout", {
		FillDirection = if horizontal then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

-- Rotulo de texto padrao: sem fundo, truncado com reticencias.
-- Recusa chave desconhecida em Props. O verificador de tipos nao pega `OnClik` no lugar de `OnClick`
-- quando todos os campos sao opcionais, e o resultado seria um botao morto sem nenhum erro.
function Create.checkProps(component: string, props: any, allowed: { string })
	if type(props) ~= "table" then
		error(`{component}: props must be a table, got {typeof(props)}`, 3)
	end
	for key in props do
		if table.find(allowed, key) == nil then
			error(`{component}: unknown prop "{tostring(key)}" (valid: {table.concat(allowed, ", ")})`, 3)
		end
	end
end

function Create.Label(props: { [string]: any }): any
	local merged: { [string]: any } = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = false,
	}
	for key, value in props do
		merged[key] = value
	end
	return build("TextLabel", merged)
end

return Create
