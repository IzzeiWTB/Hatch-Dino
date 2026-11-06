--!strict
-- Tipos internos do motor de batalha. Apenas tipos, sem codigo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Side = "A" | "B"

-- Copia somente leitura de um dinossauro (ou unidade de NPC) que entra na batalha.
export type UnitInput = {
	dinoId: string?,
	speciesId: string,
	level: number,
	individual: Types.Individual,
	mutationId: string?,
	skillIds: { string },
}

export type Action = {
	unitId: string,
	actionId: string, -- id de habilidade ou "guard"
	targetId: string?,
	turnNumber: number,
}

export type Unit = {
	unitId: string,
	side: Side,
	dinoId: string?,
	speciesId: string,
	level: number,
	element: Types.Element,
	stats: Types.DerivedStats, -- congelado: nunca muda durante a batalha
	skillIds: { string },
	hp: number,
	alive: boolean,
	cooldowns: { [string]: number },
	guarding: boolean,
}

export type Phase = "AWAITING_INPUT" | "RESOLVING" | "ENDED"

-- O que um controlador (humano ou NPC) enxerga. Nunca inclui acoes pendentes nem a semente.
export type UnitView = {
	unitId: string,
	side: Side,
	speciesId: string,
	level: number,
	element: Types.Element,
	hp: number,
	maxHp: number,
	alive: boolean,
	attack: number,
	defense: number,
	speed: number,
	skillIds: { string },
	cooldowns: { [string]: number },
	guarding: boolean,
	hasActed: boolean, -- so e confiavel para o proprio lado
}

export type BattleView = {
	battleId: string,
	phase: Phase,
	round: number,
	side: Side,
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
	winnerSide: Side?,
	reason: ("Defeat" | "MaxRounds" | "Forfeit")?,
}

export type Outcome = {
	battleId: string,
	winnerSide: Side,
	rounds: number,
	reason: "Defeat" | "MaxRounds" | "Forfeit",
	units: { Unit },
}

return {}
