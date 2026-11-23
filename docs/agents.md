---
name: Hatch-Dino Project Memory
description: Central coordination for the Hatch-Dino project — agents, architecture, conventions, and current status.
---

# Hatch-Dino — Project Memory

**Last updated:** 2026-11-23
**Dono (team-lead):** @IzzeiWTB

## Overview

Hatch-Dino is a Roblox dinosaur-hatching sim where players collect eggs, hatch dinosaurs, assign them to nests for passive coin production, and battle NPCs. Built in Luau (strict) with shared config, server services, and client UI layers.

## Architecture Quick-Reference

```
src/
  client/          -- UI em Luau (Fusion), sem logica de jogo
  server/
    Battle/        -- Motor de batalha puro + controladores + recompensas
    Net/           -- ActionRouter (acao unica) + Remotes (RemoteEvents)
    Services/      -- Servicos: DataService, EconomyService, DinoService,
                     IslandService, InventoryService, ProductionService, UpgradesService
  shared/
    Config/        -- Strings, Species, Eggs, Island, Battle, Skills, Economy
    Modules/       -- Stats (formulas), Schema (validacao)
    Types/         -- Contratos compartilhados
docs/
  ARCHITECTURE.md  -- Arquitetura completa (secoes 1-10)
  agents.md        -- Este arquivo (memoria do projeto)
```

### Fluxo de Acao (Cliente -> Servidor)

1. **Cliente** envia `ActionRequest` RemoteEvent com `(action, requestId, payload)`
2. **ActionRouter** valida: rate limit -> requestId unico -> schema -> handler
3. **Handler** executa em fila sequencial por jogador
4. **Servico** (ex: ProductionService) valida dados, modifica estado, retorna codigo
5. **ActionResult** retorna `{ requestId, ok, code, data }` ao cliente

### Regra de Ouro: Client-Predictive, Server-Authoritative

- Cliente antecipa animacoes/feedback visual
- Servidor valida TUDO antes de alterar estado
- Cliente nao confia no resultado ate receber `ActionResult`

## Active Agents

Orchestrated via `.github/agents/*.agent.md`:

| Agent | Trigger | Path |
|-------|---------|------|
| code-reviewer | `/review`, `/ship` | `.github/agents/code-reviewer.agent.md` |
| security-auditor | `/ship` | `.github/agents/security-auditor.agent.md` |
| test-engineer | `/ship` | `.github/agents/test-engineer.agent.md` |
| web-performance-auditor | Not applicable yet | `.github/agents/web-performance-auditor.agent.md` |

**IMPORTANT:** This file is the single source of truth for agent coordination. All slash commands and CI references should point here.

## Current Sprint Status

### Done
- [x] Data model (Types.luau) — DinoRecord, IslandRecord, PlayerData
- [x] Species config — 24 dinossaures, 4 elements, 4 rarities, mutations
- [x] Eggs config — 4 egg types, weighted drops (verified sum = 10000 each)
- [x] Island/Nest system — unlock, assign, unassign, production
- [x] Production engine — rate calculation, pending collection
- [x] Battle engine (pure) — turn order, damage, cooldowns, elemental effectiveness
- [x] NPC controllers + AI — profiles for varied opponent behavior
- [x] Reward computation — XP, coins, food based on outcome
- [x] Seeded RNG everywhere — deterministic battle/merge outcomes
- [x] ActionRouter — per-player sequential queue, rate limiting, request dedup
- [x] Fusion system — merge two same-species dinos
- [x] Inventory + Favorites UI
- [x] Shop (egg purchase)
- [x] Upgrades UI (production + incubator)
- [x] BattleService orchestrator

### In Progress
- [ ] PvP battles (engine ready, needs PvP matchmaking)
- [ ] Save/load (DataStoreAdapter exists, needs testing)
- [ ] Visual polish — dino models, nest animations, VFX
- [ ] Tutorial flow

### Known Issues
- Island overflow: queue with retry implemented (max 60s wait)
- `math.random()` fully removed — all RNG uses `Random.new(seed)` or `Rng` module
- Egg drop sums verified at exactly 10000 per egg
- EconomyService grants are idempotent via unique grantId
- DataStoreAdapter uses deepEqual that handles metatables safely

## Conventions

### Code Style
- Strict typing (`--!strict`)
- `export type` for public types, `type` for internal
- `table.freeze()` on config tables and outputs
- `table.clone()` before mutating shared state
- `String` module macro for type-asserted config access
- Portuguese comments; English variable names
- Tabs for indentation

### File Ownership
- `src/shared/Config/Strings.luau` — all UI strings (String macro)
- `src/shared/Config/Eggs.luau` — egg definitions (gameplay)
- `src/server/Services/` — server services (gameplay)
- `src/client/UI/` — client screens (ui-ux)
- `src/server/Battle/` — pure battle system (gameplay)

### Commit Convention
```
type(scope): message

- type: feat, fix, refactor, chore, docs, test, perf
- scope: services, battle, ui, config, net, shared
```

### GitHub
- Remote: `https://github.com/IzzeiWTB/Hatch-Dino.git`
- Default branch: `main`
- Always update this file when changing architecture decisions or agent setup

## Recent Changes (2026-11-23)

### Audit & Fixes
- Fixed all 4 egg drop tables to sum exactly 10000
- Replaced all `math.random()` with seeded `Random.new()` / `Rng` module
- Created BattleService orchestrator (was missing, Audit HIGH-3)
- Fixed Inventory.luau duplicate VALID_PROPS + added missing `ALL` constant
- Fixed Fusion.luau undeclared `slotAInfo` variable
- Added `Strings.Hud.Upgrades` and `Strings.Upgrades.Loading`
- Consolidated ProductionService.SettleAll and CollectAll into `_collectAll` helper
- Added island overflow queue with retry logic in IslandService
- Created `docs/agents.md` (this file) for project memory

### Before Pushing
- [ ] Run `wally` to sync dependencies if changed
- [ ] Test in Roblox Studio (at least smoke test)
- [ ] Update `docs/agents.md` with any new decisions
