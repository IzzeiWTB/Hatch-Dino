--!strict
-- Nomes das acoes aceitas pelo ActionRouter. Contrato: docs/ARCHITECTURE.md secao 7.

return table.freeze({
	RequestSnapshot = "RequestSnapshot",
	BuyItem = "BuyItem",
	StartIncubation = "StartIncubation",
	HatchEgg = "HatchEgg",
	AssignNest = "AssignNest",
	UnassignNest = "UnassignNest",
	UnlockNest = "UnlockNest",
	CollectNest = "CollectNest",
	CollectAll = "CollectAll",
	FeedDino = "FeedDino",
	BuyUpgrade = "BuyUpgrade",
	SetTeam = "SetTeam",
	StartBattle = "StartBattle",
	BattleAction = "BattleAction",
	ForfeitBattle = "ForfeitBattle",
	AdvanceTutorial = "AdvanceTutorial",
	UpdateSettings = "UpdateSettings",

	-- Dinossauros
	FavoriteDino = "FavoriteDino",
	MergeDinos = "MergeDinos",

	-- DinoDex
	GetDexState = "GetDexState",
	ClaimDexReward = "ClaimDexReward",
})
