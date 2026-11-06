-- Ilhas, ninhos e modelos tambem passam pela API real do Roblox nos testes.
return function(T, Harness)
	local function env()
		local sandbox = Harness.new()
		return sandbox, sandbox.environment
	end

	T.test("mundo: propriedade errada em Part falha", function()
		local _, g = env()
		local part = g.Instance.new("Part")
		T.throws(function()
			part.Ancored = true
		end, "Ancored")
	end)

	T.test("mundo: valor do tipo errado em Part falha", function()
		local _, g = env()
		local part = g.Instance.new("Part")
		T.throws(function()
			part.Size = 5
		end, "Size")
	end)

	T.test("mundo: Part aceita propriedades reais, inclusive enums", function()
		local _, g = env()
		local part = g.Instance.new("Part")
		part.Anchored = true
		part.Size = g.Vector3.new(4, 1, 4)
		part.Color = g.Color3.new(0, 1, 0)
		part.Material = g.Enum.Material.Grass
		part.Shape = g.Enum.PartType.Ball
		part.CFrame = g.CFrame.new(1, 2, 3)
		T.eq(part.Anchored, true)
	end)

	T.test("mundo: Model com PrimaryPart, PivotTo e GetPivot", function()
		local _, g = env()
		local model = g.Instance.new("Model")
		local part = g.Instance.new("Part")
		part.Parent = model
		model.PrimaryPart = part
		T.eq(model.PrimaryPart, part)
		local target = g.CFrame.new(10, 0, 0)
		model:PivotTo(target)
		T.eq(model:GetPivot(), target)
	end)

	T.test("mundo: ProximityPrompt valida propriedade, tem evento e atributos", function()
		local _, g = env()
		local prompt = g.Instance.new("ProximityPrompt")
		prompt.ActionText = "Collect"
		prompt.MaxActivationDistance = 12
		prompt:SetAttribute("NestId", "nest_1")
		T.eq(prompt:GetAttribute("NestId"), "nest_1")
		local triggered = 0
		prompt.Triggered:Connect(function()
			triggered += 1
		end)
		prompt.Triggered:Fire()
		T.eq(triggered, 1)
		T.throws(function()
			prompt.ActionTxt = "x"
		end, "ActionTxt")
	end)

	T.test("mundo: Touched conecta e metodo inexistente falha", function()
		local _, g = env()
		local part = g.Instance.new("Part")
		T.ok(part.Touched:Connect(function() end))
		T.throws(function()
			part:Explodir()
		end, "Explodir")
	end)

	T.test("mundo: Model dentro de Folder fica acessivel pelo nome", function()
		local _, g = env()
		local folder = g.Instance.new("Folder")
		local model = g.Instance.new("Model")
		model.Name = "Island_1"
		model.Parent = folder
		T.eq(folder:FindFirstChild("Island_1"), model)
		model:Destroy()
		T.eq(folder:FindFirstChild("Island_1"), nil)
	end)

	T.test("mundo: Folder e RemoteEvent seguem no falso do servidor", function()
		local _, g = env()
		T.ok(g.Instance.new("RemoteEvent").OnServerEvent)
		T.eq(g.Instance.new("Folder").ClassName, "Folder")
	end)

	T.test("mundo: Destroy libera o Parent de quem esta em Folder falso", function()
		local _, g = env()
		local folder = g.Instance.new("Folder")
		local part = g.Instance.new("Part")
		part.Parent = folder
		part:Destroy()
		T.eq(part.Parent, nil)
	end)
end
