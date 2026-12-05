--!strict
-- Ponto de entrada do cliente: monta a interface e liga Net, Store e navegacao.
-- O cliente apenas exibe estado vindo do servidor e envia intencoes (docs/ARCHITECTURE.md secao 7).
-- Protecao idempotente: se HatchDinoUI ja existir no PlayerGui, limpa e recria uma unica vez.
-- Isso evita duplicacao de HUD, NavBar (com o botao Dex) e conexoes de rede apos respawn ou sync Rojo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Actions = require(Shared.Constants.Actions)
local RemoteNames = require(Shared.Constants.RemoteNames)

local Net = require(script.Core.Net)
local Responsive = require(script.Core.Responsive)
local Store = require(script.Core.Store)
local NavigationController = require(script.Controllers.NavigationController)
local Create = require(script.UI.Components.Create)
local Toast = require(script.UI.Components.Toast)
local ConnectionNotice = require(script.UI.Screens.ConnectionNotice)
local Mount = require(script.UI.Mount)

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Idempotency: se HatchDinoUI ja existe, remove antes de recriar.
-- Isso garante uma unica instancia da interface por jogador.
local existing = playerGui:FindFirstChild("HatchDinoUI")
if existing then
	existing:Destroy()
end

-- Raiz da interface: ScreenGui > Frame (UIScale) cobrindo a tela inteira.
local screenGui = Create.new("ScreenGui", {
	Name = "HatchDinoUI",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 10,
	Parent = playerGui,
})
local uiScale = Create.new("UIScale", { Scale = 1 })
local root = Create.new("Frame", {
	Name = "Root",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	Parent = screenGui,
}, { uiScale })

Responsive.bind(screenGui, root, uiScale, function()
	return UserInputService.TouchEnabled
end)

-- Aviso de conexao antes de esperar qualquer coisa do servidor: se os remotes ou o primeiro estado nao
-- chegarem em ConnectionNotice.TIMEOUT_SECONDS, o jogador ve que o servidor nao respondeu.
local notice = ConnectionNotice.new({ Parent = root })
notice:Start()

-- O servidor cria a pasta de remotes na inicializacao.
local remotes = ReplicatedStorage:WaitForChild(RemoteNames.Folder)
local function remote(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

local net = Net.new({
	actionRequest = remote(RemoteNames.ActionRequest),
	actionResult = remote(RemoteNames.ActionResult),
})

local store = Store.new({
	requestSnapshot = function()
		net:Request(Actions.RequestSnapshot, {})
	end,
})
store:Attach(remote(RemoteNames.StateSnapshot), remote(RemoteNames.StatePatch))
store.Ready:Connect(function()
	notice:Resolve()
end)

local navigation = NavigationController.new()
local toast = Toast.new(root)

-- Falhas de qualquer acao viram um aviso, exceto o pedido de snapshot, que o Store repete sozinho.
net.Completed:Connect(function(action: string, result: Net.Result)
	if not result.ok and action ~= Actions.RequestSnapshot then
		toast:ShowError(result.code)
	end
end)

Mount.start({
	Root = root,
	Store = store,
	Net = net,
	Navigation = navigation,
	Toast = toast,
	GetServerTime = function()
		return workspace:GetServerTimeNow()
	end,
	GameEvent = remote(RemoteNames.GameEvent),
	BattleStart = remote(RemoteNames.BattleStart),
	BattleEvent = remote(RemoteNames.BattleEvent),
})

return true
