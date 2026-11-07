--!strict
-- Animacao de abertura do ovo (GDD secao 4): ovo na tela, iluminacao, rachaduras, revelacao do dinossauro
-- e identificacao da raridade. Pode ser pulada (Skip) e acelerada (Fast). O resultado (qual dinossauro) ja
-- veio do servidor: esta tela so o apresenta e nunca sorteia nada.
--
-- O tempo de cada passo passa por `Schedule`, injetavel para os testes avancarem a animacao sem esperar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent
local Core = UI.Parent.Core

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Rarity = require(ReplicatedStorage.Shared.Visual.Rarity)
local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local EggIcon = require(Components.EggIcon)
local ModelView = require(Components.ModelView)
local Colors = require(UI.Theme.Colors)
local EggStyles = require(UI.Theme.EggStyles)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)
local DinoList = require(Core.DinoList)
local Tween = require(Core.Tween)

export type Schedule = (seconds: number, fn: () -> ()) -> ()

export type Props = {
	Parent: Instance,
	Schedule: Schedule?,
	-- Chamado quando o jogador alterna o botao Fast (para o dono salvar settings.fastHatch).
	OnFastChanged: ((fast: boolean) -> ())?,
	-- Chamado ao fechar; recebe o resultado que foi mostrado.
	OnClosed: ((result: Result) -> ())?,
	-- Chamado ao tocar em "View dino".
	OnViewDino: ((dinoId: string) -> ())?,
}

export type Result = { speciesId: string, eggTypeId: string?, dinoId: string? }

export type Options = { speciesId: string, eggTypeId: string?, dinoId: string?, fast: boolean? }

export type HatchReveal = {
	Instance: TextButton,
	Play: (self: HatchReveal, options: Options) -> (),
	Skip: (self: HatchReveal) -> (),
	SetFast: (self: HatchReveal, fast: boolean) -> (),
	IsPlaying: (self: HatchReveal) -> boolean,
	IsOpen: (self: HatchReveal) -> boolean,
	Close: (self: HatchReveal) -> (),
	Destroy: (self: HatchReveal) -> (),
}

-- Segundos de cada passo com a velocidade normal. Fast multiplica por FAST_FACTOR.
local STEP_APPEAR = 0.5
local STEP_CRACK = 0.55
local STEP_BEFORE_REVEAL = 0.6
local FAST_FACTOR = 0.4
local SPARKS = { Common = 6, Rare = 10, Epic = 14, Legendary = 20 }

local EGG_SIZE = UDim2.fromOffset(220, 280)

local VALID_PROPS = { "Parent", "Schedule", "OnFastChanged", "OnClosed", "OnViewDino" }

local HatchReveal = {}

HatchReveal.FAST_FACTOR = FAST_FACTOR

local function defaultSchedule(seconds: number, fn: () -> ())
	task.delay(seconds, fn)
end

function HatchReveal.new(props: Props): HatchReveal
	Create.checkProps("HatchReveal", props, VALID_PROPS)
	local schedule: Schedule = props.Schedule or defaultSchedule
	local open = false
	local playing = false
	local fast = false
	local generation = 0
	local current: Result? = nil
	local revealed = false
	local modelView: ModelView.ModelView? = nil
	local egg: EggIcon.EggIcon? = nil
	local sparks: { Frame } = {}

	local overlay: TextButton = Create.new("TextButton", {
		Name = "HatchReveal",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.Overlay,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Text = "",
		Visible = false,
		ZIndex = Spacing.Layer.Modal + 5,
		Parent = props.Parent,
	})

	local stage: Frame = Create.new("Frame", {
		Name = "Stage",
		Size = UDim2.fromOffset(420, 420),
		Position = UDim2.fromScale(0.5, 0.46),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = overlay,
	})
	local glow: Frame = Create.new("Frame", {
		Name = "Glow",
		Size = UDim2.fromOffset(380, 380),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Colors.Coins,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = stage,
	}, { Create.Corner(Spacing.Radius.Pill) })
	local eggHolder: Frame = Create.new("Frame", {
		Name = "EggHolder",
		Size = EGG_SIZE,
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = stage,
	})
	local eggScale = Create.new("UIScale", { Scale = 0.2, Parent = eggHolder })
	local dinoHolder: Frame = Create.new("Frame", {
		Name = "DinoHolder",
		Size = UDim2.fromOffset(340, 340),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = stage,
	})
	local dinoScale = Create.new("UIScale", { Scale = 0.2, Parent = dinoHolder })
	local flash: Frame = Create.new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Colors.TextOnColor,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = overlay,
	})

	local rarityLabel = Create.Label({
		Name = "RarityLabel",
		Size = UDim2.new(0.9, 0, 0, 50),
		Position = UDim2.new(0.5, 0, 1, -170),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		Font = Typography.Fonts.Display,
		TextSize = Typography.Sizes.Display,
		TextColor3 = Colors.TextOnColor,
		Visible = false,
		Parent = overlay,
	})
	local nameLabel = Create.Label({
		Name = "NameLabel",
		Size = UDim2.new(0.9, 0, 0, 40),
		Position = UDim2.new(0.5, 0, 1, -120),
		AnchorPoint = Vector2.new(0.5, 0),
		Text = "",
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Title,
		TextColor3 = Colors.TextOnColor,
		Visible = false,
		Parent = overlay,
	})

	local function newButton(
		name: string,
		text: string,
		variant: Button.Variant,
		size: UDim2,
		position: UDim2,
		anchor: Vector2,
		onClick: () -> ()
	)
		return Button.new({
			Name = name,
			Text = text,
			Variant = variant,
			Size = size,
			Position = position,
			AnchorPoint = anchor,
			Parent = overlay,
			OnClick = onClick,
		})
	end

	local function stepSeconds(seconds: number): number
		return if fast then seconds * FAST_FACTOR else seconds
	end

	local skipButton: Button.Button
	local fastButton: Button.Button
	local continueButton: Button.Button
	local viewButton: Button.Button

	local self = {} :: HatchReveal
	self.Instance = overlay

	local function clearSparks()
		for _, spark in sparks do
			spark:Destroy()
		end
		sparks = {}
	end

	local function clearPlayback()
		generation += 1
		clearSparks()
		local view = modelView
		if view then
			view:Destroy()
			modelView = nil
		end
		local oldEgg = egg
		if oldEgg then
			oldEgg:Destroy()
			egg = nil
		end
	end

	local function burst(rarity: string)
		local style = Rarity.get(rarity)
		local count = SPARKS[rarity] or SPARKS.Common
		for index = 1, count do
			local angle = (index / count) * math.pi * 2
			local spark: Frame = Create.new("Frame", {
				Name = "Spark",
				Size = UDim2.fromOffset(16, 16),
				Position = UDim2.fromScale(0.5, 0.5),
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = if index % 2 == 0 then style.color else Colors.TextOnColor,
				BorderSizePixel = 0,
				Parent = stage,
			}, { Create.Corner(Spacing.Radius.Pill) })
			table.insert(sparks, spark)
			local distance = 170 + (index % 3) * 28
			Tween.to(spark, {
				Position = UDim2.new(0.5, math.cos(angle) * distance, 0.5, math.sin(angle) * distance),
				BackgroundTransparency = 1,
			}, 0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		end
	end

	-- Estado final: mostra o dinossauro, a raridade e o botao de continuar. Idempotente.
	local function reveal(token: number)
		if token ~= generation or revealed then
			return
		end
		local result = current
		if result == nil then
			return
		end
		revealed = true
		playing = false
		local info = DinoList.speciesInfo(result.speciesId)
		local style = Rarity.get(info.rarity)

		local oldEgg = egg
		if oldEgg then
			oldEgg.Instance.Visible = false
		end
		eggHolder.Visible = false
		glow.BackgroundColor3 = style.color
		Tween.to(glow, { BackgroundTransparency = 0.55 }, 0.3)

		local view = modelView
		if view == nil then
			view = ModelView.new({
				SpeciesId = result.speciesId,
				Spin = true,
				Size = UDim2.fromScale(1, 1),
				Parent = dinoHolder,
			})
			modelView = view
		end
		dinoHolder.Visible = true
		Tween.to(dinoScale, { Scale = 1 }, 0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

		flash.BackgroundTransparency = 0
		Tween.to(flash, { BackgroundTransparency = 1 }, 0.5)

		rarityLabel.Text = string.upper(Strings.Rarity[info.rarity] or info.rarity)
		rarityLabel.TextColor3 = style.color
		rarityLabel.Visible = true
		nameLabel.Text = `{info.name}  -  {Strings.Elements[info.element] or info.element}`
		nameLabel.Visible = true
		Tween.pop(rarityLabel, 1.3)
		burst(info.rarity)

		skipButton.Instance.Visible = false
		continueButton.Instance.Visible = true
		viewButton.Instance.Visible = result.dinoId ~= nil
	end

	local function crackStep(token: number, level: number)
		if token ~= generation or revealed then
			return
		end
		local active = egg
		if active then
			active:SetCrack(level)
			local shake = 6 + level * 4
			Tween.to(active.Shell, { Rotation = shake }, 0.06)
			schedule(stepSeconds(0.07), function()
				if token == generation and not revealed then
					Tween.to(active.Shell, { Rotation = -shake }, 0.06)
				end
			end)
			schedule(stepSeconds(0.14), function()
				if token == generation and not revealed then
					Tween.to(active.Shell, { Rotation = 0 }, 0.06)
				end
			end)
		end
		Tween.to(glow, { BackgroundTransparency = 0.7 - level * 0.12 }, 0.2)
	end

	skipButton = newButton(
		"Skip",
		Strings.Hatch.Skip,
		"secondary",
		UDim2.fromOffset(140, Spacing.TouchMin),
		UDim2.new(1, -Spacing.Space.LG, 0, Spacing.Space.LG),
		Vector2.new(1, 0),
		function()
			self:Skip()
		end
	)
	fastButton = newButton(
		"Fast",
		Strings.Hatch.FastOff,
		"info",
		UDim2.fromOffset(170, Spacing.TouchMin),
		UDim2.fromOffset(Spacing.Space.LG, Spacing.Space.LG),
		Vector2.zero,
		function()
			self:SetFast(not fast)
			if props.OnFastChanged then
				props.OnFastChanged(fast)
			end
		end
	)
	continueButton = newButton(
		"Continue",
		Strings.Hatch.Continue,
		"primary",
		UDim2.fromOffset(200, Spacing.TouchMin),
		UDim2.new(0.5, 110, 1, -Spacing.Space.XL),
		Vector2.new(0.5, 1),
		function()
			self:Close()
		end
	)
	viewButton = newButton(
		"ViewDino",
		Strings.Hatch.ViewDino,
		"secondary",
		UDim2.fromOffset(200, Spacing.TouchMin),
		UDim2.new(0.5, -110, 1, -Spacing.Space.XL),
		Vector2.new(0.5, 1),
		function()
			local result = current
			self:Close()
			if result and result.dinoId and props.OnViewDino then
				props.OnViewDino(result.dinoId)
			end
		end
	)
	for _, button in { skipButton, continueButton, viewButton } do
		button.Instance.Visible = false
	end
	fastButton.Instance.Visible = false

	function self.SetFast(_, value: boolean)
		fast = value
		fastButton:SetText(if value then Strings.Hatch.FastOn else Strings.Hatch.FastOff)
	end

	function self.Play(_, options: Options)
		clearPlayback()
		local token = generation
		current = { speciesId = options.speciesId, eggTypeId = options.eggTypeId, dinoId = options.dinoId }
		revealed = false
		playing = true
		open = true
		self:SetFast(options.fast == true)

		overlay.Visible = true
		eggHolder.Visible = true
		dinoHolder.Visible = false
		dinoScale.Scale = 0.2
		eggScale.Scale = 0.2
		flash.BackgroundTransparency = 1
		rarityLabel.Visible = false
		nameLabel.Visible = false
		skipButton.Instance.Visible = true
		fastButton.Instance.Visible = true
		continueButton.Instance.Visible = false
		viewButton.Instance.Visible = false

		local style = EggStyles.get(options.eggTypeId)
		glow.BackgroundColor3 = style.glow
		glow.BackgroundTransparency = 1
		local newEgg = EggIcon.new({ EggTypeId = options.eggTypeId, Size = UDim2.fromScale(1, 1), Parent = eggHolder })
		egg = newEgg

		-- 1. O ovo aparece e a luz acende.
		Tween.to(eggScale, { Scale = 1 }, stepSeconds(STEP_APPEAR), Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		Tween.to(glow, { BackgroundTransparency = 0.75 }, stepSeconds(STEP_APPEAR))

		-- 2. Tres rachaduras, cada uma mais forte, e 3. a revelacao. Cada passo e agendado quando o anterior
		-- termina, assim ligar o Fast no meio da animacao acelera o que falta.
		local steps: { { seconds: number, run: () -> () } } = {
			{
				seconds = STEP_APPEAR + 0.2,
				run = function()
					crackStep(token, 1)
				end,
			},
			{
				seconds = STEP_CRACK,
				run = function()
					crackStep(token, 2)
				end,
			},
			{
				seconds = STEP_CRACK,
				run = function()
					crackStep(token, 3)
				end,
			},
			{
				seconds = STEP_BEFORE_REVEAL,
				run = function()
					reveal(token)
				end,
			},
		}
		local function runStep(index: number)
			local step = steps[index]
			if step == nil then
				return
			end
			schedule(stepSeconds(step.seconds), function()
				if token ~= generation then
					return
				end
				step.run()
				runStep(index + 1)
			end)
		end
		runStep(1)
	end

	function self.Skip(_)
		if playing then
			reveal(generation)
		end
	end

	function self.IsPlaying(_)
		return playing
	end

	function self.IsOpen(_)
		return open
	end

	function self.Close(_)
		if not open then
			return
		end
		open = false
		playing = false
		local result = current
		clearPlayback()
		overlay.Visible = false
		skipButton.Instance.Visible = false
		fastButton.Instance.Visible = false
		continueButton.Instance.Visible = false
		viewButton.Instance.Visible = false
		if result and props.OnClosed then
			props.OnClosed(result)
		end
	end

	function self.Destroy(_)
		clearPlayback()
		skipButton:Destroy()
		fastButton:Destroy()
		continueButton:Destroy()
		viewButton:Destroy()
		overlay:Destroy()
	end

	return self
end

return HatchReveal
