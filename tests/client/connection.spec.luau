-- Aviso de conexao: servidor parado nunca pode parecer um jogo vazio.
return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"

	local function setup()
		local sandbox = Harness.new()
		local env = sandbox.environment
		local root = env.Instance.new("Frame")
		root.Name = "Root"
		local ConnectionNotice = sandbox.require(`{CLIENT}/UI/Screens/ConnectionNotice`)
		local Strings = sandbox.require("ReplicatedStorage/Shared/Config/Strings")
		local timers = {}
		local function schedule(seconds, fn)
			local timer = { seconds = seconds, fn = fn, cancelled = false }
			table.insert(timers, timer)
			return function()
				timer.cancelled = true
			end
		end
		local logs, warns = {}, {}
		local notice = ConnectionNotice.new({
			Parent = root,
			Schedule = schedule,
			Log = function(text)
				table.insert(logs, text)
			end,
			Warn = function(text)
				table.insert(warns, text)
			end,
		})
		local function fire()
			for _, timer in timers do
				if not timer.cancelled then
					timer.cancelled = true
					timer.fn()
				end
			end
		end
		return notice, timers, fire, logs, warns, Strings, ConnectionNotice
	end

	T.test("connection: o prazo e de 15 s e o aviso so aparece se o estado nao chegar", function()
		local notice, timers, fire, logs, warns, Strings, ConnectionNotice = setup()
		T.eq(ConnectionNotice.TIMEOUT_SECONDS, 15)
		T.eq(notice:IsVisible(), false)
		notice:Start()
		notice:Start()
		T.eq(#timers, 1, "iniciar duas vezes agenda uma so")
		T.eq(timers[1].seconds, 15)
		T.eq(notice:IsVisible(), false, "antes do prazo nao mostra")
		fire()
		T.eq(notice:IsVisible(), true)
		T.eq(notice.Instance.Text.Text, Strings.Connection.Failed)
		T.eq(#warns, 1)
		T.eq(#logs, 0)
	end)

	T.test("connection: o aviso some quando o estado chega e registra uma linha de log", function()
		local notice, _, fire, logs = setup()
		notice:Start()
		fire()
		T.eq(notice:IsVisible(), true)
		notice:Resolve()
		T.eq(notice:IsVisible(), false)
		T.deepEq(logs, { "Hatch Dino: client ready" })
		notice:Resolve()
		T.eq(#logs, 1, "so uma vez")
		notice:Destroy()
	end)

	T.test("connection: estado dentro do prazo cancela o aviso e nunca mostra", function()
		local notice, timers, fire, logs, warns = setup()
		notice:Start()
		notice:Resolve()
		T.eq(timers[1].cancelled, true)
		fire()
		T.eq(notice:IsVisible(), false)
		T.eq(#warns, 0)
		T.eq(#logs, 1)
		notice:Start() -- ja resolvido: nao agenda de novo
		T.eq(#timers, 1)
	end)

	T.test("connection: usa log e agendador padrao quando nao injetados", function()
		local sandbox = Harness.new()
		local root = sandbox.environment.Instance.new("Frame")
		local notice = sandbox.require(`{CLIENT}/UI/Screens/ConnectionNotice`).new({ Parent = root })
		notice:Start()
		notice:Resolve()
		T.eq(notice:IsVisible(), false)
		notice:Destroy()
	end)

	T.test("connection: com Store real, o primeiro snapshot esconde o aviso", function()
		local notice, _, fire, logs = setup()
		local sandbox = Harness.new()
		local Store = sandbox.require(`{CLIENT}/Core/Store`)
		local store = Store.new({ requestSnapshot = function() end })
		store.Ready:Connect(function()
			notice:Resolve()
		end)
		notice:Start()
		fire()
		T.eq(notice:IsVisible(), true)
		store:ApplySnapshot({ version = 1, serverNow = 1, state = { wallet = { coins = 0, gems = 0, food = 0 } } })
		T.eq(notice:IsVisible(), false)
		T.eq(#logs, 1)
		-- snapshots seguintes nao repetem o log
		store:ApplySnapshot({ version = 2, serverNow = 1, state = { wallet = { coins = 1, gems = 0, food = 0 } } })
		T.eq(#logs, 1)
	end)
end
