# Hatch Dino — Architecture Reference

Arquitetura técnica detalhada. Para decisões com contexto, veja `DECISIONS.md`.
Para estado atual, veja `CURRENT_STATE.md`.

## Visão geral

Servidor é autoridade única. Cliente envia intenções e exibe estado.

```
Cliente                                Servidor
Screens / Controllers                  ActionRouter
   │ Net.Request(action, payload)         │ schema → rate limit → requestId repetido → fila por jogador
   ├──────── ActionRequest ──────────────►│
   │                                      ▼
   │                                   Serviços (regras) ──► Config (dados)
   │                                      │
   │◄──────── ActionResult ───────────────┤ só para quem pediu
   │                                      ▼
Store (somente leitura)                DataService (cópia em memória, lock, autosave)
   ▲                                      │
   └──── StateSnapshot / StatePatch ◄─────┘ uma chave suja por vez, agrupada a cada 0,2 s
```

## Regras

1. **Uma origem para cada dado.** Cada subárvore de `PlayerData` tem um único serviço que escreve nela.
2. **Atributos finais são derivados.** Salvamos entradas (`level`, `individual`, `mutationId`). HP, ataque, defesa, velocidade e produção vêm de `Stats.derive` e `Production.rate`.
3. **Toda ação passa pelo `ActionRouter`.** Serviços não criam `RemoteEvent` próprio.
4. **Recompensa de evento único usa `EconomyService.Grant(player, grantId, rewards)`.** Idempotente por grantId. Nest coleta usa `EconomyService.Add` (não enche histórico de 256 ids).
5. **Sem relógio do cliente.** Servidor usa `os.time()`.
6. **Módulos puros separados do Roblox.** Regra de jogo em módulo sem API do motor.
7. **`require` por instância.** Compatível com qualquer versão do Roblox e emulado pelo harness.
8. **`--!strict` em todo arquivo novo.** Identificadores em inglês. Texto ao jogador só em `Strings.luau`.
9. **Gems nunca viram Coins, ovos ou tentativas aleatórias.**

## Estrutura

```
src/
  client/                    StarterPlayer.StarterPlayerScripts.Client
    init.client.luau         Entry point
    Core/                    Store, Net, Selectors, Format, Tween, Responsive
    Controllers/             NavigationController
    UI/
      Theme/                 Colors, Icons, Spacing, Typography
      Components/            Button, CurrencyPill, Panel, Toast, Window, Card...
      Screens/               HUD, Shop, Inventory, Hatch, Battle, DinoDex,
                             DinoDexDetails, DinoDexRewards, Fusion...

  server/                    ServerScriptService.Server
    init.server.luau         Entry point
    Bootstrap.luau            Service loader (Init → Start)
    Net/                     ActionRouter, RateLimiter, Remotes
    Data/                    DataStoreAdapter, Migrations, PlayerData
    Services/                DataService, EconomyService, DinoService, EggService,
                             IslandService, ProductionService, FoodService,
                             UpgradeService, ShopService, DexService, BattleService
    Battle/                  BattleEngine, Damage, TurnOrder, Controllers, NpcAI,
                             Rewards, Rng (engine pura, sem estado de jogador)
    World/                   IslandBuilder, NestView

  shared/
    Types/                   DinoRecord, PlayerData, contratos
    Constants/               Actions, ErrorCodes, RemoteNames
    Config/                  Species (26), Eggs (4), Economy, Food, Island, Upgrades,
                             Shop, Skills, DexConfig, Strings, Elements, Battle
    Modules/                 Stats, Schema, Signal, Guid, Rng, Production, Inventory, Xp,
                             DexEntry
    Visual/                  DinoModelFactory, Rarity

tests/                       Lune + TestEZ
  lib/                       Harness, GuiInstance
  core/                      Signal, Schema, Bootstrap, World validation
  battle/                    Engine, NPC, Species, Stats, Elements, Damage, Rng
  gameplay/                  Services, Dino, Egg, Island, Production, Food, Upgrade,
                             Shop, Dex, Net, Save, Idle, Config, Flow
  client/                    Mount, Nest, Inventory, Components, Hatch, Strings, Net
  integration/               First session

docs/
  GDD.md                     Documento de design do jogo
  ARCHITECTURE.md            Esta arquitetura (seções 1–10)
  TEAM_BRIEF.md              Regras da equipe e orquestração
  agents.md                  Coordenação de agentes
  memory/                    Memória persistente (este diretório)
```

## Fluxo de ação

1. Cliente envia `ActionRequest(action, requestId, payload)` via `RemoteEvent`
2. `ActionRouter` valida: rate limit → requestId único → schema → isLoaded → fila por jogador
3. Handler executa e responde com `ActionResult { requestId, ok, code, data }`
4. Estado público replicado via `StateSnapshot` (full) e `StatePatch` (incremental)

## Persistência

- `DataStoreAdapter` → `UpdateAsync` com retry + backoff exponencial
- Lock por chave de jogador (renovado a cada save)
- `BindToClose` aguarda até limite configurável (250 × 0.1s)
- Validação de dono (`userId` embutido no save)
- Schema versionado → Migrations sequenciais (v1 → v2 atual; v2 inclui `dex`)
- `PlayerData.SCHEMA_VERSION` precisa ser igual a `Migrations.CURRENT` (verificado em teste)

## Segurança

- Todos os handlers servidor-authoritative
- Schema valida tipos e faixas antes de executar
- Rate limiting por ação e global
- RequestId dedup (64 recentes)
- Cliente nunca decide valores de jogo (amount, grantId, etc.)
- `PlayerData.validate` é profundo (tipos, faixas, finitude) e o loader roda sob `pcall`

## Build e ferramentas

| Ferramenta | Uso |
|-----------|-----|
| Rojo | Sync `src/` → Studio (fonte de verdade é o disco) |
| Wally | Dependências |
| Lune | Testes headless |
| Selene | Lint |
| StyLua | Format |
| Luau LSP | Type checking |
| Roblox Studio MCP | Play test |
