--!strict
-- Recebe GameEvent { kind, payload } do servidor e mostra a tela certa. Hoje so offlineReward tem tela
-- (payload { coins, seconds }); tipos desconhecidos sao ignorados. Todo valor e validado antes de ir para a tela,
-- porque o cliente nunca confia em dados de rede sem checar o formato.

export type Dependencies = {
	GameEvent: any, -- RemoteEvent (OnClientEvent)
	OfflineReward: { Show: (self: any, reward: { coins: number, seconds: number }) -> () },
}

export type GameEventController = {
	Handle: (self: GameEventController, event: any) -> boolean,
	Destroy: (self: GameEventController) -> (),
}

local KIND_OFFLINE_REWARD = "offlineReward"

local GameEventController = {}

local function isFinite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function GameEventController.new(deps: Dependencies): GameEventController
	local self = {} :: GameEventController

	-- Devolve true se o evento levou a uma tela.
	function self.Handle(_, event: any): boolean
		if type(event) ~= "table" or type(event.kind) ~= "string" or type(event.payload) ~= "table" then
			return false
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
		return false
	end

	local connection = deps.GameEvent.OnClientEvent:Connect(function(event: any)
		self:Handle(event)
	end)

	function self.Destroy(_)
		connection:Disconnect()
	end

	return self
end

return GameEventController
