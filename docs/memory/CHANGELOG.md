# Hatch Dino — Changelog

Registro de mudanças importantes. Para cada entrada: data, agente, o que mudou, por quê.

## 2026-12-05

- **Battle turn-based** — `BattleService.luau` reescrito (276 → 415 linhas) e movido de
  `src/server/Battle/` para `src/server/Services/`. Tela nova `src/client/UI/Screens/Battle.luau`,
  remote novo `BattleStart` (`src/shared/Constants/RemoteNames.luau`).
- **Recompensa de batalha creditada** (achado P1 #11 da auditoria) — `BattleService` chama
  `EconomyService.Grant` com `grantId = Rewards.grantId(battleId)`. Em `Rewards.compute`, o mapa
  `dinoXp` só é preenchido quando `xp > 0`: uma derrota sem inimigo derrotado gerava XP 0 e o
  mapa vazio era rejeitado na validação "tudo ou nada" da concessão.
- **PlayerData.validate endurecido** (achado P1 #10 da auditoria) — helpers `isFinite`,
  `isIntInRange`, `isFlag`, `isFlagMap`, `isCountMap`; validação campo a campo; loader do
  `DataService` protegido com `pcall` para a thread não morrer.
- **Schema de dados v2** — `PlayerData.SCHEMA_VERSION` 1 → 2; `dex = { discovered, unlocked,
  rewardsClaimed }` entra no save e nas `PUBLIC_KEYS`.
- **DinoDex completo** — `DexService.luau` (servidor), `src/shared/Config/DexConfig.luau`,
  `src/shared/Modules/DexEntry.luau`, telas `DinoDex.luau`, `DinoDexDetails.luau` e
  `DinoDexRewards.luau`; ações `GetDexState` e `ClaimDexReward`; erros `REWARD_ALREADY_CLAIMED`,
  `REWARD_NOT_UNLOCKED`, `REWARD_REQUIREMENT_NOT_MET`.
- **Modal: janela não fecha mais ao clicar dentro do painel** — `Modal.luau` guarda a posição do
  ponteiro no `InputBegan` e só fecha quando o clique veio de fora do painel (o overlay é um
  TextButton de tela cheia e recebia cliques destinados aos filhos do painel).
- **UI** — barra inferior do `DinoDetails` reorganizada (botões ancorados à direita, sem
  sobreposição entre "Feed" e "Back"); `DinoDexDetails` sem `UIListLayout` na linha de skill
  (colunas "Basic"/"Special" saíam do painel) e com `LayoutOrder` explícito na linha de stats.
- **Harness de teste** — `tests/lib/GuiInstance.luau` não depende mais de `_members` ao
  envolver instâncias; `tests/run.luau` limpa erros de handler entre specs; `Harness.wait` para
  animações que dependem de tempo real.
- **Verificação** — `./scripts/check.sh` → RESULTADO: OK (stylua, selene, sourcemap, tipos,
  57 specs / 585 testes, build). Play real no Studio MCP conferindo o fluxo completo
  (hatch → eclosar → DinoDetails → DinoDex → Species Details) e o console limpo.

## 2026-11-30

- **Codex Phase 4 audit** — Auditoria de segurança independente via Codex. 12 achados: grants history eviction, DinoDex protection, battle rewards divergence, PlayerData.validate incomplete, bootstrap async, isolation gaps. Nenhum exploit remoto confirmado nas ações atuais.
- **Test suite investigation** — Execução completa: 539 passed / 31 failed (55 specs). 6 grupos de causa raiz identificados. 18 testes bloqueados por harness (GameEvent não faked).

## 2026-11-23

- **Audit & fixes** — 6 fixes aplicados após auditoria:
  - Egg drop tables corrigidas (soma = 10000 cada)
  - `math.random()` substituído por `Random.new()` / módulo `Rng`
  - `BattleService` criado (estava faltando, audit HIGH-3)
  - `Inventory.luau` `VALID_PROPS` duplicado removido + `ALL` adicionado
  - `Fusion.luau` variável `slotAInfo` corrigida
  - Strings `Hud.Upgrades` e `Upgrades.Loading` adicionadas
  - Island overflow queue com retry (max 60s)
- **Skills criadas** — hatch-dino-scripting, hatch-dino-testing, hatch-dino-ui, hatch-dino-visual, hatch-dino-world, rojo-workflow
- **Docs atualizados** — PRODUCT.md, DESIGN.md, CLAUDE.md, docs/agents.md

## 2026-11 (anterior)

- **DinoDex implementado** — descoberta por hatch + batalha, resgate manual, idempotente
- **Fusion implementado** — merge 2 same-species, custo 250 Gems
- **DataStore + Migrations** — v1→v2, backfill de descobertas DinoDex
- **Battle engine completo** — 3v3 turn-based, elemental effectiveness, NPC AI
- **Economia** — Coins, Gems, Food, grants idempotentes
- **Crystal Egg adicionada** — 4º tipo de ovo (GDD original mencionava 3)
- **26 espécies implementadas** — GDD original mencionava ~12

## Histórico remoto (pré-2026-11)

- Arquitetura base definida (server-authoritative, ActionRouter, Rojo)
- Projeto inicializado com estrutura completa
- Primeira sessão com interface e serviços reais
- ConnectionNotice adicionada
- Erro 403 do Studio sem acesso às APIs resolvido (in-memory fallback)
