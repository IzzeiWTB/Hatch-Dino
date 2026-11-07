--!strict
-- Todo texto exibido ao jogador. A interface esta em ingles (GDD); identificadores ficam em ingles.
-- Para traduzir, basta trocar este modulo. Dono: ui-ux.

local Strings = {}

-- Um texto para cada codigo de Constants/ErrorCodes. O teste tests/client/strings.spec.luau garante a cobertura.
Strings.Errors = {
	OK = "Done!",

	INVALID_ACTION = "That action isn't available.",
	INVALID_PAYLOAD = "Something was wrong with that request.",
	RATE_LIMITED = "Slow down a little!",
	DUPLICATE_REQUEST = "That request was already sent.",
	NOT_LOADED = "Your data is still loading. Try again in a moment.",
	INTERNAL_ERROR = "Something went wrong on our side. Please try again.",

	NOT_FOUND = "We couldn't find that.",
	NOT_OWNED = "You don't own that.",
	NOT_FOR_SALE = "That isn't for sale.",

	INSUFFICIENT_COINS = "Not enough Coins.",
	INSUFFICIENT_GEMS = "Not enough Gems.",
	INSUFFICIENT_FOOD = "Not enough Food.",
	ALREADY_OWNED = "You already own that.",
	INVENTORY_FULL = "Your inventory is full.",

	INCUBATOR_FULL = "All incubator slots are busy.",
	EGG_NOT_READY = "This egg isn't ready to hatch yet.",
	EGG_BUSY = "This egg is already incubating.",

	NEST_LOCKED = "This nest is still locked.",
	NEST_OCCUPIED = "A dino is already in this nest.",
	NEST_EMPTY = "This nest is empty.",
	DINO_IN_NEST = "That dino is already in a nest.",
	NOTHING_TO_COLLECT = "Nothing to collect yet.",
	PREREQUISITE_MISSING = "You need to unlock something else first.",

	MAX_LEVEL = "This dino is already at max level.",
	UPGRADE_MAXED = "This upgrade is maxed out.",

	TEAM_INVALID = "Your team isn't valid. Pick up to 3 dinos.",
	IN_BATTLE = "You can't do that during a battle.",
	NOT_IN_BATTLE = "You're not in a battle.",
	NOT_YOUR_TURN = "Wait for your turn.",
	INVALID_TURN = "That turn has already passed.",
	INVALID_TARGET = "Pick a valid target.",
	INVALID_SKILL = "That move can't be used.",
	BATTLE_OVER = "The battle is over.",

	TUTORIAL_STEP_INVALID = "That tutorial step isn't available.",
} :: { [string]: string }

-- Codigos gerados no proprio cliente (Core/Net). Nunca vem do servidor.
Strings.ClientErrors = {
	CLIENT_TIMEOUT = "The server took too long to answer. Please try again.",
	CLIENT_SEND_FAILED = "Couldn't reach the server. Please try again.",
} :: { [string]: string }

Strings.FallbackError = "Something went wrong. Please try again."

Strings.Currency = {
	coins = "Coins",
	gems = "Gems",
	food = "Food",
} :: { [string]: string }

Strings.Rarity = {
	Common = "Common",
	Rare = "Rare",
	Epic = "Epic",
	Legendary = "Legendary",
} :: { [string]: string }

-- Titulos dos menus listados no GDD secao 12. As chaves sao os ids de NavigationController.ScreenIds.
Strings.Screens = {
	MainMenu = "Main Menu",
	MyIsland = "My Island",
	Hatch = "Hatch",
	Inventory = "Inventory",
	DinoDetails = "Dino Details",
	Food = "Food",
	Upgrades = "Upgrades",
	BattleArena = "Battle Arena",
	Rankings = "Rankings",
	Shop = "Shop",
	Settings = "Settings",
} :: { [string]: string }

Strings.Hud = {
	Inventory = "Inventory",
	Hatch = "Hatch",
	Battle = "Battle",
	Shop = "Shop",
	ComingSoon = "%s is coming soon!",
	ConnectionLost = "Reconnecting to the server...",
}

Strings.Common = {
	Close = "Close",
	Back = "Back",
	Loading = "...",
	Retry = "Retry",
	Confirm = "Confirm",
	Cancel = "Cancel",
}

-- Mensagens de Player:Kick quando os dados nao puderem ser carregados ou protegidos.
Strings.Kick = {
	Locked = "Your data is open in another session. Please wait a moment and rejoin.",
	LoadFailed = "We couldn't load your data. Please rejoin in a moment.",
	Refused = "Your data was created by a newer version of the game. Please try again later.",
	LostLock = "Your session was closed to protect your data. Please rejoin.",
} :: { [string]: string }

-- Texto para um codigo de ActionResult; cobre codigos do servidor e do cliente.
function Strings.errorText(code: string): string
	return Strings.Errors[code] or Strings.ClientErrors[code] or Strings.FallbackError
end

return Strings
