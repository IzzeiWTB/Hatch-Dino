--!strict
-- Aviso persistente de conexao. Se o primeiro estado do servidor nao chegar em TIMEOUT_SECONDS, mostra
-- "nao foi possivel conectar" na tela, para uma falha de servidor nunca parecer um jogo vazio.
-- Nao depende de Store, Net nem Remotes (o servidor pode nem ter criado os remotes), entao e criado
-- antes deles. Resolve() esconde o aviso e registra uma linha de log quando o primeiro estado chega.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent.Parent

local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local Colors = require(UI.Theme.Colors)
local Create = require(UI.Components.Create)
local Spacing = require(UI.Theme.Spacing)
local Typography = require(UI.Theme.Typography)

export type Schedule = (seconds: number, fn: () -> ()) -> () -> ()

export type Props = {
	Parent: Instance,
	-- schedule(segundos, fn) agenda fn e devolve a funcao que cancela. Padrao: task.delay.
	Schedule: Schedule?,
	Log: ((text: string) -> ())?,
	Warn: ((text: string) -> ())?,
}

export type ConnectionNotice = {
	Instance: Frame,
	-- Comeca a contar o prazo. Chame uma vez, o mais cedo possivel.
	Start: (self: ConnectionNotice) -> (),
	-- O primeiro estado chegou: cancela o prazo, esconde o aviso e registra o log. Repetir nao faz nada.
	Resolve: (self: ConnectionNotice) -> (),
	IsVisible: (self: ConnectionNotice) -> boolean,
	Destroy: (self: ConnectionNotice) -> (),
}

local TIMEOUT_SECONDS = 15
local VALID_PROPS = { "Parent", "Schedule", "Log", "Warn" }

local ConnectionNotice = {}

ConnectionNotice.TIMEOUT_SECONDS = TIMEOUT_SECONDS
ConnectionNotice.LOG_READY = "Hatch Dino: client ready"

local function defaultSchedule(seconds: number, fn: () -> ()): () -> ()
	local thread = task.delay(seconds, fn)
	return function()
		pcall(task.cancel, thread)
	end
end

function ConnectionNotice.new(props: Props): ConnectionNotice
	Create.checkProps("ConnectionNotice", props, VALID_PROPS)
	local schedule: Schedule = props.Schedule or defaultSchedule
	local log: (text: string) -> () = props.Log or function(text: string)
		print(text)
	end
	local warnLog: (text: string) -> () = props.Warn or function(text: string)
		warn(text)
	end
	local resolved = false
	local started = false
	local cancel: (() -> ())? = nil

	local root: Frame = Create.new("Frame", {
		Name = "ConnectionNotice",
		Size = UDim2.new(0.9, 0, 0, 84),
		Position = UDim2.new(0.5, 0, 0, Spacing.Space.XL),
		AnchorPoint = Vector2.new(0.5, 0),
		BackgroundColor3 = Colors.ToastError,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = Spacing.Layer.Toast + 5,
		Parent = props.Parent,
	}, {
		Create.new("UISizeConstraint", { MaxSize = Vector2.new(640, 84) }),
		Create.Corner(Spacing.Radius.MD),
		Create.Stroke(Colors.TextShadow, Spacing.Stroke.Normal),
		Create.Label({
			Name = "Text",
			Size = UDim2.new(1, -Spacing.Space.XL, 1, 0),
			Position = UDim2.fromOffset(Spacing.Space.MD, 0),
			Text = Strings.Connection.Failed,
			TextWrapped = true,
			Font = Typography.Fonts.Strong,
			TextSize = Typography.Sizes.Body,
			TextColor3 = Colors.TextOnColor,
		}),
	})

	-- Arvore de UI: raiz, spinner, offline.
	local spinnerRoot: Frame
	local offlineRoot: Frame

	local function buildUI(): ()
		local spinner = Create.new("Frame", {
			Name = "Spinner",
			Size = UDim2.fromOffset(36, 36),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
		}, {
			Create.new("UIListLayout", {
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, 6),
				SortOrder = Enum.SortOrder.LayoutOrder,
				VerticalAlignment = Enum.VerticalAlignment.Center,
			}),
			Create.new("TextLabel", {
				Name = "Dot",
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = Colors.Text,
				BorderSizePixel = 0,
			}),
			Create.new("TextLabel", {
				Name = "Dot",
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = Colors.Text,
				BackgroundTransparency = 0.3,
				BorderSizePixel = 0,
			}),
			Create.new("TextLabel", {
				Name = "Dot",
				Size = UDim2.fromOffset(10, 10),
				BackgroundColor3 = Colors.Text,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
			}),
		})
		spinnerRoot = spinner

		local offline = Create.new("Frame", {
			Name = "Offline",
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.new(0, 0, 0, 0),
			AnchorPoint = Vector2.new(0, 0),
			BackgroundTransparency = 1,
			Visible = false,
		}, {
			Create.Label({
				Name = "Text",
				Size = UDim2.new(1, -Spacing.Space.XL * 2, 1, 0),
				Position = UDim2.fromOffset(Spacing.Space.XL, 0),
				Text = Strings.Connection.Failed,
				TextWrapped = true,
				Font = Typography.Fonts.Strong,
				TextSize = Typography.Sizes.Body,
				TextColor3 = Colors.TextOnColor,
			}),
		})
		offlineRoot = offline

		for _, child in { spinnerRoot, offlineRoot } do
			child.Parent = root
		end
	end

	buildUI()

	local self = {} :: ConnectionNotice
	self.Instance = root

	function self.Start(_)
		if started or resolved then
			return
		end
		started = true
		cancel = schedule(TIMEOUT_SECONDS, function()
			if not resolved then
				spinnerRoot.Visible = false
				offlineRoot.Visible = true
				root.Visible = true
				warnLog(`Hatch Dino: no state from the server after {TIMEOUT_SECONDS}s`)
			end
		end)
	end

	function self.Resolve(_)
		if resolved then
			return
		end
		resolved = true
		local stop = cancel
		if stop then
			stop()
			cancel = nil
		end
		spinnerRoot.Visible = false
		offlineRoot.Visible = false
		root.Visible = false
		log(ConnectionNotice.LOG_READY)
	end

	function self.IsVisible(_)
		return root.Visible
	end

	function self.Destroy(_)
		resolved = true
		local stop = cancel
		if stop then
			stop()
		end
		root:Destroy()
	end

	return self
end

return ConnectionNotice
