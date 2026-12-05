--!strict
-- Tipos internos do motor de batalha. Apenas tipos, sem codigo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

export type Side = Types.BattleSide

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

export type Phase = Types.BattlePhase

-- O que um controlador (humano ou NPC) enxerga. Nunca inclui acoes pendentes nem a semente.
-- Contrato compartilhado: o cliente recebe a mesma view pelos remotes BattleStart/BattleEvent.
export type UnitView = Types.UnitView

export type BattleView = Types.BattleView

export type BattleEvent = Types.BattleEvent

export type Outcome = {
	battleId: string,
	winnerSide: Side,
	rounds: number,
	reason: "Defeat" | "MaxRounds" | "Forfeit",
	units: { Unit },
}

return {}
