--!strict
-- Regressao do init.client real: o ponto de entrada monta a interface uma unica vez, mesmo que
-- ele rode de novo (sync Rojo, respawn, re-require). Carrega o modulo de verdade no sandbox:
-- o PlayerGui e a pasta Remotes sao os do proprio harness, nao uma simulacao.
return function(T, Harness)
	local function countByName(parent: any, name: string): number
		local total = 0
		-- O PlayerGui e um falso (com _children); o resto e instancia real (GetChildren).
		local children = rawget(parent, "_children") or parent:GetChildren()
		for _, child in children do
			if child ~= nil and child.Name == name then
				total += 1
			end
		end
		return total
	end

	local function navBarOf(playerGui: any): any
		local gui = playerGui:FindFirstChild("HatchDinoUI")
		T.ok(gui, "a interface nao foi montada")
		local root = gui:FindFirstChild("Root")
		T.ok(root, "a interface nao tem o Root")
		local hud = root:FindFirstChild("Hud")
		T.ok(hud, "a interface nao tem o HUD")
		return hud:FindFirstChild("NavBar")
	end

	T.test("init.client: monta a interface uma unica vez", function()
		local sandbox = Harness.new({ client = true })
		local playerGui = sandbox.playerGui

		sandbox.require("StarterPlayer/StarterPlayerScripts/Client")

		T.eq(countByName(playerGui, "HatchDinoUI"), 1, "um ScreenGui no PlayerGui")
		local navBar = navBarOf(playerGui)
		T.ok(navBar, "a HUD nao tem a NavBar")
	end)

	T.test("init.client: rodar de novo nao duplica a interface", function()
		local sandbox = Harness.new({ client = true })
		local playerGui = sandbox.playerGui

		sandbox.require("StarterPlayer/StarterPlayerScripts/Client")
		-- fresh = true ignora o cache do require e roda o modulo de novo.
		sandbox.require("StarterPlayer/StarterPlayerScripts/Client", { fresh = true })

		T.eq(countByName(playerGui, "HatchDinoUI"), 1, "continua um ScreenGui no PlayerGui")
	end)

	T.test("init.client: a NavBar tem um botao Dex so", function()
		local sandbox = Harness.new({ client = true })
		local playerGui = sandbox.playerGui

		sandbox.require("StarterPlayer/StarterPlayerScripts/Client")
		sandbox.require("StarterPlayer/StarterPlayerScripts/Client", { fresh = true })

		local navBar = navBarOf(playerGui)
		T.ok(navBar, "a HUD nao tem a NavBar")
		T.eq(countByName(navBar, "DinoDex"), 1, "um botao Dex so")
		T.ok(navBar:FindFirstChild("BattleArena"), "o atalho de batalha continua no lugar")
	end)

	T.test("init.client: os remotes da batalha existem no servidor", function()
		local sandbox = Harness.new({ client = true })
		local remotes = sandbox.replicatedStorage:FindFirstChild("Remotes")
		T.ok(remotes, "a pasta Remotes nao foi criada")
		for _, name in
			{
				"ActionRequest",
				"ActionResult",
				"StateSnapshot",
				"StatePatch",
				"GameEvent",
				"BattleStart",
				"BattleEvent",
			}
		do
			T.ok(remotes:FindFirstChild(name), `falta o remote {name}`)
		end
	end)
end
