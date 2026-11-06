--!strict
-- Atalhos de animacao.

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Tween = {}

-- Anima propriedades de uma instancia. Devolve o Tween ja iniciado.
function Tween.to(
	instance: Instance,
	properties: { [string]: any },
	duration: number?,
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?
): Tween
	local info = TweenInfo.new(duration or 0.2, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local tween = TweenService:Create(instance, info, properties)
	tween:Play()
	return tween
end

-- Interpolacao linear, exposta para ser testavel.
function Tween.lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * math.clamp(alpha, 0, 1)
end

-- Anima um numero de `from` ate `to` chamando onStep(valor) a cada quadro. Devolve uma funcao que cancela.
function Tween.number(from: number, to: number, duration: number, onStep: (number) -> ()): () -> ()
	local startedAt = os.clock()
	local connection: RBXScriptConnection? = nil
	local function stop()
		if connection then
			connection:Disconnect()
			connection = nil
		end
	end
	if duration <= 0 then
		onStep(to)
		return stop
	end
	connection = RunService.Heartbeat:Connect(function()
		local alpha = (os.clock() - startedAt) / duration
		if alpha >= 1 then
			stop()
			onStep(to)
		else
			-- ease-out quadratico
			onStep(Tween.lerp(from, to, 1 - (1 - alpha) * (1 - alpha)))
		end
	end)
	return stop
end

-- Pulso rapido de escala (feedback de toque e recompensa). Cria um UIScale se nao houver.
function Tween.pop(guiObject: GuiObject, peak: number?)
	local existing = guiObject:FindFirstChild("PopScale")
	local uiScale: UIScale
	if existing and existing:IsA("UIScale") then
		uiScale = existing
	else
		uiScale = Instance.new("UIScale")
		uiScale.Name = "PopScale"
		uiScale.Parent = guiObject
	end
	uiScale.Scale = peak or 1.12
	Tween.to(uiScale, { Scale = 1 }, 0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
end

return Tween
