return function(T, Harness)
	local function newBootstrap()
		return Harness.new().require("ServerScriptService/Server/Bootstrap")
	end

	T.test("bootstrap: todos os Init rodam antes de qualquer Start", function()
		local order = {}
		local function service(name)
			return {
				Name = name,
				Init = function()
					table.insert(order, `init:{name}`)
				end,
				Start = function()
					table.insert(order, `start:{name}`)
				end,
			}
		end
		newBootstrap().Run({ service("a"), service("b") })
		T.deepEq(order, { "init:a", "init:b", "start:a", "start:b" })
	end)

	T.test("bootstrap: Init e Start sao opcionais", function()
		newBootstrap().Run({ { Name = "vazio" } })
		T.ok(true)
	end)

	T.test("bootstrap: erro em Init interrompe a inicializacao", function()
		local started = false
		T.throws(function()
			newBootstrap().Run({
				{
					Name = "ruim",
					Init = function()
						error("falha de init")
					end,
				},
				{
					Name = "bom",
					Start = function()
						started = true
					end,
				},
			})
		end, "ruim")
		T.no(started)
	end)
end
