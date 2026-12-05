# Hatch Dino — Current State

**Last updated:** 2026-12-05
**Branch:** master
**Lune:** 0.11.1 | **Rojo:** configured (port 34872) | **LSP:** configured

## Test Suite Status

| Spec group | Passed | Failed | Notes |
|-----------|--------|--------|-------|
| Full suite (57 specs) | 585 | 0 | All green ✅ (`./scripts/check.sh` → RESULTADO: OK) |
| battle/ | — | 0 | engine/npc/species all pass |
| client/ | — | 0 | All pass |
| core/ | — | 0 | All pass |
| gameplay/ | — | 0 | All pass |
| integration/ | — | 0 | All pass |
| services | 32 | 0 | |
| dino | 14 | 0 | |
| production | 21 | 0 | |
| island | 25 | 0 | |
| upgrade | 6 | 0 | |
| shop | 8 | 0 | |
| dex | 20 | 0 | |
| battle | — | 0 | |
| food | 6 | 0 | |
| idle | 6 | 0 | |
| save | 8 | 0 | |
| net | — | 0 | |
| visual/dino_model | 9 | 0 | |

Portão completo em 2026-12-05: stylua ✅ | selene ✅ | sourcemap ✅ | tipos ✅ | testes ✅ | build ✅

## Playtest Status (2026-12-05 — Studio MCP, sessão real)

| Sistema | Status | Evidência |
|---------|--------|-----------|
| Hatch completo (incubar → eclosar) | ✅ | Basic Egg → 26 s → "Ready to hatch!" → COMMON "Puddlesnout - Water" |
| DinoDetails (barra inferior) | ✅ | Favorite 217.8→255.4, Food 259.7→453.9, Feed 460.7→546.3, Back 553.1→655.8, Nest 662.6→885.1 — sem sobreposição, tudo dentro do painel (right 885.1) |
| DinoDex (lista) | ✅ | 1/26 descobertos, Puddlesnout (Common) em card com viewport |
| DinoDexDetails (Species Details) | ✅ | Coluna Kind ("Basic"/"Special") termina em 885.1 = borda do painel (antes 898.8→975.8, fora do painel); valores de stat (95/10/8/10) alinhados à direita em 885.1 |
| Battle turn-based (3v3 vs NPC) | ✅ | Janela abre, turnos rodam, overlay de resultado fecha pelo X |
| Recompensa de batalha creditada | ✅ | `EconomyService.Grant` aceito na battle (grantId = `Rewards.grantId(battleId)`) |
| HUD + ConnectionNotice | ✅ | 3 currency pills (Coins 150, Gems 0, Food 0), 6 nav buttons |
| Shop (Eggs + Food) | ✅ | Basic Egg 5 Coins (150→145), toast "Purchased!" |
| Inventory | ✅ | Lista, filtros All/Favorites/Rarity/Element, DinoDetails com stats |
| Hatch (Incubator + Buy) | ✅ | 4 egg types, incubator slots, stored eggs |
| Upgrades | ✅ | Production/Incubator upgrades com custo e nível |
| Fusão | ✅ | Preview, custo 250 Gems, fusão funciona |
| Navegação (X close) | ✅ | Todos fecham corretamente |
| Console do Play | ✅ | Só o aviso esperado de DataStore off no Studio + asset 203785492 (já documentado) |
| Persistência (sessão) | ✅ | Dados mantidos dentro da sessão de Play |
| Persistência (stop/rejoin) | ⚠️ | Reset para valores iniciais (DataStore API off no Studio) |

## Implemented Features

- [x] Server-authoritative architecture (ActionRouter, per-player queue)
- [x] 26 species, 4 elements, 4 rarities
- [x] 4 egg types with weighted drops
- [x] Island system with 6 nest slots
- [x] Nest passive production + offline accumulation (50% rate, 8h cap)
- [x] Dino creation, XP, levels (1–30), individual stats (0–10)
- [x] Feeding system (Food → XP)
- [x] Fusion (2 same-species → 1 with enhanced individual stats)
- [x] DinoDex (discovery by hatch + battle, manual reward redemption) — `DexService` + telas `DinoDex`, `DinoDexDetails`, `DinoDexRewards`
- [x] Battle engine (3v3 turn-based, elemental effectiveness) — `BattleService` reescrito por turnos e movido para `src/server/Services/`
- [x] NPC AI with profiles
- [x] Seeded RNG everywhere (no `math.random()`)
- [x] DataStore persistence with migrations (v1 → v2, agora inclui `dex`)
- [x] Economy (Coins, Gems, Food) with idempotent grants
- [x] Shop (egg purchase)
- [x] Upgrades (production + incubator)
- [x] Inventory + Favorites UI
- [x] Connection notice (offline/reconnect)
- [x] Responsive inventory bar
- [x] Fusion mode UI
- [x] HUD

## Pending / In Progress

- [ ] PvP battles (engine ready, needs matchmaking)
- [ ] Tutorial flow completo
- [ ] Visual polish — 3D dino models, nest animations, VFX
- [ ] Revisão de segurança Codex (Fase 4 revisada em 2026-12-05; auditoria independente nova ainda não feita)

## Blockers

Nenhum bloqueador de teste. Os dois achados P1 da auditoria de 2026-11-30 foram fechados em
2026-12-05 (recompensa de batalha creditada + `PlayerData.validate` endurecido).

## Playtest Fixes Applied (2026-12-05)

| # | Bug | Fix |
|---|-----|-----|
| 1 | `Battle:819` — erro de UDim ao montar a janela de batalha | Valores de UDim invalidados na construção da janela |
| 2 | BattleWindow fechava sozinha ao clicar dentro do painel | `Modal.luau`: guarda de posição do ponteiro — overlay só fecha quando o clique veio de fora do painel |
| 3 | Barra inferior do DinoDetails: "Feed" e "Back" sobrepostos | Botões ancorados à direita com offsets fixos e largura calculada (medido em Play: sem sobreposição) |
| 4 | DinoDexDetails: coluna "Basic"/"Special" fora do painel (898.8→975.8 vs. borda 885.1) | Linha de skill sem `UIListLayout`; colunas proporcionais (0.40 / 0.30 / 0.28) ancoradas em 0 / 0.42 / 0.72 |
| 5 | DinoDexDetails: valor do stat renderizava ao lado do nome | `LayoutOrder` explícito (Name 1, Bar 2, Value 3) e largura da barra `1, -136` para fechar a linha exatamente em W |
| 6 | Selene: `roblox_manual_fromscale_or_fromoffset` em 3 pontos | `UDim2.new(0.4, 0, 1, 0)` → `UDim2.fromScale(0.4, 1)` |

## Gotchas registradas (Studio MCP / Rojo)

- **`screen_capture` do Studio MCP desloca a imagem ~57 px na vertical**: a faixa azul do Studio
  ocupa o topo. Coordenada real = `y_imagem − 57`. Cliques em `user_mouse_input` usam
  coordenada real e precisam de `mouse_button: "left"`.
- **Rojo sincroniza sozinho**: após editar no disco, o `ModuleScript.Source` no Studio já
  reflete o arquivo novo (verificado comparando fonte do Studio × arquivo do disco).
- **`string.find` trata `+`, `-` e `.` como operadores de padrão**: buscas como
  `"260 + 120 + 16"` retornam falso negativo. Use `string.find(s, "260", 1, true)`.
- **`%"` não é escape válido em Luau** — usar aspas simples nas strings passadas ao
  `execute_luau` (`'Name = "Bar"'`) para evitar "Failed to parse command code".
