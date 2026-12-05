-- Primeira sessao de ponta a ponta: interface real contra servicos reais, no mesmo sandbox.
-- Os specs de tests/client usam servidor falso, e os de tests/gameplay nao montam a interface. Este e o unico
-- lugar em que os dois lados se encontram antes do Studio. As mensagens passam por JSON, como em um RemoteEvent:
-- cliente e servidor nunca compartilham a mesma tabela. Limites de frequencia sao os reais.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local task = require("@lune/task")

local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

local function wire(...)
	local packed = table.pack(...)
	local copied = {}
	for index = 1, packed.n do
		local value = packed[index]
		if value ~= nil then
			copied[index] = serde.decode("json", serde.encode("json", { v = value })).v
		end
	end
	return table.unpack(copied, 1, packed.n)
end

return function(T, Harness)
	local Support = luau.load(fs.readFile("tests/gameplay/support/server.luau"))()

	local function newServer(backend, jobId)
		return Support.new(Harness, {
			backend = backend,
			jobId = jobId,
			limited = true,
			overrides = {
				delay = function(_, callback)
					task.delay(0, callback)
				end,
			},
		})
	end

	local function waitFor(condition, label)
		for _ = 1, 400 do
			if condition() then
				return
			end
			task.wait()
		end
		error(`tempo esgotado esperando: {label}`, 2)
	end

	local function named(root, name)
		local found = root:FindFirstChild(name, true)
		T.ok(found, `nao achei {name}`)
		return found
	end

	-- Liga um cliente real a um jogador do servidor real.
	local function connect(ctx, player)
		local sandbox = ctx.sandbox
		local env = sandbox.environment
		local function load(path)
			return sandbox.require(`{CLIENT}/{path}`)
		end
		local Actions = sandbox.require("ReplicatedStorage/Shared/Constants/Actions")

		for _, name in { "ActionResult", "StateSnapshot", "StatePatch", "GameEvent", "BattleEvent" } do
			local remote = ctx.remote(name)
			local previous = remote.FireClient
			remote.FireClient = function(self, target, ...)
				previous(self, target, ...)
				if target == player then
					self.OnClientEvent:Fire(wire(...))
				end
			end
		end
		ctx.remote("ActionRequest").FireServer = function(self, ...)
			self.OnServerEvent:Fire(player, wire(...))
		end

		local Store, Net, Toast, Navigation, Mount =
			load("Core/Store"),
			load("Core/Net"),
			load("UI/Components/Toast"),
			load("Controllers/NavigationController"),
			load("UI/Mount")

		local root = env.Instance.new("Frame")
		root.Name = "Root"
		local net = Net.new({
			actionRequest = ctx.remote("ActionRequest"),
			actionResult = ctx.remote("ActionResult"),
		})
		local store = Store.new({
			requestSnapshot = function()
				net:Request(Actions.RequestSnapshot, {})
			end,
		})
		store:Attach(ctx.remote("StateSnapshot"), ctx.remote("StatePatch"))
		local navigation = Navigation.new()
		local toast = Toast.new(root)
		local errors = {}
		net.Completed:Connect(function(action, result)
			if not result.ok and action ~= Actions.RequestSnapshot then
				table.insert(errors, `{action}:{result.code}`)
				toast:ShowError(result.code)
			end
		end)

		local queue, clock = {}, 0
		local client = { root = root, net = net, store = store, navigation = navigation, errors = errors }
		function client.advanceAnimation(seconds)
			local target = clock + seconds
			while true do
				local best, bestIndex = nil, nil
				for index, item in queue do
					if item.at <= target + 1e-9 and (best == nil or item.at < best.at) then
						best, bestIndex = item, index
					end
				end
				if best == nil then
					clock = target
					return
				end
				table.remove(queue, bestIndex)
				clock = math.max(clock, best.at)
				best.fn()
			end
		end
		client.mount = Mount.start({
			Root = root,
			Store = store,
			Net = net,
			Navigation = navigation,
			Toast = toast,
			GetServerTime = function()
				return sandbox.now
			end,
			GameEvent = ctx.remote("GameEvent"),
			BattleStart = ctx.remote("BattleStart"),
			BattleEvent = ctx.remote("BattleEvent"),
			Schedule = function(seconds, fn)
				table.insert(queue, { at = clock + seconds, fn = fn })
			end,
		})
		waitFor(function()
			return store:IsReady()
		end, "primeiro snapshot")
		return client
	end

	local function tick(ctx, seconds)
		ctx.sandbox:advance(seconds)
		ctx.sandbox.fakes.RunService.Heartbeat:Fire(seconds)
	end

	local function onlyEgg(client)
		local id = next(client.store:GetState().eggs)
		T.ok(id, "ovo no estado do cliente")
		return id
	end

	T.test("integracao: primeira sessao completa, do join ate voltar em outro servidor", function()
		local backend = Harness.newDataStoreBackend()
		local ctx = newServer(backend, "A")
		local Species = ctx.sandbox.require("ReplicatedStorage/Shared/Config/Species")
		local player = ctx.join(101)
		local client = connect(ctx, player)

		-- Entrou: ilha propria, HUD com o estado real e o ovo inicial.
		T.ok(ctx.svc.IslandService.GetIsland(player), "ilha criada")
		local hud = client.mount.Hud.Instance
		T.eq(hud.Currencies.coinsPill.Value.Text, "150")

		-- Incuba pela tela Hatch real.
		hud.NavBar.Hatch.Activated:Fire()
		local hatchWindow = named(client.root, "HatchWindow")
		local eggId = onlyEgg(client)
		named(hatchWindow, `Egg_{eggId}`).Actions.Incubate.Activated:Fire()
		waitFor(function()
			return client.store:GetState().eggs[eggId].state == "incubating"
		end, "ovo incubando")
		local slot = named(hatchWindow, "Slot1")

		-- Chocar antes da hora: o botao fica desabilitado, entao nada e enviado.
		slot.Actions.Hatch.Activated:Fire()
		task.wait(0.02)
		T.deepEq(client.errors, {}, "botao desabilitado nao envia pedido")

		-- Um cliente adulterado ignora o botao: quem barra e o servidor real.
		local Actions = ctx.sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
		local answered = false
		client.net:Request(Actions.HatchEgg, { eggId = eggId }, function()
			answered = true
		end)
		waitFor(function()
			return answered
		end, "recusa do servidor")
		T.ok(client.store:GetState().eggs[eggId] ~= nil, "ovo continua la")

		-- Passa o tempo de verdade, a contagem acaba e choca com animacao.
		tick(ctx, 31)
		waitFor(function()
			return slot.Actions:FindFirstChild("Hatch") ~= nil and slot.Actions.Hatch.Active ~= false
		end, "botao de chocar")
		slot.Actions.Hatch.Activated:Fire()
		local reveal = client.mount.Reveal
		waitFor(function()
			return reveal:IsOpen()
		end, "animacao abriu")
		waitFor(function()
			return next(client.store:GetState().dinos) ~= nil
		end, "dinossauro no estado")
		client.advanceAnimation(5)
		T.eq(reveal:IsPlaying(), false)
		local dinoId, dino = next(client.store:GetState().dinos)
		local species = Species.ById[dino.speciesId]
		T.ok(string.find(reveal.Instance.NameLabel.Text, species.name, 1, true), "revelacao mostra a especie sorteada")
		T.eq(client.store:GetState().eggs[eggId], nil)

		-- Coloca no ninho pela tela de detalhes.
		reveal.Instance.ViewDino.Activated:Fire()
		local details = named(client.root, "DinoDetailsWindow")
		T.eq(named(details, "Name").Text, species.name)
		named(details, "NestAction").Activated:Fire()
		named(details, "nest_1").Activated:Fire()
		waitFor(function()
			return client.store:GetState().dinos[dinoId].nestId == "nest_1"
		end, "dino no ninho")
		client.navigation:Close()

		-- O modelo apareceu no mundo.
		local island = ctx.svc.IslandService.GetIsland(player)
		local nest = named(island, "nest_1")
		T.ok(nest:FindFirstChild("Dino"), "modelo no ninho")

		-- Acionar o prompt real abre o painel no cliente do dono.
		local prompt = named(nest, "Prompt")
		prompt.Triggered:Fire(player)
		waitFor(function()
			return client.navigation:GetCurrent() == "NestPanel"
		end, "painel do ninho")
		local panel = named(client.root, "NestPanelWindow")

		-- Coins acumulam e a coleta chega ao HUD.
		tick(ctx, 60)
		local coinsBefore = client.store:GetState().wallet.coins
		local rate = ctx.svc.ProductionService.RateFor(player, "nest_1")
		T.ok(rate > 0, "taxa do ninho")
		named(panel, "Collect").Activated:Fire()
		waitFor(function()
			return client.store:GetState().wallet.coins > coinsBefore
		end, "coleta")
		T.eq(client.store:GetState().wallet.coins, coinsBefore + math.floor(rate * 60))
		-- O numero do HUD anima por Heartbeat, que o motor dispara a cada quadro.
		waitFor(function()
			ctx.sandbox.fakes.RunService.Heartbeat:Fire(0.1)
			return hud.Currencies.coinsPill.Value.Text ~= "150"
		end, "HUD atualizado")

		-- Deixa acumular sem coletar, sai e volta em outro servidor uma hora depois.
		tick(ctx, 600)
		local pendingAtExit = ctx.svc.ProductionService.Pending(player, "nest_1")
		local coinsAtExit = ctx.data(player).wallet.coins
		ctx.leave(player)
		T.eq(ctx.svc.IslandService.GetSlot(player), nil, "slot liberado")

		local ctx2 = newServer(backend, "B")
		ctx2.sandbox.now = ctx.sandbox.now + 3600
		local again = ctx2.join(101)
		local back = connect(ctx2, again)

		waitFor(function()
			return back.mount.OfflineReward:IsOpen()
		end, "tela offline")
		named(back.root, "Collect").Activated:Fire()

		-- Tudo como foi deixado, e nada do acumulado se perdeu.
		local state = back.store:GetState()
		T.eq(state.dinos[dinoId].speciesId, dino.speciesId)
		T.eq(state.dinos[dinoId].nestId, "nest_1")
		T.eq(state.island.nests.nest_1.dinoId, dinoId)
		local expected = coinsAtExit + pendingAtExit + math.floor(rate * 0.5 * 3600)
		T.eq(state.wallet.coins, expected, "Coins depois de voltar")
		local island2 = ctx2.svc.IslandService.GetIsland(again)
		T.ok(named(island2, "nest_1"):FindFirstChild("Dino"), "modelo reconstruido no novo servidor")

		T.deepEq(client.errors, { "HatchEgg:EGG_NOT_READY" }, "unico erro foi chocar cedo")
		T.deepEq(back.errors, {}, "nenhum erro ao voltar")
	end)

	T.test("integracao: comprar na loja real debita e o ovo aparece no Hatch", function()
		local ctx = newServer(Harness.newDataStoreBackend(), "A")
		local player = ctx.join(102)
		local client = connect(ctx, player)
		local hud = client.mount.Hud.Instance
		hud.NavBar.Shop.Activated:Fire()
		local shop = named(client.root, "ShopWindow")
		named(named(shop, "basic_egg"), "Buy").Activated:Fire()
		waitFor(function()
			return client.store:GetState().wallet.coins == 50
		end, "debito")
		local count = 0
		for _ in client.store:GetState().eggs do
			count += 1
		end
		T.eq(count, 2, "ovo inicial mais o comprado")
		T.deepEq(client.errors, {})
	end)

	T.test("integracao: prompt de outro jogador nao abre nada", function()
		local ctx = newServer(Harness.newDataStoreBackend(), "A")
		local owner = ctx.join(103)
		local stranger = ctx.join(104)
		local client = connect(ctx, owner)
		local nest = named(ctx.svc.IslandService.GetIsland(owner), "nest_1")
		named(nest, "Prompt").Triggered:Fire(stranger)
		task.wait(0.02)
		T.eq(client.navigation:GetCurrent(), nil)
	end)

	T.test("integracao: acao recusada pelo servidor real vira erro visivel, sem quebrar a interface", function()
		local ctx = newServer(Harness.newDataStoreBackend(), "A")
		local player = ctx.join(105)
		local client = connect(ctx, player)
		local Actions = ctx.sandbox.require("ReplicatedStorage/Shared/Constants/Actions")
		local done = false
		client.net:Request(Actions.AssignNest, { dinoId = "nao-existe", nestId = "nest_1" }, function()
			done = true
		end)
		waitFor(function()
			return done
		end, "resposta")
		T.deepEq(client.errors, { "AssignNest:NOT_FOUND" })
	end)
end
