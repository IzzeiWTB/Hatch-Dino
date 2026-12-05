--!strict
-- Navegacao entre telas: no maximo uma tela aberta por vez, com pilha curta para o botao Voltar.
-- Logica pura: as telas so precisam ter Show(args) e Hide(). Quem cria as Instances sao as proprias telas.
-- Telas ainda nao registradas (etapas seguintes) fazem Open devolver false, e o chamador avisa o jogador.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Modules.Signal)

export type Screen = {
	Show: (self: any, args: any?) -> (),
	Hide: (self: any) -> (),
}

-- Menus do GDD secao 12. Os titulos exibidos vem de Config/Strings.Screens, com a mesma chave.
local ScreenIds = table.freeze({
	MainMenu = "MainMenu",
	MyIsland = "MyIsland",
	Hatch = "Hatch",
	Inventory = "Inventory",
	DinoDetails = "DinoDetails",
	Food = "Food",
	Upgrades = "Upgrades",
	BattleArena = "BattleArena",
	Rankings = "Rankings",
	Shop = "Shop",
	Settings = "Settings",
	DinoDex = "DinoDex",
	DinoDexDetails = "DinoDexDetails",
	DinoDexRewards = "DinoDexRewards",
	-- Painel de um ninho da ilha, aberto pelo ProximityPrompt (nao e um menu do GDD).
	NestPanel = "NestPanel",
	Fusion = "Fusion",
})

local MAX_HISTORY = 8

local NavigationController = {}
NavigationController.__index = NavigationController
NavigationController.ScreenIds = ScreenIds

export type NavigationController = typeof(setmetatable(
	{} :: {
		_screens: { [string]: Screen },
		_current: string?,
		_history: { string },
		-- Changed(novoId, idAnterior): ids podem ser nil (nenhuma tela aberta).
		Changed: Signal.Signal,
	},
	NavigationController
))

function NavigationController.new(): NavigationController
	return setmetatable({
		_screens = {},
		_current = nil,
		_history = {},
		Changed = Signal.new(),
	}, NavigationController)
end

function NavigationController.Register(self: NavigationController, id: string, screen: Screen)
	self._screens[id] = screen
end

function NavigationController.IsRegistered(self: NavigationController, id: string): boolean
	return self._screens[id] ~= nil
end

function NavigationController.GetCurrent(self: NavigationController): string?
	return self._current
end

function NavigationController._switch(self: NavigationController, id: string?, args: any?)
	local previous = self._current
	if previous then
		self._screens[previous]:Hide()
	end
	self._current = id
	if id then
		self._screens[id]:Show(args)
	end
	self.Changed:Fire(id, previous)
end

-- Abre uma tela, fechando a atual. Devolve false se a tela nao existe.
function NavigationController.Open(self: NavigationController, id: string, args: any?): boolean
	if self._screens[id] == nil then
		return false
	end
	local current = self._current
	if current == id then
		return true
	end
	if current then
		table.insert(self._history, current)
		if #self._history > MAX_HISTORY then
			table.remove(self._history, 1)
		end
	end
	self:_switch(id, args)
	return true
end

-- Fecha a tela atual e limpa o historico.
function NavigationController.Close(self: NavigationController)
	self._history = {}
	if self._current ~= nil then
		self:_switch(nil, nil)
	end
end

-- Alterna: abre se estiver fechada, fecha se ja for a atual.
function NavigationController.Toggle(self: NavigationController, id: string, args: any?): boolean
	if self._current == id then
		self:Close()
		return true
	end
	return self:Open(id, args)
end

-- Volta para a tela anterior; sem historico, fecha tudo.
function NavigationController.Back(self: NavigationController)
	local previous = table.remove(self._history)
	if previous and self._screens[previous] then
		self:_switch(previous, nil)
	else
		self:Close()
	end
end

return NavigationController
