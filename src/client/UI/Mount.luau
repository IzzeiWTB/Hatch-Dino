--!strict
-- Monta toda a interface jogavel: HUD, telas, popups e controladores, e registra as telas na navegacao.
-- init.client chama isto com as dependencias reais (Remotes, ProximityPromptService); os testes, com falsas.
-- Janelas criadas depois ficam por cima das anteriores, entao o popup de chances e a animacao de abertura
-- vem por ultimo para cobrir as telas que os usam.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UI = script.Parent
local Client = UI.Parent

local Actions = require(ReplicatedStorage.Shared.Constants.Actions)
local GameEventController = require(Client.Controllers.GameEventController)
local NavigationController = require(Client.Controllers.NavigationController)
local Create = require(UI.Components.Create)
local DinoDetails = require(UI.Screens.DinoDetails)
local Hatch = require(UI.Screens.Hatch)
local HatchReveal = require(UI.Screens.HatchReveal)
local Hud = require(UI.Screens.Hud)
local Inventory = require(UI.Screens.Inventory)
local NestPanel = require(UI.Screens.NestPanel)
local OddsPopup = require(UI.Screens.OddsPopup)
local OfflineReward = require(UI.Screens.OfflineReward)
local Shop = require(UI.Screens.Shop)

export type Dependencies = {
	Root: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: NavigationController.NavigationController,
	Toast: any, -- Components/Toast
	GetServerTime: () -> number,
	GameEvent: any, -- RemoteEvent
	-- Agendador da animacao de abertura (padrao: task.delay). Injetavel nos testes.
	Schedule: HatchReveal.Schedule?,
}

export type Mount = {
	Hud: Hud.Hud,
	Reveal: HatchReveal.HatchReveal,
	OfflineReward: OfflineReward.OfflineReward,
}

local VALID_PROPS = {
	"Root",
	"Store",
	"Net",
	"Navigation",
	"Toast",
	"GetServerTime",
	"GameEvent",
	"Schedule",
}

local Mount = {}

function Mount.new(deps: Dependencies): Mount
	Create.checkProps("Mount", deps, VALID_PROPS)
	local root = deps.Root
	local store = deps.Store
	local net = deps.Net
	local navigation = deps.Navigation
	local toast = deps.Toast
	local ScreenIds = NavigationController.ScreenIds

	local hud = Hud.new({
		Parent = root,
		Store = store,
		Navigation = navigation,
		Toast = toast,
		GetServerTime = deps.GetServerTime,
	})

	local inventory = Inventory.new({ Parent = root, Store = store, Navigation = navigation })
	local dinoDetails = DinoDetails.new({ Parent = root, Store = store, Net = net, Navigation = navigation })
	local nestPanel = NestPanel.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		GetServerTime = deps.GetServerTime,
	})
	local odds = OddsPopup.new({ Parent = root })
	local reveal = HatchReveal.new({
		Parent = root,
		Schedule = deps.Schedule,
		OnFastChanged = function(fast: boolean)
			net:Request(Actions.UpdateSettings, { fastHatch = fast })
		end,
		OnViewDino = function(dinoId: string)
			navigation:Open(ScreenIds.DinoDetails, { dinoId = dinoId })
		end,
	})
	local hatch = Hatch.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		Toast = toast,
		Odds = odds,
		Reveal = reveal,
		GetServerTime = deps.GetServerTime,
	})
	local shop =
		Shop.new({ Parent = root, Store = store, Net = net, Navigation = navigation, Toast = toast, Odds = odds })
	navigation:Register(ScreenIds.Inventory, inventory)
	navigation:Register(ScreenIds.DinoDetails, dinoDetails)
	navigation:Register(ScreenIds.NestPanel, nestPanel)
	navigation:Register(ScreenIds.Hatch, hatch)
	navigation:Register(ScreenIds.Shop, shop)

	local offlineReward = OfflineReward.new({ Parent = root })
	GameEventController.new({ GameEvent = deps.GameEvent, OfflineReward = offlineReward, Navigation = navigation })

	return { Hud = hud, Reveal = reveal, OfflineReward = offlineReward }
end

-- Monta a interface e so depois pede o snapshot: o servidor envia o offlineReward logo apos o primeiro
-- snapshot, e o GameEventController precisa estar escutando. Insiste no pedido ate o estado chegar.
function Mount.start(deps: Dependencies): Mount
	local mounted = Mount.new(deps)
	local store = deps.Store
	task.spawn(function()
		while not store:IsReady() do
			store:RequestSnapshot()
			task.wait(store.snapshotInterval())
		end
	end)
	return mounted
end

return Mount
