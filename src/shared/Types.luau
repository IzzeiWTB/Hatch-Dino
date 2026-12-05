--!strict
-- Tipos compartilhados. Contrato: docs/ARCHITECTURE.md secoes 5 a 7. Dono: team-lead.

export type Currency = "coins" | "gems" | "food"
export type Rarity = "Common" | "Rare" | "Epic" | "Legendary"
export type Element = "Fire" | "Water" | "Nature" | "Earth"

export type FoodItem = { id: string, xp: number, foodCost: number, coinPrice: number }

export type Individual = { hp: number, attack: number, defense: number, speed: number }

export type DinoRecord = {
	id: string,
	speciesId: string,
	nickname: string?,
	level: number,
	xp: number,
	individual: Individual,
	mutationId: string?,
	skillIds: { string },
	nestId: string?,
	obtainedAt: number,
	favorite: boolean,
}

export type EggState = "stored" | "incubating"

export type EggRecord = {
	id: string,
	eggTypeId: string,
	state: EggState,
	incubatorSlot: number?,
	startedAt: number?,
	hatchAt: number?,
}

export type NestRecord = {
	dinoId: string?,
	lastCollectedAt: number,
	unlocked: boolean,
}

export type IslandData = {
	tier: number,
	expansions: { [string]: boolean },
	decorations: { [string]: boolean },
	nests: { [string]: NestRecord },
	incubatorSlots: number,
}

export type TutorialData = { step: number, completed: boolean, rewarded: { [string]: boolean } }

export type StatsData = {
	lifetimeCoins: number,
	eggsHatched: number,
	battlesPlayed: number,
	battlesWon: number,
	battleScore: number,
	seasonBest: { [string]: number },
}

export type SettingsData = { musicVolume: number, sfxVolume: number, fastHatch: boolean }

export type MetaData = { createdAt: number, lastSavedAt: number, lastSeenAt: number }

export type PlayerData = {
	schemaVersion: number,
	wallet: { coins: number, gems: number, food: number },
	dinos: { [string]: DinoRecord },
	eggs: { [string]: EggRecord },
	team: { string },
	island: IslandData,
	upgrades: { [string]: number },
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string } },
	tutorial: TutorialData,
	stats: StatsData,
	settings: SettingsData,
	grants: { string },
	dex: DexData,
	meta: MetaData,
}

-- Enviado ao cliente: PlayerData sem grants e meta.
export type PublicState = {
	wallet: { coins: number, gems: number, food: number },
	dinos: { [string]: DinoRecord },
	eggs: { [string]: EggRecord },
	team: { string },
	island: IslandData,
	upgrades: { [string]: number },
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string } },
	tutorial: TutorialData,
	stats: StatsData,
	settings: SettingsData,
	dex: DexState,
}

export type DexData = {
	discovered: { [string]: boolean },
	unlocked: { [string]: boolean },
	rewardsClaimed: { [string]: boolean },
}

export type DexProgress = {
	total: number,
	discovered: number,
	byElement: { [string]: number },
	byRarity: { [string]: number },
}

export type DexReward = {
	id: string,
	kind: string,
	amount: number,
	requirement: string,
}

export type DexEntryView = {
	speciesId: string,
	discovered: boolean,
	unlocked: boolean,
	claimed: boolean,
}

export type DexState = {
	discovered: { [string]: boolean },
	unlocked: { [string]: boolean },
	rewardsClaimed: { [string]: boolean },
}

export type RewardDefinition = {
	requirement: string,
	kind: string,
	amount: number,
}

export type Rewards = {
	coins: number?,
	gems: number?,
	food: number?,
	dinoXp: { [string]: number }?,
}

export type ActionResult = { requestId: string, ok: boolean, code: string, data: { [string]: any }? }

export type DerivedStats = { hp: number, attack: number, defense: number, speed: number }

export type BattleResult = {
	battleId: string,
	winnerSide: "A" | "B",
	participantDinoIds: { string },
	defeatedEnemies: { { speciesId: string, level: number } },
	rewards: { coins: number, food: number, dinoXp: { [string]: number } },
}

-- Contrato da batalha visto pelo cliente: o servidor monta a view e a empurra pelos remotes
-- BattleStart/BattleEvent. Cliente e servidor leem os mesmos tipos.

export type BattleSide = "A" | "B"

export type BattlePhase = "AWAITING_INPUT" | "RESOLVING" | "ENDED"

export type UnitView = {
	unitId: string,
	side: BattleSide,
	dinoId: string?,
	speciesId: string,
	level: number,
	element: Element,
	hp: number,
	maxHp: number,
	alive: boolean,
	attack: number,
	defense: number,
	speed: number,
	skillIds: { string },
	cooldowns: { [string]: number },
	guarding: boolean,
	hasActed: boolean,
}

export type BattleView = {
	battleId: string,
	phase: BattlePhase,
	round: number,
	side: BattleSide,
	own: { UnitView },
	enemy: { UnitView },
}

export type BattleEvent = {
	id: number,
	type: "RoundStarted" | "Guard" | "Attack" | "Faint" | "BattleEnded",
	round: number,
	unitId: string?,
	targetId: string?,
	skillId: string?,
	damage: number?,
	effectiveness: ("strong" | "weak" | "neutral")?,
	targetHp: number?,
	winnerSide: BattleSide?,
	reason: ("Defeat" | "MaxRounds" | "Forfeit")?,
}

return {}
