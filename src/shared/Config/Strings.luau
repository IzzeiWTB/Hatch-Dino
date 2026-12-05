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

	-- Fusao
	SAME_SPECIES_REQUIRED = "Both dinos must be the same species.",
	DINO_IN_NEST_MERGE = "Remove the dino from its nest first.",
	MAX_LEVEL_MERGE = "Both dinos must be below max level to fuse.",
	INSUFFICIENT_GEMS_MERGE = "Not enough Gems for fusion.",

	-- DinoDex
	REWARD_ALREADY_CLAIMED = "You already claimed that reward.",
	REWARD_NOT_UNLOCKED = "This reward isn't available yet.",
	REWARD_REQUIREMENT_NOT_MET = "You haven't met the requirements for this reward.",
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
	DinoDex = "DinoDex",
	DinoDexDetails = "Dino Details",
	DinoDexRewards = "Rewards",
	NestPanel = "Nest",
	Fusion = "Fusion",
} :: { [string]: string }

Strings.Connection = {
	Failed = "Couldn't connect to the game server. Please wait a moment, or leave and rejoin.",
} :: { [string]: string }

Strings.Hud = {
	Inventory = "Inventory",
	Hatch = "Hatch",
	Battle = "Battle",
	Shop = "Shop",
	Upgrades = "Upgrades",
	Dex = "Dex",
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
	Price = "%s Coins",
	Level = "Lv %d",
	PerSecond = "%s Coins/s",
	Favorited = "Starred!",
	Unfavorited = "Unstarred.",
	Favorite = "Star",
	Unfavorite = "Unstar",
	Merge = "Merge",
	Fusion = "Fusion",
	MergeTwoDinos = "Pick 2 dinos of the same species to fuse them.",
	MergeSelected = "%d selected",
	MergePreview = "Fusion preview",
	MergeCost = "Fusion cost",
	MergeResult = "Fusion result",
	FusionReady = "Fuse!",
	SelectDino = "Select",
	MergeNotSameSpecies = "Both must be the same species.",
	MergeOnlyOne = "Pick 2 dinos.",
	MergeMaxLevel = "Both dinos must be under max level.",
	Collection = "Collection",
	CollectionProgress = "%d / %d species",
	CollectionComplete = "Collection complete!",
	Mutation = "Mutation",
	MutationApplied = "Mutation applied!",
	NoMutation = "No mutation",
	SortBy = "Sort by",
	SortName = "Name",
	SortProduction = "Production",
	SortRarity = "Rarity",
	FavoriteFilter = "Favorites",
}

-- Mensagens de Player:Kick quando os dados nao puderem ser carregados ou protegidos.
Strings.Kick = {
	Locked = "Your data is open in another session. Please wait a moment and rejoin.",
	LoadFailed = "We couldn't load your data. Please rejoin in a moment.",
	Refused = "We couldn't open your save safely. Nothing was changed. Please try again later.",
	LostLock = "Your session was closed to protect your data. Please rejoin.",
} :: { [string]: string }

Strings.Elements = {
	Fire = "Fire",
	Water = "Water",
	Nature = "Nature",
	Earth = "Earth",
	None = "Unknown",
} :: { [string]: string }

-- Nomes dos ovos e do alimento. A chave e o id de Config/Eggs e Config/Food.
Strings.EggNames = {
	basic_egg = "Basic Egg",
	forest_egg = "Forest Egg",
	volcano_egg = "Volcano Egg",
	crystal_egg = "Crystal Egg",
} :: { [string]: string }

Strings.FoodNames = {
	basic = "Basic Food",
} :: { [string]: string }

Strings.Hatch = {
	TabIncubator = "Incubator",
	TabBuy = "Buy Eggs",
	Slot = "Slot %d",
	SlotEmpty = "Empty slot. Pick an egg below to incubate it.",
	Ready = "Ready to hatch!",
	HatchesIn = "Hatches in %s",
	HatchButton = "Hatch!",
	Incubate = "Incubate",
	Chances = "Chances",
	ChancesTitle = "%s chances",
	Buy = "Buy",
	StoredTitle = "Your eggs",
	NoStored = "You have no eggs yet. Buy one in the Buy Eggs tab to get started!",
	GoBuy = "Go to Buy Eggs",
	IncubationTime = "Incubation: %s",
	NoSlot = "All incubator slots are busy.",
	Loading = "Loading your eggs...",
	Skip = "Skip",
	FastOn = "Fast: On",
	FastOff = "Fast: Off",
	Tap = "Tap to open!",
	Revealed = "You hatched a %s!",
	Continue = "Awesome!",
	ViewDino = "View dino",
	Failed = "The egg wouldn't open. Please try again.",
} :: { [string]: string }

Strings.Inventory = {
	FilterRarity = "Rarity",
	FilterElement = "Element",
	All = "All",
	SortLevelDesc = "Level: high to low",
	SortLevelAsc = "Level: low to high",
	SortProductionDesc = "Production: high to low",
	SortProductionAsc = "Production: low to high",
	SortRarity = "Rarity",
	SortName = "Name",
	Count = "%d dinos",
	CountFiltered = "%d of %d dinos",
	Empty = "You don't have any dinos yet. Hatch an egg to meet your first one!",
	EmptyFilter = "No dinos match these filters.",
	GoHatch = "Go to Hatch",
	ClearFilters = "Clear filters",
	InNest = "In a nest",
	Details = "Details",
	Selected = "Selected: %s",
	ShowMore = "Show more",
	Loading = "Loading your dinos...",
	Favorites = "Favorites",
} :: { [string]: string }

Strings.DinoDetails = {
	Level = "Level %d",
	Xp = "XP %s / %s",
	MaxLevel = "Max level",
	Production = "Production",
	StatHp = "HP",
	StatAttack = "Attack",
	StatDefense = "Defense",
	StatSpeed = "Speed",
	Stats = "Stats",
	NestStatus = "In %s",
	NoNest = "Not in a nest",
	PlaceInNest = "Place in nest",
	RemoveFromNest = "Remove from nest",
	ChooseNest = "Choose a nest",
	NoFreeNest = "No free nests. Remove a dino from a nest or unlock a new one.",
	NotFound = "This dino isn't here anymore.",
	Loading = "Loading your dino...",
	Back = "Back",
} :: { [string]: string }

Strings.Nest = {
	Title = "Nest %d",
	Empty = "This nest is empty. Pick a dino to place here.",
	NoDinos = "You have no free dinos. Hatch an egg first!",
	Producing = "%s Coins/s",
	Stored = "Stored",
	Full = "Full",
	Collect = "Collect",
	Remove = "Remove",
	Place = "Place",
	Locked = "This nest is locked.",
	Unlock = "Unlock for %s Coins",
	ChooseDino = "Choose a dino",
	Loading = "Loading your nest...",
	NotFound = "That nest isn't available.",
} :: { [string]: string }

Strings.Shop = {
	TabEggs = "Eggs",
	TabFood = "Food",
	Buy = "Buy",
	BuyMany = "Buy x%d",
	FoodBlurb = "Feed your dinos to level them up. Each gives %d XP.",
	EggBlurb = "Hatches in %s.",
	Chances = "Chances",
	Loading = "Loading the shop...",
	Bought = "Purchased!",
}

-- Notificacoes disparadas pelo servidor via GameEvent.
Strings.GameEvents = {
	LevelUp = "Level up! Now Lv %d",
} :: { [string]: string }

Strings.Upgrades = {
	Upgrade = "Upgrade",
	Cost = "%s Coins",
	Maxed = "Maxed",
	MaxedDesc = "Fully upgraded!",
	LevelUp = "Upgraded to Lv %d!",
	Loading = "Loading upgrades...",
	production = "Production",
	incubator = "Incubator",
} :: { [string]: string }

Strings.Dex = {
	Title = "DinoDex",
	Loading = "Loading the DinoDex...",
	Discovered = "%d / %d",
	FilterAll = "All",
	FilterElement = "Element",
	FilterRarity = "Rarity",
	Rewards = "Rewards",
	Claim = "Claim",
	Claimed = "Claimed",
	Locked = "Locked",
	Available = "Available",
	RewardAmount = "%d %s",
	RewardGranted = "Claimed %d %s!",
	UnknownSpecies = "???",
	SpeciesDetails = "Species Details",
	Undiscovered = "This species hasn't been discovered yet.",
	FirstDiscovery = "First discovery!",
	CompleteElement = "All %s species discovered!",
	CompleteRarity = "All %s species discovered!",
	CompleteDex = "DinoDex complete!",
	Skills = "Skills",
	SkillBasic = "Basic",
	SkillSpecial = "Special",
	SkillPower = "Power %d",
	BaseStats = "Base Stats",
	Stats = "Stats",
	HP = "HP",
	ATK = "ATK",
	DEF = "DEF",
	SPD = "SPD",
	HatchedFrom = "Hatched from %s egg",
	EggOrigin = "Found in: %s",
	Element = "Element",
	Rarity = "Rarity",
	Unknown = "???",
}

Strings.OfflineReward = {
	Title = "Welcome back!",
	Away = "You were away for %s",
	Earned = "Your dinos earned",
	Collect = "Collect",
}

-- Texto dos objetos do mundo (ProximityPrompt dos ninhos), lido pelo IslandService.
Strings.World = {
	NestAction = "Open nest",
	NestObject = "Nest",
} :: { [string]: string }

-- Texto para um codigo de ActionResult; cobre codigos do servidor e do cliente.
function Strings.errorText(code: string): string
	return Strings.Errors[code] or Strings.ClientErrors[code] or Strings.FallbackError
end

return Strings
