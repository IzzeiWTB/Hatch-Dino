--!strict
-- Tela de batalha: selecao de time (pre-batalha) e campo de batalha (durante).
-- Escuta BattleStart e BattleEvent do servidor; envia BattleAction e ForfeitBattle via Net.
-- Nao contem logica de gameplay — o motor roda no servidor (src/server/Battle/).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local ErrorCodes = require(ReplicatedStorage.Shared.Constants.ErrorCodes)
local Npcs = require(ReplicatedStorage.Shared.Config.Npcs)
local Skills = require(ReplicatedStorage.Shared.Config.Skills)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Guid = require(ReplicatedStorage.Shared.Modules.Guid)
local Types = require(ReplicatedStorage.Shared.Types)

local Components = UI.Components
local Button = require(Components.Button)
local Create = require(Components.Create)
local ProgressBar = require(Components.ProgressBar)
local Window = require(Components.Window)
local Colors = require(UI.Theme.Colors)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)

export type Dependencies = {
	Parent: Instance,
	Store: any,
	Net: any,
	Navigation: any,
	Toast: any,
	GetServerTime: () -> number,
	-- Remotes do servidor: o inicio da batalha e os eventos de turno.
	BattleStart: any,
	BattleEvent: any,
}

export type BattleScreen = {
	Instance: TextButton,
	Show: (self: BattleScreen, args: any?) -> (),
	Hide: (self: BattleScreen) -> (),
	Destroy: (self: BattleScreen) -> (),
}

local VALID_PROPS = { "Parent", "Store", "Net", "Navigation", "Toast", "GetServerTime", "BattleStart", "BattleEvent" }

local BattleScreen = {}

function BattleScreen.new(deps: Dependencies): BattleScreen
	Create.checkProps("BattleScreen", deps, VALID_PROPS)

	local store = deps.Store
	local net = deps.Net
	local toast = deps.Toast

	-- Estado local da tela.
	local battleId: string? = nil
	-- requestId da batalha (nao o do Net): e o que o servidor valida nas acoes do turno.
	local requestId: string? = nil
	local phase: string = "idle" -- idle | selecting | fighting | ended
	local playerTeam: { Types.DinoRecord? } = {}
	local selectedUnits: { boolean } = {}
	local selectedNpcId: string? = nil
	local selectedTargetId: string? = nil
	local currentRound: number = 1
	local eventsLog: { string } = {}
	-- Cartoes do inimigo, por unitId, para marcar o alvo escolhido.
	local enemyCards: { [string]: TextButton } = {}
	-- Textos dos cartoes do inimigo: escolher o alvo troca a cor do texto junto com o fundo.
	local enemyCardLabels: { [string]: { name: TextLabel, sub: TextLabel } } = {}
	-- Nome de cada unidade da batalha, por unitId, para o log.
	local unitNames: { [string]: string } = {}

	-- === UI ===

	local window = Window.new({
		Title = Strings.Screens.BattleArena,
		Name = "BattleWindow",
		Parent = deps.Parent,
		OnUserClose = function()
			if phase == "idle" or phase == "ended" then
				deps.Navigation:Close()
			end
		end,
	})

	local content = window.Content

	-- Tela de selecao de time.
	local selectFrame = Create.new("Frame", {
		Name = "TeamSelect",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = content,
	})

	local selectLabel = Create.Label({
		Name = "Title",
		Size = UDim2.new(1, -140, 0, 28),
		BackgroundTransparency = 1,
		Text = "Pick your team",
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextPrimary,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = selectFrame,
	})

	local selectedCountLabel = Create.Label({
		Name = "SelectedCount",
		Size = UDim2.fromOffset(120, 28),
		Position = UDim2.new(1, -130, 0, 0),
		BackgroundTransparency = 1,
		Text = "0 / 3",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Right,
		Parent = selectFrame,
	})

	-- Adversario: os NPCs do config compartilhado (src/shared/Config/Npcs).
	local npcRow = Create.new("Frame", {
		Name = "NpcRow",
		Size = UDim2.new(1, -Spacing.Space.MD, 0, 28),
		Position = UDim2.fromOffset(Spacing.Space.MD, 30),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = selectFrame,
	}, {
		Create.List(true, 8),
	})

	local npcButtons: { [string]: TextButton } = {}

	local function selectNpc(npcId: string)
		selectedNpcId = npcId
		local npc = Npcs.ById[npcId]
		selectLabel.Text = `Pick your team vs {npc and npc.name or "?"}`
		for id, button in npcButtons do
			local chosen = id == npcId
			button.BackgroundColor3 = if chosen then Colors.PrimaryDark else Colors.Panel
			local stroke = button:FindFirstChildOfClass("UIStroke")
			if stroke then
				stroke.Color = if chosen then Colors.Primary else Colors.Border
			end
		end
	end

	for index, npc in Npcs.List do
		local npcId = npc.id
		local button = Create.new("TextButton", {
			Name = npcId,
			Size = UDim2.fromOffset(170, 26),
			BackgroundColor3 = Colors.Panel,
			BorderSizePixel = 0,
			LayoutOrder = index,
			Text = npc.name,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = Colors.TextPrimary,
			Font = Typography.Fonts.Body,
			Parent = npcRow,
		}, {
			Create.Corner(Spacing.Radius.SM),
			Create.Stroke(Colors.Border, Spacing.Stroke.Normal),
		})
		button.MouseButton1Click:Connect(function()
			selectNpc(npcId)
		end)
		npcButtons[npcId] = button
	end

	local dinoGrid = Create.new("ScrollingFrame", {
		Name = "DinoGrid",
		Size = UDim2.new(1, 0, 1, -76),
		Position = UDim2.fromOffset(0, 62),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		Parent = selectFrame,
	}, {
		Create.new("UIGridLayout", {
			CellSize = UDim2.fromOffset(140, 120),
			CellPadding = UDim2.fromOffset(8, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Declarado antes: o OnClick usa o proprio botao.
	local startButton: Button.Button
	startButton = Button.new({
		Name = "StartBattle",
		Text = "Start Battle",
		Variant = "danger",
		Size = UDim2.fromOffset(160, 36),
		Position = UDim2.new(1, -170, 1, -44),
		Parent = selectFrame,
		OnClick = function()
			if phase ~= "selecting" then
				return
			end
			local chosen: { string } = {}
			for i, dino in playerTeam do
				if selectedUnits[i] and dino then
					table.insert(chosen, dino.id)
				end
			end
			if #chosen == 0 or selectedNpcId == nil then
				toast:ShowError(ErrorCodes.NOT_FOUND)
				return
			end
			startButton:SetLoading(true)
			-- O servidor valida tudo; o time escolhido vai no pedido.
			net:Request(Actions.StartBattle, {
				requestId = Guid.new(),
				npcId = selectedNpcId,
				dinoIds = chosen,
			})
		end,
	})

	-- Tela de batalha.
	local battleFrame = Create.new("Frame", {
		Name = "BattleField",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		Parent = content,
	})

	-- Header: turn info + forfeit.
	local battleHeader = Create.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = battleFrame,
	})

	local turnLabel = Create.Label({
		Name = "TurnLabel",
		Size = UDim2.new(1, -120, 1, 0),
		BackgroundTransparency = 1,
		Text = "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = battleHeader,
	})

	-- Declarado antes: o OnClick usa o proprio botao.
	local forfeitButton: Button.Button
	forfeitButton = Button.new({
		Name = "Forfeit",
		Text = "Forfeit",
		Variant = "ghost",
		Size = UDim2.new(0, 80, 1, 0),
		Position = UDim2.new(1, -90, 0, 0),
		Parent = battleHeader,
		OnClick = function()
			if phase ~= "fighting" or requestId == nil then
				return
			end
			forfeitButton:SetLoading(true)
			net:Request(Actions.ForfeitBattle, { requestId = requestId })
		end,
	})

	-- Teams area: side-by-side. A altura sobra ate o log; o log e as habilidades ficam
	-- ancorados na base do painel (Position com escala 1 no eixo Y).
	local teamsFrame = Create.new("Frame", {
		Name = "Teams",
		Size = UDim2.new(1, 0, 1, -234),
		Position = UDim2.fromOffset(0, 34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = battleFrame,
	}, {
		Create.List(true, 16),
	})

	-- Cada time e uma coluna: as unidades empilham (UIListLayout) para nao se sobrepor.
	local playerTeamFrame = Create.new("Frame", {
		Name = "PlayerTeam",
		Size = UDim2.new(0.5, -12, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = teamsFrame,
	}, {
		Create.List(false, 10),
	})

	local enemyTeamFrame = Create.new("Frame", {
		Name = "EnemyTeam",
		Size = UDim2.new(0.5, -12, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = teamsFrame,
	}, {
		Create.List(false, 10),
	})

	-- Skill buttons (bottom).
	local skillsFrame = Create.new("Frame", {
		Name = "Skills",
		Size = UDim2.new(1, 0, 0, 80),
		Position = UDim2.new(0, 0, 1, -80),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = battleFrame,
	}, {
		Create.List(true, 16),
	})

	local skillButtons: { Button.Button } = {}

	-- Battle log. E uma rolagem com canvas automatico: o texto cresce e a visao desce
	-- para a ultima linha. Com um rotulo fixo, as linhas novas (as que importam) ficavam
	-- fora do quadro e o jogador lia o log antigo.
	local logFrame = Create.new("ScrollingFrame", {
		Name = "Log",
		Size = UDim2.new(1, 0, 0, 120),
		Position = UDim2.new(0, 0, 1, -200),
		BackgroundColor3 = Colors.PanelAlt,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Colors.Border,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = battleFrame,
	}, {
		Create.Corner(Spacing.Radius.SM),
	})

	local logLabel = Create.Label({
		Name = "LogText",
		Size = UDim2.new(1, -(Spacing.Space.MD + 8), 0, 0),
		Position = UDim2.fromOffset(Spacing.Space.MD, Spacing.Space.SM),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Caption,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.None,
		Parent = logFrame,
	})

	-- Result overlay.
	local resultOverlay = Create.new("Frame", {
		Name = "ResultOverlay",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.4,
		ZIndex = 10,
		Visible = false,
		Parent = content,
	})

	local resultFrame = Create.new("Frame", {
		Name = "ResultCard",
		Size = UDim2.fromOffset(300, 200),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Colors.Panel,
		BorderSizePixel = 0,
		Parent = resultOverlay,
	}, {
		Create.Corner(Spacing.Radius.MD),
		Create.Stroke(Colors.Border, Spacing.Stroke.Normal),
	})

	local resultTitle = Create.Label({
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 48),
		BackgroundTransparency = 1,
		Text = "",
		Font = Typography.Fonts.Heading,
		TextSize = Typography.Sizes.Title,
		TextColor3 = Colors.TextPrimary,
		Parent = resultFrame,
	})

	local resultBody = Create.Label({
		Name = "Body",
		Size = UDim2.new(1, -Spacing.Space.LG, 1, -96),
		Position = UDim2.fromOffset(Spacing.Space.LG, 52),
		BackgroundTransparency = 1,
		Text = "",
		Font = Typography.Fonts.Body,
		TextSize = Typography.Sizes.Body,
		TextColor3 = Colors.TextMuted,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Parent = resultFrame,
	})

	Button.new({
		Name = "Close",
		Text = Strings.Common.Close,
		Variant = "primary",
		Size = UDim2.fromOffset(120, 36),
		Position = UDim2.new(0.5, -60, 1, -44),
		Parent = resultFrame,
		OnClick = function()
			resultOverlay.Visible = false
			deps.Navigation:Close()
		end,
	})

	-- === Helpers ===

	local function clearSkillButtons()
		for _, btn in skillButtons do
			btn:Destroy()
		end
		table.clear(skillButtons)
	end

	local function buildSkillButton(skillId: string, label: string, onUse: () -> ())
		local btn = Button.new({
			Name = skillId,
			Text = label,
			Variant = "secondary",
			-- Nome de habilidade em legenda e botao mais largo: em corpo de texto
			-- "Pebble Barrage" era cortado em "Pebble...".
			TextSize = Typography.Sizes.Caption,
			Size = UDim2.fromOffset(170, 72),
			Parent = skillsFrame,
			OnClick = onUse,
		})
		table.insert(skillButtons, btn)
		return btn
	end

	-- Envia a acao do turno: unidade, habilidade, alvo e o numero do turno (o servidor valida os tres).
	local function sendBattleAction(unit: Types.UnitView, actionId: string)
		if phase ~= "fighting" or requestId == nil then
			return
		end
		local targetId: string? = nil
		if actionId ~= Skills.GuardId then
			targetId = selectedTargetId
			if targetId == nil then
				toast:ShowError(ErrorCodes.NOT_FOUND)
				return
			end
		end
		forfeitButton:SetLoading(true)
		net:Request(Actions.BattleAction, {
			requestId = requestId,
			unitId = unit.unitId,
			actionId = actionId,
			targetId = targetId,
			turnNumber = currentRound,
		})
	end

	-- Visual do cartao de unidade. O alvo escolhido ganha fundo verde, entao o texto
	-- precisa ficar claro: o texto escuro do painel sumia sobre o verde.
	local function applyCardLook(card: TextButton, labels: { name: TextLabel, sub: TextLabel }, selected: boolean)
		card.BackgroundColor3 = if selected then Colors.PrimaryDark else Colors.Panel
		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Color = if selected then Colors.Primary else Colors.Border
		end
		labels.name.TextColor3 = if selected then Colors.TextOnColor else Colors.TextPrimary
		labels.sub.TextColor3 = if selected then Colors.TextOnColor else Colors.TextMuted
	end

	local function buildUnitCard(parent: Instance, unit: Types.UnitView, side: string, index: number): TextButton
		local species = Species.ById[unit.speciesId]
		local nameText = if species then species.name else unit.speciesId
		local hp = unit.hp
		local maxHp = unit.maxHp
		local fraction = if maxHp > 0 then math.clamp(hp / maxHp, 0, 1) else 0
		local isTarget = side == "enemy" and selectedTargetId == unit.unitId

		local card = Create.new("TextButton", {
			Name = `{side}_{index}`,
			Size = UDim2.new(1, -Spacing.Space.MD, 0, 80),
			BackgroundColor3 = if isTarget then Colors.PrimaryDark else Colors.Panel,
			BorderSizePixel = 0,
			Text = "",
			Parent = parent,
		}, {
			Create.Corner(Spacing.Radius.SM),
			Create.Stroke(if isTarget then Colors.Primary else Colors.Border, Spacing.Stroke.Normal),
		})

		local nameLabel = Create.Label({
			Name = "Name",
			Size = UDim2.new(1, -Spacing.Space.SM, 0, 20),
			Position = UDim2.fromOffset(Spacing.Space.SM, 6),
			BackgroundTransparency = 1,
			Text = nameText,
			Font = Typography.Fonts.Strong,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = Colors.TextPrimary,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})

		local subLabel = Create.Label({
			Name = "Sub",
			Size = UDim2.new(1, -Spacing.Space.SM, 0, 18),
			Position = UDim2.fromOffset(Spacing.Space.SM, 26),
			BackgroundTransparency = 1,
			Text = `Lv {unit.level}`,
			Font = Typography.Fonts.Body,
			TextSize = Typography.Sizes.Caption,
			TextColor3 = Colors.TextMuted,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})

		ProgressBar.new({
			Name = "HP",
			Parent = card,
			Size = UDim2.new(1, -Spacing.Space.SM, 0, 16),
			Position = UDim2.fromOffset(Spacing.Space.SM, 48),
			Value = fraction,
			Label = `{hp} / {maxHp}`,
		})

		applyCardLook(card, { name = nameLabel, sub = subLabel }, isTarget)

		if not unit.alive then
			card.BackgroundTransparency = 0.6
		elseif side == "enemy" then
			enemyCards[unit.unitId] = card
			enemyCardLabels[unit.unitId] = { name = nameLabel, sub = subLabel }
			-- Clicar no inimigo escolhe o alvo das habilidades.
			card.MouseButton1Click:Connect(function()
				selectedTargetId = unit.unitId
				for id, other in enemyCards do
					local chosen = id == unit.unitId
					local otherLabels = enemyCardLabels[id]
					if otherLabels ~= nil then
						applyCardLook(other, otherLabels, chosen)
					end
				end
			end)
		end

		return card
	end

	local function renderSelectPhase()
		phase = "selecting"
		selectFrame.Visible = true
		battleFrame.Visible = false
		resultOverlay.Visible = false

		-- Clear grid.
		for _, child in dinoGrid:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end

		local state = store:GetState()
		local dinos = state and state.dinos or {}

		-- Get the first 9 dinos for selection.
		local list: { Types.DinoRecord } = {}
		for _, dino in dinos do
			table.insert(list, dino)
			if #list >= 9 then
				break
			end
		end

		-- A escolha anterior continua valendo quando a tela se redesenha.
		local chosenBefore: { [string]: boolean } = {}
		for i, dino in playerTeam do
			if selectedUnits[i] and dino then
				chosenBefore[dino.id] = true
			end
		end

		playerTeam = list
		selectedUnits = {}
		for i = 1, #list do
			local dino = list[i]
			local wasChosen = dino ~= nil and chosenBefore[dino.id] == true
			selectedUnits[i] = wasChosen or (next(chosenBefore) == nil and i <= 3)
		end

		for i, dino in list do
			local species = Species.ById[dino.speciesId]
			local name = species and species.name or dino.speciesId

			local card = Create.new("TextButton", {
				Name = dino.id,
				Size = UDim2.fromOffset(140, 120),
				BackgroundColor3 = Colors.Panel,
				BorderSizePixel = 0,
				Text = "",
				LayoutOrder = i,
				Parent = dinoGrid,
			}, {
				Create.Corner(Spacing.Radius.SM),
				Create.Stroke(Colors.Border, Spacing.Stroke.Normal),
			})

			local function updateLook()
				local sel = selectedUnits[i]
				if sel then
					card.BackgroundColor3 = Colors.PrimaryDark
					card:FindFirstChildOfClass("UIStroke").Color = Colors.Primary
				else
					card.BackgroundColor3 = Colors.Panel
					card:FindFirstChildOfClass("UIStroke").Color = Colors.Border
				end
			end

			card.MouseButton1Click:Connect(function()
				selectedUnits[i] = not selectedUnits[i]
				-- Max 3 selected.
				local count = 0
				for _, v in selectedUnits do
					if v then
						count += 1
					end
				end
				if count > 3 then
					selectedUnits[i] = false
					count -= 1
				end
				updateLook()
				selectedCountLabel.Text = `{count} / 3`
			end)

			Create.Label({
				Name = "Name",
				Size = UDim2.new(1, -Spacing.Space.SM, 0, 20),
				Position = UDim2.fromOffset(Spacing.Space.SM, 8),
				BackgroundTransparency = 1,
				Text = name,
				Font = Typography.Fonts.Strong,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = Colors.TextPrimary,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})

			Create.Label({
				Name = "Level",
				Size = UDim2.new(1, -Spacing.Space.SM, 0, 18),
				Position = UDim2.fromOffset(Spacing.Space.SM, 30),
				BackgroundTransparency = 1,
				Text = `Lv {dino.level}`,
				Font = Typography.Fonts.Body,
				TextSize = Typography.Sizes.Caption,
				TextColor3 = Colors.TextMuted,
				TextXAlignment = Enum.TextXAlignment.Left,
				Parent = card,
			})

			updateLook()
		end

		local count = 0
		for _, v in selectedUnits do
			if v then
				count += 1
			end
		end
		selectedCountLabel.Text = `{count} / 3`

		-- Adversario padrao: o primeiro NPC da lista.
		if selectedNpcId == nil and #Npcs.List > 0 then
			selectNpc(Npcs.List[1].id)
		end

		startButton:SetLoading(false)
	end

	local function clearTeamFrames()
		for _, child in playerTeamFrame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for _, child in enemyTeamFrame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		table.clear(enemyCards)
		table.clear(enemyCardLabels)
	end

	-- Desenha o campo: os dois times, o HP de cada um e as habilidades da unidade da vez.
	local function renderBattlePhase(view: Types.BattleView)
		phase = "fighting"
		selectFrame.Visible = false
		battleFrame.Visible = true
		resultOverlay.Visible = false
		startButton:SetLoading(false)
		currentRound = view.round

		clearTeamFrames()
		clearSkillButtons()

		local playerUnits = view.own
		local enemyUnits = view.enemy

		table.clear(unitNames)
		for _, unit in playerUnits do
			local species = Species.ById[unit.speciesId]
			unitNames[unit.unitId] = if species then species.name else unit.speciesId
		end
		for _, unit in enemyUnits do
			local species = Species.ById[unit.speciesId]
			unitNames[unit.unitId] = if species then species.name else unit.speciesId
		end

		for i, unit in playerUnits do
			buildUnitCard(playerTeamFrame, unit, "player", i)
		end
		for i, unit in enemyUnits do
			buildUnitCard(enemyTeamFrame, unit, "enemy", i)
		end
		-- Alvo padrao: o inimigo vivo escolhido pelo jogador. Se ele caiu nesta rodada,
		-- o alvo deixa de valer (o servidor rejeita alvo morto) e a escolha volta para o
		-- primeiro inimigo vivo -- sem isso a batalha trava em INVALID_TARGET.
		local targetAlive = false
		for _, unit in enemyUnits do
			if unit.unitId == selectedTargetId and unit.alive then
				targetAlive = true
				break
			end
		end
		if not targetAlive then
			selectedTargetId = nil
			for _, unit in enemyUnits do
				if unit.alive then
					selectedTargetId = unit.unitId
					break
				end
			end
		end

		-- Habilidades da primeira unidade viva do jogador que ainda nao agiu.
		local activeUnit: Types.UnitView? = nil
		for _, unit in playerUnits do
			if unit.alive and not unit.hasActed then
				activeUnit = unit
				break
			end
		end

		if activeUnit ~= nil then
			for _, skillId in activeUnit.skillIds do
				local skill = Skills.ById[skillId]
				local label = if skill ~= nil then skill.name else skillId
				buildSkillButton(skillId, label, function()
					sendBattleAction(activeUnit :: Types.UnitView, skillId)
				end)
			end
			buildSkillButton(Skills.GuardId, "Guard", function()
				sendBattleAction(activeUnit :: Types.UnitView, Skills.GuardId)
			end)
		end

		turnLabel.Text = `Round {view.round} - your turn`
	end

	-- Uma linha de log por evento do servidor.
	local function describeEvent(event: Types.BattleEvent): string
		local actor = unitNames[event.unitId or ""] or event.unitId or "?"
		local target = unitNames[event.targetId or ""] or event.targetId
		if event.type == "Attack" then
			local effect = if event.effectiveness == "strong"
				then " (super effective)"
				elseif event.effectiveness == "weak" then " (resisted)"
				else ""
			-- Nome da habilidade (o log mostrava o id cru, tipo "pebble_barrage").
			local skillName = "attack"
			if event.skillId ~= nil then
				local skill = Skills.ById[event.skillId]
				skillName = if skill ~= nil then skill.name else event.skillId
			end
			return `{actor} uses {skillName} on {target} for {event.damage or 0} damage{effect}`
		elseif event.type == "Faint" then
			return `{actor} fainted`
		elseif event.type == "Guard" then
			return `{actor} guards`
		elseif event.type == "RoundStarted" then
			return `Round {event.round} begins`
		elseif event.type == "BattleEnded" then
			return `Battle ended`
		end
		return event.type
	end

	local function appendLog(lines: { string })
		for _, line in lines do
			table.insert(eventsLog, line)
		end
		-- Mantem o log curto: as ultimas linhas sao as que importam.
		while #eventsLog > 8 do
			table.remove(eventsLog, 1)
		end
		logLabel.Text = table.concat(eventsLog, "\n")
		-- Rola para a ultima linha: o canvas so cresce depois do layout do quadro.
		task.defer(function()
			local maxY = math.max(0, logFrame.CanvasSize.Y.Offset - logFrame.AbsoluteSize.Y)
			logFrame.CanvasPosition = Vector2.new(0, maxY)
		end)
	end

	local function renderResult(result: Types.BattleResult)
		phase = "ended"
		clearSkillButtons()
		forfeitButton:SetLoading(false)

		local winner = result.winnerSide
		if winner == "A" then
			resultTitle.Text = "Victory!"
			resultTitle.TextColor3 = Colors.ToastSuccess
		elseif winner == "B" then
			resultTitle.Text = "Defeat"
			resultTitle.TextColor3 = Colors.Danger
		else
			resultTitle.Text = "Draw"
		end

		local body = ""
		local rewards = result.rewards
		if rewards.coins > 0 then
			body ..= `+{rewards.coins} Coins\n`
		end
		if rewards.food > 0 then
			body ..= `+{rewards.food} Food\n`
		end
		local xp = 0
		for _, amount in rewards.dinoXp do
			xp += amount
		end
		if xp > 0 then
			body ..= `+{xp} XP\n`
		end
		if body == "" then
			-- Derrota sem inimigo derrotado: nao ha coins, food nem XP para mostrar.
			body = "No rewards this time."
		end
		resultBody.Text = body
		resultOverlay.Visible = true
	end

	-- === Remote listeners ===

	-- O servidor empurra o inicio e os eventos de turno; a view vem sempre junto.
	local battleStartRemoteConnection = deps.BattleStart.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or payload.view == nil then
			return
		end
		requestId = payload.requestId
		battleId = payload.battleId
		renderBattlePhase(payload.view :: Types.BattleView)
		appendLog({ `Battle started` })
	end)

	local battleEventRemoteConnection = deps.BattleEvent.OnClientEvent:Connect(function(payload: any)
		if type(payload) ~= "table" or payload.view == nil then
			return
		end
		if battleId ~= nil and payload.battleId ~= battleId then
			return -- evento de outra batalha
		end
		renderBattlePhase(payload.view :: Types.BattleView)
		local lines: { string } = {}
		for _, event in payload.events or {} do
			table.insert(lines, describeEvent(event :: Types.BattleEvent))
		end
		appendLog(lines)
		-- O servidor manda o desfecho no proprio push quando a rodada fecha por timeout:
		-- nesse caminho nao existe resposta de acao, entao o resultado chega aqui.
		if payload.result ~= nil then
			renderResult(payload.result :: Types.BattleResult)
		end
	end)

	local battleStartConnection = net.Completed:Connect(function(action: string, result: any)
		if action == Actions.StartBattle then
			startButton:SetLoading(false)
			if not result.ok then
				toast:ShowError(result.code)
				return
			end
			if result.data then
				if result.data.battleRequestId ~= nil then
					requestId = result.data.battleRequestId
				end
				if result.data.battleView ~= nil then
					renderBattlePhase(result.data.battleView :: Types.BattleView)
				end
			end
		elseif action == Actions.BattleAction or action == Actions.ForfeitBattle then
			forfeitButton:SetLoading(false)
			if not result.ok then
				toast:ShowError(result.code)
				return
			end
			if result.data then
				if result.data.battleView ~= nil then
					renderBattlePhase(result.data.battleView :: Types.BattleView)
				end
				if result.data.result ~= nil then
					renderResult(result.data.result :: Types.BattleResult)
				end
			end
			if action == Actions.ForfeitBattle then
				deps.Navigation:Close()
			end
		end
	end)

	local storeConnection = store:Subscribe("dinos", function(_key: string)
		-- Os dinossauros podem mudar enquanto a tela esta aberta (hatch, fusao).
		if phase == "selecting" then
			renderSelectPhase()
		end
	end)

	-- === Show / Hide ===

	local function show(_args: any?)
		phase = "selecting"
		battleId = nil
		requestId = nil
		selectedTargetId = nil
		currentRound = 1
		eventsLog = {}
		table.clear(unitNames)
		logLabel.Text = ""
		resultOverlay.Visible = false
		clearSkillButtons()
		clearTeamFrames()
		renderSelectPhase()
		window:Show()
	end

	local function hide()
		phase = "idle"
		window:Hide()
	end

	local function destroy()
		battleStartConnection:Disconnect()
		battleStartRemoteConnection:Disconnect()
		battleEventRemoteConnection:Disconnect()
		storeConnection:Disconnect()
		clearSkillButtons()
		window:Destroy()
	end

	return { Instance = window.Instance, Show = show, Hide = hide, Destroy = destroy } :: BattleScreen
end

return BattleScreen
