--!strict
-- Recebe GameEvent { kind, payload } do servidor e mostra a tela certa: offlineReward (payload { coins, seconds })
-- abre a recompensa offline; levelUp (payload { level }) mostra toast de subida de nivel; openNest (payload { nestId })
-- abre o painel do ninho, que o servidor manda so ao dono. Tipos desconhecidos sao ignorados. Todo valor e
-- validado antes de ir para a tela, porque o cliente nunca confia em dados de rede sem checar o formato.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Island = require(ReplicatedStorage.Shared.Config.Island)
local Strings = require(ReplicatedStorage.Shared.Config.Strings)
local NavigationController = require(script.Parent.NavigationController)
local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

export type Dependencies = {
	GameEvent: any, -- RemoteEvent (OnClientEvent)
	Navigation: NavigationController.NavigationController,
	OfflineReward: { Show: (self: any, reward: { coins: number, seconds: number }) -> () },
	Toast: { Show: (self: any, text: string, kind: string?, seconds: number?) -> () },
}

export type GameEventController = {
	GameEvent: Signal.Signal<{ kind: string, payload: any }>,
	Handle: (self: GameEventController, event: any) -> boolean,
	Destroy: (self: GameEventController) -> (),
}

local KIND_OFFLINE_REWARD = "offlineReward"
local KIND_OPEN_NEST = "openNest"
local KIND_LEVEL_UP = "levelUp"

local GameEventController = {}

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function GameEventController.new(deps: Dependencies): GameEventController
	local self = {} :: GameEventController
	self.GameEvent = Signal.new()

	local function dispatch(event: any): boolean
		local handled = self:Handle(event)
		self.GameEvent:Fire(event)
		return handled
	end

	-- Devolve true se o evento levou a uma tela.
	function self.Handle(_, event: any): boolean
		if type(event) ~= "table" or type(event.kind) ~= "string" or type(event.payload) ~= "table" then
			return false
		end
		if event.kind == KIND_LEVEL_UP then
			local level = event.payload.level
			local dinoId = event.payload.dinoId
			if type(level) ~= "number" or level < 1 or level ~= level or type(dinoId) ~= "string" then
				return false
			end
			deps.Toast:Show(
				string.format(Strings.GameEvents.LevelUp, level),
				"success",
				3
			)
			return true
		end
		if event.kind == KIND_OFFLINE_REWARD then
			local coins = event.payload.coins
			local seconds = event.payload.seconds
			-- Sem Coins nao ha o que mostrar (por exemplo, relogio que voltou para tras).
			if not isFinite(coins) or not isFinite(seconds) or coins <= 0 then
				return false
			end
			deps.OfflineReward:Show({ coins = coins, seconds = math.max(0, seconds) })
			return true
		end
		if event.kind == KIND_OPEN_NEST then
			local nestId = event.payload.nestId
			-- Ninho que nao existe na ilha nao abre painel; o painel tambem trata ids ruins sem quebrar.
			if type(nestId) ~= "string" or table.find(Island.NestIds, nestId) == nil then
				return false
			end
			return deps.Navigation:Open(NavigationController.ScreenIds.NestPanel, { nestId = nestId })
		end
		return false
	end

	local connection = deps.GameEvent.OnClientEvent:Connect(function(event: any)
		dispatch(event)
	end)

	function self.Destroy(_)
		connection:Disconnect()
	end

	return self
end

return GameEventController
