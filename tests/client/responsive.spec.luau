return function(T, Harness)
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client"
	local Responsive = Harness.new().require(`{CLIENT}/Core/Responsive`)

	local function near(actual, expected)
		T.ok(math.abs(actual - expected) < 1e-6, `expected {expected}, got {actual}`)
	end

	T.test("responsive: celular em retrato 360x640", function()
		local layout = Responsive.compute(360, 640, true)
		T.eq(layout.form, "phone")
		T.eq(layout.portrait, true)
		near(layout.scale, 0.75)
		near(layout.virtualWidth, 480)
		T.eq(layout.compact, true)
	end)

	T.test("responsive: celular em paisagem 640x360", function()
		local layout = Responsive.compute(640, 360, true)
		T.eq(layout.form, "phone")
		T.eq(layout.portrait, false)
		near(layout.scale, 0.75)
		near(layout.virtualWidth, 640 / 0.75)
		near(layout.virtualHeight, 480)
		T.eq(layout.compact, false)
	end)

	T.test("responsive: PC 1920x1080 e 1366x768", function()
		local big = Responsive.compute(1920, 1080, false)
		T.eq(big.form, "desktop")
		near(big.scale, 1.5)
		local laptop = Responsive.compute(1366, 768, false)
		near(laptop.scale, 768 / 720)
		T.eq(laptop.compact, false)
	end)

	T.test("responsive: tablet com toque", function()
		local layout = Responsive.compute(1024, 768, true)
		T.eq(layout.form, "tablet")
	end)

	T.test("responsive: escala e limitada entre minimo e maximo", function()
		near(Responsive.compute(200, 300, true).scale, Responsive.MIN_SCALE)
		near(Responsive.compute(7680, 4320, false).scale, Responsive.MAX_SCALE)
	end)

	T.test("responsive: tamanho invalido usa valor padrao em vez de dividir por zero", function()
		local layout = Responsive.compute(0, 0, false)
		T.eq(layout.width, Responsive.FALLBACK_WIDTH)
		T.eq(layout.height, Responsive.FALLBACK_HEIGHT)
		T.ok(layout.scale > 0)
	end)

	T.test("responsive: o alvo de toque minimo continua acima de 44 px reais no menor celular", function()
		local Spacing = Harness.new().require(`{CLIENT}/UI/Theme/Spacing`)
		local layout = Responsive.compute(360, 640, true)
		T.ok(Spacing.TouchMin * layout.scale >= 44, "TouchMin real abaixo de 44")
	end)
end
