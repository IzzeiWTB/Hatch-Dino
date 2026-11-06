-- Prova que a interface montada nos testes passa pela API real do Roblox.
return function(T, Harness)
	local function env()
		local sandbox = Harness.new()
		return sandbox, sandbox.environment
	end

	T.test("gui: classe inexistente falha", function()
		local _, g = env()
		T.throws(function()
			g.Instance.new("Frmae")
		end, "Frmae")
	end)

	T.test("gui: propriedade com nome errado falha", function()
		local _, g = env()
		local label = g.Instance.new("TextLabel")
		T.throws(function()
			label.Txt = "oi"
		end, "Txt")
	end)

	T.test("gui: leitura de membro inexistente falha", function()
		local _, g = env()
		local label = g.Instance.new("TextLabel")
		T.throws(function()
			return label.Txt
		end, "Txt")
	end)

	T.test("gui: valor do tipo errado falha", function()
		local _, g = env()
		local frame = g.Instance.new("Frame")
		T.throws(function()
			frame.Size = "grande"
		end, "Size")
	end)

	T.test("gui: enum e tipos reais sao aceitos, inclusive propriedade herdada", function()
		local _, g = env()
		local button = g.Instance.new("TextButton")
		button.AutoButtonColor = false
		button.Text = "Hatch"
		button.TextTruncate = g.Enum.TextTruncate.AtEnd
		button.Size = g.UDim2.fromScale(1, 1)
		button.AnchorPoint = g.Vector2.new(0.5, 0.5)
		button.BackgroundColor3 = g.Color3.new(1, 0, 0)
		T.eq(button.Text, "Hatch")
		T.eq(button.AutoButtonColor, false)
	end)

	T.test("gui: enum com valor de outro tipo falha", function()
		local _, g = env()
		local label = g.Instance.new("TextLabel")
		T.throws(function()
			label.TextTruncate = g.Enum.FillDirection.Horizontal
		end)
	end)

	T.test("gui: eventos conectam e disparam nos testes", function()
		local _, g = env()
		local button = g.Instance.new("TextButton")
		local clicks = 0
		button.Activated:Connect(function()
			clicks += 1
		end)
		button.Activated:Fire()
		T.eq(clicks, 1)
	end)

	T.test("gui: evento inexistente falha", function()
		local _, g = env()
		local button = g.Instance.new("TextButton")
		T.throws(function()
			return button.OnTapped
		end, "OnTapped")
	end)

	T.test("gui: hierarquia devolve os mesmos objetos", function()
		local _, g = env()
		local frame = g.Instance.new("Frame")
		local label = g.Instance.new("TextLabel")
		label.Name = "Title"
		label.Parent = frame
		T.eq(frame:FindFirstChild("Title"), label)
		T.eq(frame:GetChildren()[1], label)
		T.eq(label.Parent, frame)
		T.ok(label:IsA("GuiObject"))
	end)

	T.test("gui: GetPropertyChangedSignal valida o nome", function()
		local _, g = env()
		local frame = g.Instance.new("Frame")
		T.ok(frame:GetPropertyChangedSignal("AbsoluteSize"))
		T.throws(function()
			frame:GetPropertyChangedSignal("AbsoluteTamanho")
		end, "AbsoluteTamanho")
	end)

	T.test("gui: TweenService valida as propriedades e aplica o destino", function()
		local sandbox, g = env()
		local TweenService = sandbox.game:GetService("TweenService")
		local frame = g.Instance.new("Frame")
		local info = g.TweenInfo.new(0.2)
		local target = g.UDim2.fromScale(0.5, 0.5)
		local tween = TweenService:Create(frame, info, { Size = target })
		local finished = false
		tween.Completed:Connect(function()
			finished = true
		end)
		tween:Play()
		T.eq(frame.Size, target)
		T.ok(finished)
		T.throws(function()
			TweenService:Create(frame, info, { Tamanho = target })
		end, "Tamanho")
	end)

	T.test("gui: RemoteEvent continua usando o falso do servidor", function()
		local _, g = env()
		local remote = g.Instance.new("RemoteEvent")
		remote:FireAllClients(1)
		T.eq(#remote.fired, 1)
	end)
end
