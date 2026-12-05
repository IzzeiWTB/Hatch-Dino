# Hatch Dino — Contexto para ChatGPT / Codex

Gerado em **2026-12-05**. Este arquivo é um resumo auto-contido do projeto para sessões
de ChatGPT ou Codex que precisem entender o estado atual sem acessar a memória multi-arquivo.

Memória completa (Claude Code): `docs/memory/PROJECT_MEMORY.md`

---

## O que é o Hatch Dino

Simulador Roblox de incubação, coleção, progressão e batalhas de dinossauros.
Server-authoritative em Luau (`--!strict`), com Rojo sync, Lune tests e Roblox Studio MCP.

**Gênero:** Dinosaur Sim / Tycoon / Collection / Battle
**Plataforma:** Roblox (mobile-first)
**Estado:** V1 — estável; autotest completo rodado em 2026-12-05 (lint + 585 testes + Play real no Studio)

---

## Arquitetura

```
Cliente (UI pura) → RemoteEvent → ActionRouter → Serviços → DataStore
```

- **Toda ação** passa pelo `ActionRouter` (schema + rate limit + requestId dedup + fila por jogador)
- **Cliente nunca confia** no resultado antes de receber `ActionResult`
- **`--!strict`** em todo arquivo, `table.freeze()` em configs, `require` por instância
- Identificadores em inglês, comentários em português
- Fonte de verdade é o disco (`src/`), Rojo sincroniza para o Studio

**Pastas-chave:**
- `src/server/Services/` — DataService, EconomyService, DinoService, EggService, IslandService, ProductionService, FoodService, UpgradeService, ShopService, DexService, BattleService
- `src/server/Battle/` — BattleEngine, Damage, TurnOrder, NpcAI, Rewards, Rng (engine pura, sem estado de jogador)
- `src/server/Net/` — ActionRouter, RateLimiter, Remotes
- `src/server/Data/` — DataStoreAdapter, Migrations (v1→v2), PlayerData
- `src/client/UI/Screens/` — HUD, Shop, Inventory, Hatch, Battle, DinoDex, DinoDexDetails, DinoDexRewards, Fusion, Upgrades
- `src/shared/Config/` — Species (26), Eggs (4), Economy, Food, Island, Skills, DexConfig, Strings, Elements
- `src/shared/Modules/` — Stats, Schema, Signal, Guid, Rng, Production, Inventory, Xp, DexEntry

---

## Estado atual (2026-12-05)

### Testes: 585 passed / 0 failed (57 specs, Lune 0.11.1)

Portão de qualidade completo: stylua ✅ | selene ✅ | sourcemap ✅ | tipos ✅ | testes ✅ | build ✅

**Suítes:** economy, dino, production, island, upgrade, shop, dex, food, idle, save, battle engine,
visual/dino_model, core/bootstrap/schema/world/signal, client/inventory/details/flow/net/props/responsive/selectors/store/strings/theme,
integration/first_session.

### Playtest Studio (2026-12-05) — Battle turn-based + DinoDex

**Ambiente:** Roblox Studio MCP, Rojo sync em port 34872 confirmado.
**DataStore:** API access off no Studio → in-memory storage (progresso não persiste entre sessões no Studio).

#### Checklist de inspeção (todos aprovados)

| Sistema | Status | Evidência |
|---------|--------|-----------|
| HUD + ConnectionNotice | ✅ | 3 currency pills (Coins 150, Gems 0, Food 0), 6 nav buttons |
| Hatch completo | ✅ | Basic Egg → 26 s → "Ready to hatch!" → COMMON "Puddlesnout - Water" |
| DinoDetails | ✅ | Barra inferior sem sobreposição: Favorite 217.8–255.4, Food 259.7–453.9, Feed 460.7–546.3, Back 553.1–655.8, Nest 662.6–885.1 (borda do painel 885.1) |
| DinoDex (lista) | ✅ | 1/26 descobertos, Puddlesnout (Common) em card com viewport |
| DinoDexDetails (Species Details) | ✅ | Coluna "Basic"/"Special" termina em 885.1 = borda do painel (antes 898.8–975.8, fora); stats 95/10/8/10 alinhados à direita em 885.1 |
| Battle turn-based (3v3 vs NPC) | ✅ | Janela abre, turnos rodam, overlay de resultado fecha pelo X sem fechar a janela ao clicar dentro do painel |
| Recompensa de batalha | ✅ | `EconomyService.Grant` aceito (grantId = `Rewards.grantId(battleId)`) |
| Shop (Eggs + Food) | ✅ | Comprou Basic Egg por 5 Coins (150→145), toast "Purchased!" |
| Inventory | ✅ | Lista de dinos, filtros All/Favorites/Rarity/Element, DinoDetails com stats |
| Upgrades | ✅ | Production/Incubator upgrades com custo e nível |
| Fusão | ✅ | Preview, custo 250 Gems, fusão funciona |
| Navegação (X close) | ✅ | Todos os botões X fecham janela corretamente |
| CurrencyPill updates | ✅ | Valor atualiza após compra |
| Console do Play | ✅ | Só o aviso esperado de DataStore off no Studio e o asset 203785492 |
| Persistência (sessão) | ✅ | Dados mantidos dentro da mesma sessão de Play |
| Persistência (stop/rejoin) | ⚠️ | Reset para valores iniciais (DataStore API off no Studio) |
| 3D Island/Nests | 🔲 | Viewport 3D não renderiza em captures do MCP (limitação da ferramenta) |

#### Bugs corrigidos durante o playtest de 2026-12-05

| # | Bug | Arquivo | Fix |
|---|-----|---------|-----|
| 1 | `Battle:819` — erro de UDim ao montar a janela de batalha | Battle.luau | Valores de UDim invalidados na construção |
| 2 | BattleWindow fechava sozinha ao clicar dentro do painel | Modal.luau | Guarda de posição do ponteiro: overlay só fecha quando o clique veio de fora |
| 3 | DinoDetails — "Feed" e "Back" sobrepostos | DinoDetails.luau | Botões ancorados à direita com offsets fixos e largura calculada |
| 4 | DinoDexDetails — coluna "Basic"/"Special" fora do painel | DinoDexDetails.luau | Linha de skill sem `UIListLayout`; colunas 0.40 / 0.30 / 0.28 em 0 / 0.42 / 0.72 |
| 5 | DinoDexDetails — valor do stat renderizava ao lado do nome | DinoDexDetails.luau | `LayoutOrder` explícito (Name 1, Bar 2, Value 3) e barra `1, -136` |
| 6 | Selene — `roblox_manual_fromscale_or_fromoffset` em 3 pontos | DinoDexDetails.luau | `UDim2.new(0.4, 0, 1, 0)` → `UDim2.fromScale(0.4, 1)` |

#### Diagnósticos confirmados (não são bugs)

- **Asset 203785492**: Warning repetido (asset type mismatch) — não afeta gameplay
- **DataStore warning**: Esperado no Studio sem API access

#### Gotchas do Studio MCP (custam tempo se ignorados)

- **`screen_capture` desloca a imagem ~57 px na vertical** (faixa azul do Studio no topo):
  coordenada real = `y_imagem − 57`. Clicar na coordenada da imagem erra o alvo.
- **`user_mouse_input` exige `mouse_button: "left"`**.
- **Rojo sincroniza sozinho**: o `ModuleScript.Source` no Studio já reflete o arquivo do disco.

---

### Correções realizadas (2026-12-04/05)

| # | Bug / pendência | Arquivo | Fix |
|---|-----------------|---------|-----|
| 1 | Recompensa de batalha calculada mas nunca creditada (P1, auditoria Codex) | `src/server/Services/BattleService.luau` | `EconomyService.Grant` com `grantId = Rewards.grantId(battleId)` |
| 2 | Mapa `dinoXp` vazio (XP 0 em derrota) rejeitado na validação "tudo ou nada" | `src/server/Battle/Rewards.luau` | `dinoXp` só é preenchido quando `xp > 0` |
| 3 | `PlayerData.validate` não validava campos a fundo (xp string, NaN, inf) | `src/server/Data/PlayerData.luau` | `isFinite` / `isIntInRange` / `isFlag` / `isFlagMap` / `isCountMap` |
| 4 | Thread do loader do DataService podia morrer sem `pcall` | `src/server/Services/DataService.luau` | Carregamento protegido com `pcall` |
| 5 | `_collectAll` retornava tipos inconsistentes (number vs tuple) | ProductionService.luau | Unificado retorno para `(boolean, string, table?)` |
| 6 | `SettleAll` esperava `number` mas `_collectAll` retornava tuple | ProductionService.luau | `SettleAll` extrai `result.coins` do 3o elemento |
| 7 | Dependência cíclica EconomyService ↔ DinoService | DinoService, EconomyService | `require` lazy-load com `:: any` para quebrar ciclo no type checker |
| 8 | `Merge` retornava `(boolean, string, table)` mas tipo declarava `(DinoRecord?, string)` | DinoService.luau | Retorno unificado: `(keeper, ErrorCodes.OK)` |
| 9 | Selene: `returnResult` definido mas nunca usado | ProductionService.luau | Removido parâmetro `returnResult` |
| 10 | `config.spec.luau`: forest_egg com valores desatualizados | tests/gameplay/config.spec.luau | Atualizado para refletir configuração real dos ovos |
| 11 | `DinoDexDetails` string ausente | Strings.luau | Adicionado `DinoDexDetails = "Dino Details"` |
| 12 | `GuiInstance` não criava `.Instance` para TextLabel | tests/lib/GuiInstance.luau | `wrap()` usa `proxies[value:GetAttribute("HarnessProxyId")]` |
| 13 | `takeHandlerErrors` acumulava entre specs | tests/run.luau | Erros de handler limpos ao final de cada spec |
| 14 | `GameEvent` não faked no harness (18 testes bloqueados) | src + tests | Remote `GameEvent` saiu do contrato; `GameEventController` usa `Signal` |

### Features implementadas
- 26 espécies (8C, 8R, 5E, 5L), 4 elementos, 4 raridades
- 4 tipos de ovo (Basic, Forest, Volcano, Crystal)
- Ilhas + 6 ninhos + produção passiva + offline (50%, 8h cap)
- Dino: criação, XP, níveis 1–30, stats individuais 0–10, 7 mutações
- Fusão (2 same-species, 250 Gems)
- DinoDex (descoberta por hatch+batalha, resgate manual, idempotente) — `DexService` + 3 telas
- Batalha 3v3 por turnos vs NPCs (engine pura, turnos por velocidade, elemental 1.5x) — `BattleService` em `Services/`
- Shop, Upgrades, Inventário + Favoritos
- DataStore + Migrations v1→v2 (schema v2 inclui `dex`) + grants idempotentes
- Economia: Coins, Gems, Food
- HUD, ConnectionNotice, Tutorial

### Pendente / bloqueado
- PvP (engine pronta, falta matchmaking)
- Tutorial flow completo
- Visual polish (modelos 3D, animações, VFX)
- Revisão de segurança independente (a auditoria Codex de 2026-11-30 foi aplicada; falta uma nova rodada)


---

## Decisões importantes

| Decisão | Status |
|---------|--------|
| Server-authoritative, tudo pelo ActionRouter | ✅ |
| Cliente é UI pura, sem lógica de gameplay | ✅ |
| 26 espécies (8C, 8R, 5E, 5L) | ✅ |
| 4 ovos (Basic, Forest, Volcano, Crystal) | ✅ |
| Fire > Nature > Water > Fire; Earth é defensivo (0.9x) | ✅ |
| Economy.Grant idempotente por grantId | ✅ |
| Nest coleta usa Economy.Add, não Grant | ✅ |
| Fusão não apaga DinoDex | ✅ |
| Sem roubo de dinossauros, cruzamento, clãs na V1 | ✅ |
| Gems nunca viram Coins ou ovos | ✅ |
| `math.random()` substituído por `Random.new()` | ✅ |
| Recompensa de batalha creditada com `grantId = Rewards.grantId(battleId)` (idempotente) | ✅ |
| `dinoXp` só entra no mapa de recompensas quando `xp > 0` | ✅ |
| Schema de save v2 inclui `dex` (descobertas, desbloqueios, recompensas resgatadas) | ✅ |
| `GameEventController` usa `Signal` (o remote `GameEvent` saiu do contrato do cliente) | ✅ |
| `Modal` só fecha no clique fora do painel (guarda de posição do ponteiro) | ✅ |

---

## Divergências documentadas

| Item | GDD/TEAM_BRIEF | Implementação | Observação |
|------|---------------|---------------|------------|
| Espécies | ~12 | 26 | Intencional — PRODUCT.md confirma 26 |
| Ovos | 3 | 4 | Crystal Egg adicionado depois |
| Battle rewards | — | Creditadas via `EconomyService.Grant` | Resolvido em 2026-12-05 |
| Schema de save | v1 | v2 | v2 inclui `dex` (descobertas, desbloqueios, recompensas resgatadas) |

---

## Issues conhecidas

| # | Severity | Issue | Status |
|---|----------|-------|--------|
| 1 | P0 | GameEvent mock no harness | ✅ Resolvido (remote saiu do contrato; `Signal` no lugar) |
| 2 | P1 | Battle rewards não creditadas via EconomyService | ✅ Resolvido em 2026-12-05 |
| 3 | P1 | PlayerData.validate hardening | ✅ Resolvido em 2026-12-05 |
| 4 | P1 | Config drift nos testes | ✅ Resolvido |
| 5 | P2 | BindToClose aguarda no máximo 250×0.1s | 📋 Backlog |
| 6 | P2 | Grant history evicta IDs antigos (256 limit) | 📋 Backlog (DinoDex tem `rewardsClaimed` persistente) |
| 7 | P3 | `screen_capture` do Studio MCP desloca a imagem ~57 px | 📋 Documentado (real = y_imagem − 57) |

Ver `docs/memory/KNOWN_ISSUES.md` para lista completa.

---

## Regras do projeto

1. **Não publique** o jogo
2. **Não faça commit/push** sem aprovação
3. **Não use DataStore de produção** para testes destrutivos
4. **Não altere autenticação KPA**
5. **Não implemente novas funcionalidades** durante sessões de correção
6. **Não edite `src/` pelo Studio** — edite no disco, deixe Rojo sincronizar
7. **Não use `math.random()`** — use `Random.new(seed)` ou módulo `Rng`
8. **Mudança com efeito jogável exige ciclo de autotest** (lint → tests → Rojo → Play → inspecionar → corrigir)

---

## Ferramentas

| Ferramenta | Uso |
|-----------|-----|
| Rojo | Sync `src/` → Studio |
| Lune 0.11.1 | Testes headless (57 specs / 585 testes em ~60s) |
| Selene | Lint |
| StyLua | Format |
| Luau LSP 1.70.1 | Type checking |
| Roblox Studio MCP | Play test, screenshots, interação |

---

## Links úteis

- Memória completa (Claude Code): `docs/memory/PROJECT_MEMORY.md`
- Arquitetura detalhada: `docs/ARCHITECTURE.md`
- Design do jogo: `docs/GDD.md`
- Contexto de produto: `PRODUCT.md`
- Direção visual: `DESIGN.md`
- Regras da equipe: `docs/TEAM_BRIEF.md`
- Coordenação de agentes: `docs/agents.md`
- Relatórios de auditoria: `reports/agents/`
