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
local Battle = require(UI.Screens.Battle)
local DinoDetails = require(UI.Screens.DinoDetails)
local DinoDex = require(UI.Screens.DinoDex)
local DinoDexDetails = require(UI.Screens.DinoDexDetails)
local DinoDexRewards = require(UI.Screens.DinoDexRewards)
local Fusion = require(UI.Screens.Fusion)
local Hatch = require(UI.Screens.Hatch)
local HatchReveal = require(UI.Screens.HatchReveal)
local Hud = require(UI.Screens.Hud)
local Inventory = require(UI.Screens.Inventory)
local NestPanel = require(UI.Screens.NestPanel)
local OddsPopup = require(UI.Screens.OddsPopup)
local OfflineReward = require(UI.Screens.OfflineReward)
local Shop = require(UI.Screens.Shop)
local Upgrades = require(UI.Screens.Upgrades)

export type Dependencies = {
	Root: Instance,
	Store: any, -- Core/Store
	Net: any, -- Core/Net
	Navigation: NavigationController.NavigationController,
	Toast: any, -- Components/Toast
	GetServerTime: () -> number,
	GameEvent: any, -- RemoteEvent
	-- Remotes da batalha: o servidor empurra o inicio e os eventos de turno.
	BattleStart: any,
	BattleEvent: any,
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
	"BattleStart",
	"BattleEvent",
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

	local offlineReward = OfflineReward.new({ Parent = root })
	local gameEventController = GameEventController.new({
		GameEvent = deps.GameEvent,
		OfflineReward = offlineReward,
		Navigation = navigation,
		Toast = toast,
	})

	local inventory =
		Inventory.new({ Parent = root, Store = store, Navigation = navigation, GameEvent = gameEventController })

	local dinoDetails = DinoDetails.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		GameEvent = gameEventController,
	})
	local fusion = Fusion.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		GameEvent = gameEventController,
	})
	local nestPanel = NestPanel.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		GetServerTime = deps.GetServerTime,
		GameEvent = gameEventController,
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
	local upgrades = Upgrades.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		Toast = toast,
		GameEvent = gameEventController,
	})
	local battle = Battle.new({
		Parent = root,
		Store = store,
		Net = net,
		Navigation = navigation,
		Toast = toast,
		GetServerTime = deps.GetServerTime,
		BattleStart = deps.BattleStart,
		BattleEvent = deps.BattleEvent,
	})
	local dinoDex = DinoDex.new({ Parent = root, Store = store, Net = net, Navigation = navigation, Toast = toast })
	local dinoDexDetails =
		DinoDexDetails.new({ Parent = root, Store = store, Net = net, Navigation = navigation, Toast = toast })
	local dinoDexRewards =
		DinoDexRewards.new({ Parent = root, Store = store, Net = net, Navigation = navigation, Toast = toast })
	navigation:Register(ScreenIds.Inventory, inventory)
	navigation:Register(ScreenIds.DinoDetails, dinoDetails)
	navigation:Register(ScreenIds.Fusion, fusion)
	navigation:Register(ScreenIds.NestPanel, nestPanel)
	navigation:Register(ScreenIds.Hatch, hatch)
	navigation:Register(ScreenIds.Shop, shop)
	navigation:Register(ScreenIds.Upgrades, upgrades)
	navigation:Register(ScreenIds.BattleArena, battle)
	navigation:Register(ScreenIds.DinoDex, dinoDex)
	navigation:Register(ScreenIds.DinoDexDetails, dinoDexDetails)
	navigation:Register(ScreenIds.DinoDexRewards, dinoDexRewards)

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
