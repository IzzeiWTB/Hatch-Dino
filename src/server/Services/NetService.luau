--!strict
-- Liga o ActionRouter aos RemoteEvents. Os servicos registram suas acoes em Init
-- (ActionRouter.Register) e o roteador so comeca a ouvir o cliente depois, em Start.
-- Dono: gameplay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ActionRouter = require(script.Parent.Parent.Net.ActionRouter)
local Remotes = require(script.Parent.Parent.Net.Remotes)
local DataService = require(script.Parent.DataService)

local NetService = {}
NetService.Name = "NetService"

local remotes: { [string]: RemoteEvent } = {}

function NetService.Init()
	remotes = Remotes.Setup(ReplicatedStorage)
end

function NetService.Start()
	ActionRouter.Start({
		remotes = remotes,
		clock = function(): number
			return workspace:GetServerTimeNow()
		end,
		isLoaded = function(player: Player): boolean
			return DataService.Get(player) ~= nil
		end,
		warn = function(message: string)
			warn(message)
		end,
	})
	Players.PlayerRemoving:Connect(ActionRouter.PlayerRemoving)
end

return NetService
