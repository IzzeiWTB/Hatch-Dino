# Hatch Dino! — Documento central de arquitetura

Fonte de verdade técnica do projeto. Dono: `team-lead`.

- Especificação do jogo: [`docs/GDD.md`](GDD.md).
- Regras da equipe: [`docs/TEAM_BRIEF.md`](TEAM_BRIEF.md).
- Em conflito, vale o GDD para o que o jogo faz e este documento para como é construído.
- Mudança de contrato (seções 5 a 7) só com aprovação do líder. Peça via `SendMessage` a `team-lead`.
- Todos os valores numéricos e nomes de conteúdo são **provisórios** e vivem em `src/shared/Config`.

## 1. Arquitetura recomendada

O servidor é a única autoridade. O cliente envia intenções e exibe estado.

```text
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

Regras:

1. **Uma origem para cada dado.** Cada subárvore de `PlayerData` tem um único serviço que escreve nela (seção 3).
2. **Atributos finais são derivados.** Salvamos as entradas (`level`, `individual`, `mutationId`). HP, ataque, defesa, velocidade e produção vêm de `Stats.derive` e `Production.rate`, em `src/shared/Modules`. Interface, ninhos e batalha usam a mesma função, o que garante que nível altera atributo em todo o jogo.
3. **Toda ação passa pelo `ActionRouter`.** Serviços não criam `RemoteEvent` próprio. Isso concentra validação, limite de frequência e repetição.
4. **Recompensa de evento único usa `EconomyService.Grant(player, grantId, rewards)`.** É atômica e única por `grantId`. Vale para batalha, tutorial, ranking, offline e futuros Developer Products. A coleta de ninho não usa `Grant`: ela é frequente, encheria o histórico de 256 ids e apagaria os que precisam durar. A coleta usa `EconomyService.Add`, sem `yield`, junto com o avanço de `lastCollectedAt`.
5. **Sem relógio do cliente.** O servidor usa `os.time()` para dados salvos. O cliente exibe contagens com `workspace:GetServerTimeNow()`.
6. **Módulos puros separados do Roblox.** Regra de jogo em módulo sem API do motor; serviços injetam as dependências. Isso permite testar fora do Studio.
7. **`require` por instância** (`require(script.Parent.X)`), compatível com qualquer versão do Roblox e emulado pelo harness de testes.
8. **`--!strict` em todo arquivo novo.** Identificadores em inglês. Texto ao jogador só em `src/shared/Config/Strings.luau`.
9. **Gems nunca viram Coins, ovos ou tentativas aleatórias.** Se Gems forem vendidas por Robux, qualquer conversão tornaria os ovos um item aleatório pago indiretamente.

### Decisões tomadas a partir do GDD

| Tema | Decisão | Motivo |
|---|---|---|
| Elementos | Fire, Water, Nature, Earth | GDD §9 |
| Ilhas | Mundo 3D por jogador, gerado por código | GDD §6, substitui "ninhos só lógica" |
| Modelos de dinossauro | Gerados por código em `DinoModelFactory` até existir arte | Nenhum agente opera o Studio; não há assets |
| Atributos | Salvar `individual` e `mutationId`, derivar o resto | GDD §5 e §14, substitui "nada salvo" |
| Ninho e equipe | Um dinossauro pode estar em 1 ninho e em 1 posição de equipe ao mesmo tempo | GDD §5 proíbe vários ninhos ou várias equipes |
| Batalha | 3 contra 3, todos em campo, ordem por velocidade, ação por unidade | GDD §10 pede ordem de turnos e seleção de ataques |
| Arena | 3D renderizada no cliente, lógica no servidor | Batalhas simultâneas não disputam espaço |
| Chances dos ovos | Em `Config/Eggs`, compartilhado; só o sorteio é do servidor | GDD §4 exige exibir; uma única tabela evita divergência |
| Save | DataStoreService direto, lock próprio com `UpdateAsync` | GDD §14 |
| Nome do dinossauro | Nome da espécie; sem renomear no MVP | Texto livre exigiria filtro de texto |
| Idioma da interface | Inglês, centralizado em `Strings` | GDD nomeia menus e recursos em inglês |
| Missões | Tutorial cobre o MVP | Citadas no GDD §3, ausentes da lista de 12 sistemas |
| Monetização | Só preparada: `Grant` idempotente e `Config/Products` vazio | GDD §17 |

## 2. Estrutura de pastas

```text
docs/                        líder
src/shared/                  → ReplicatedStorage.Shared
  Types.luau                 líder
  Constants/                 líder: Actions, ErrorCodes, RemoteNames
  Config/                    Economy, Eggs, Food, Island, Upgrades, Shop, Ranking,
                             Tutorial, Products, Strings (gameplay; Strings: ui-ux)
                             Elements, Species, Skills, Npcs, Battle (battle-system)
  Modules/                   Xp, Production, Inventory (gameplay)
                             Stats, ElementChart (battle-system)
                             Schema, Signal, Guid (líder)
  Visual/                    DinoModelFactory, Rarity (ui-ux)
src/server/                  → ServerScriptService.Server
  init.server.luau           líder (ordem de inicialização)
  Net/                       ActionRouter, RateLimiter, Remotes (gameplay)
  Data/                      PlayerData, Migrations, DataStoreAdapter (gameplay)
  Services/                  DataService, EconomyService, DinoService, EggService,
                             IslandService, ProductionService, FoodService,
                             UpgradeService, ShopService, RankingService,
                             TutorialService (gameplay)
                             BattleService (battle-system)
  World/                     IslandBuilder, NestView (gameplay)
  Battle/                    BattleEngine, Damage, TurnOrder, Controllers, NpcAI,
                             Rewards, Rng (battle-system)
src/client/                  → StarterPlayer.StarterPlayerScripts.Client
  init.client.luau           ui-ux
  Core/                      Store, Net, Responsive, Tween (ui-ux)
  Controllers/               NavigationController, TutorialController, ArenaController (ui-ux)
  UI/Theme, UI/Components, UI/Screens   (ui-ux)
dev/                         dados falsos e dev.project.json, nunca no build final (ui-ux)
tests/                       harness (líder); tests/<área> (dono do módulo);
                             tests/abuse (qa-security, após autorização)
```

Ajustes em relação ao GDD §15, que permite adaptação: a interface é criada por código em `PlayerGui`, em vez de `StarterGui`, para caber no Rojo e nos componentes reutilizáveis. `ReplicatedStorage.Remotes` é criado pelo servidor na inicialização. Pastas de `Workspace` (`Islands`, `NPCs`) também são criadas por código.

## 3. Sistemas

| Sistema | Módulos principais | Dono | Escreve em |
|---|---|---|---|
| Rede | `Net/*` | gameplay | — |
| Dados | `DataService`, `Data/*` | gameplay | `meta` |
| Economia e recompensas | `EconomyService` | gameplay | `wallet`, `grants`, `stats.lifetimeCoins` |
| Ovos e incubação | `EggService` | gameplay | `eggs`, `stats.eggsHatched` |
| Dinossauros e inventário | `DinoService`, `Modules/Inventory` | gameplay | `dinos`, `team` |
| Ilhas e base | `IslandService`, `World/*` | gameplay | `island` |
| Produção | `ProductionService` | gameplay | `island.nests[*]` (por `IslandService`) |
| Alimentação e evolução | `FoodService` | gameplay | via `DinoService` |
| Upgrades | `UpgradeService` | gameplay | `upgrades` |
| Loja | `ShopService` | gameplay | via `EconomyService`, `EggService` |
| Batalha | `BattleService`, `Battle/*` | battle-system | `stats.battles*`, via `Grant` |
| Ranking | `RankingService` | gameplay | OrderedDataStores |
| Tutorial | `TutorialService`, `TutorialController` | gameplay, ui-ux | `tutorial` |
| Interface | `src/client`, `Visual/*` | ui-ux | — |
| Qualidade e segurança | `tests/abuse`, relatórios | qa-security | — |

## 4. Dependências entre sistemas

```text
Types, Constants, Config
  └─ Net + Data
       ├─ Economy ──────────────┬─ Upgrades ─ Shop
       ├─ Island ─ Nests ───────┤
       ├─ Dinos ─ Eggs ─────────┼─ Production (Dinos + Island + Upgrades + Economy)
       │        └─ Food (Dinos + Economy)
       ├─ Battle (Dinos, Stats, ElementChart, Economy.Grant)
       ├─ Ranking (stats de Economy, Dinos, Battle)
       └─ Tutorial (observa todos) ─ exige o fluxo jogável pronto
Interface: Store + Net primeiro; cada tela depende do sistema que exibe
```

O GDD coloca o salvamento na Fase 9, mas tudo escreve em `PlayerData`. Por isso, carga, cópia em memória e save básico entram na Fase 2, e a Fase 9 endurece lock, retry, migração e testes de falha. Pelo mesmo motivo, um HUD mínimo entra antes da Fase 12: sem ele não há experiência jogável.

## 5. Modelo de dados dos jogadores

Chave: `Player_<UserId>` no DataStore `PlayerData_v1`. Um registro por jogador, para atualização atômica. O limite por chave é 4 MB; `qa-security` deve monitorar o tamanho com coleções grandes.

```lua
export type PlayerData = {
	schemaVersion: number,
	wallet: { coins: number, gems: number, food: number },
	dinos: { [string]: DinoRecord },
	eggs: { [string]: EggRecord },
	team: { string },                  -- lista de até 3 dinoIds, sem buracos
	island: {
		tier: number,
		expansions: { [string]: boolean },
		decorations: { [string]: boolean },
		nests: { [string]: NestRecord },
		incubatorSlots: number,
	},
	upgrades: { [string]: number },    -- upgradeId → nível
	cosmetics: { owned: { [string]: boolean }, equipped: { [string]: string } },
	tutorial: { step: number, completed: boolean, rewarded: { [string]: boolean } },
	stats: {
		lifetimeCoins: number, eggsHatched: number,
		battlesPlayed: number, battlesWon: number, battleScore: number,
		seasonBest: { [string]: number },
	},
	settings: { musicVolume: number, sfxVolume: number, fastHatch: boolean },
	grants: { string },                -- últimos 256 grantIds, em ordem
	meta: { createdAt: number, lastSavedAt: number, lastSeenAt: number },
}

export type EggRecord = {
	id: string, eggTypeId: string,
	state: "stored" | "incubating",
	incubatorSlot: number?, startedAt: number?, hatchAt: number?,
}

export type NestRecord = {
	dinoId: string?,
	lastCollectedAt: number,           -- início do acúmulo ainda não coletado
	unlocked: boolean,
}
```

O lock de sessão fica em um envelope fora de `PlayerData`: `{ session = { jobId, lockedAt }, data = PlayerData }`.

Salvamento (GDD §14):

- `UpdateAsync` sempre; nunca `SetAsync` no registro do jogador.
- Lock expira em 420 s; autosave a cada 180 s com deslocamento aleatório por jogador, seguindo o exemplo da documentação.
- Falha de leitura **nunca** cria perfil novo por cima do existente. O jogador é removido com mensagem, sem gravar nada.
- Retry com backoff exponencial, em ordem por chave. Falha de escrita tem resultado desconhecido: a próxima leitura confirma o estado.
- Salva em saída, em `BindToClose` e em pontos críticos (eclosão, compra, fim de batalha). Pontos críticos usam `DataService.RequestSave(player)`, que nunca cede e agrupa pedidos: no máximo uma escrita por jogador a cada 15 s, com o último pedido gravado ao fim do intervalo. Handler de ação não chama `SaveNow`, porque a resposta não pode esperar o DataStore e um cliente repetindo ações não pode gastar o orçamento do servidor.
- Migrações em `Data/Migrations`, sequenciais, com teste por versão.
- `schemaVersion` maior que a versão conhecida pelo servidor: o perfil não é aberto nem gravado, e o jogador é removido com mensagem. Isso impede que um servidor antigo apague dados novos durante uma atualização.
- No Studio sem acesso às APIs, o adaptador usa memória e avisa no Output. Fora do Studio isso nunca acontece.

## 6. Modelo de dados dos dinossauros

```lua
export type DinoRecord = {
	id: string,                 -- GUID gerado só no servidor
	speciesId: string,
	nickname: string?,          -- reservado, sem uso no MVP
	level: number,
	xp: number,                 -- XP dentro do nível atual
	individual: { hp: number, attack: number, defense: number, speed: number },
	mutationId: string?,        -- reservado, nenhuma mutação no MVP
	skillIds: { string },       -- ataque básico + habilidade especial
	nestId: string?,            -- no máximo um ninho
	obtainedAt: number,
}
```

Vêm da espécie, nunca da cópia salva: nome, raridade, elemento, atributos-base e produção-base. A posição em equipe vive em `PlayerData.team`.

Invariantes verificadas no servidor e em teste:

- `dinos[k].id == k` e `eggs[k].id == k`. Ids são gerados só no servidor, nunca reaproveitados.
- `dino.nestId == n` se e somente se `island.nests[n].dinoId == dino.id`.
- `#team <= 3`, nenhum `dinoId` repetido em `team`, e todo id de `team` existe em `dinos`.
- Volumes limitados por `Config/Economy`: `MaxDinos = 500`, `MaxStoredEggs = 50`. Acima disso, `INVENTORY_FULL`. Isso protege o limite de 4 MB por chave.
- `1 <= level <= Config.Economy.MaxLevel`.
- `wallet.*` nunca negativo, sempre inteiro.
- Durante uma batalha, os dinossauros da equipe não mudam: a batalha trabalha sobre uma cópia somente leitura, e `SetTeam` e `FeedDino` são recusados com `IN_BATTLE`.

## 7. Contratos

### Rede

`RemoteNames`: `ActionRequest` (C→S), `ActionResult`, `StateSnapshot`, `StatePatch`, `GameEvent`, `BattleEvent` (S→C). Todos `RemoteEvent`, em `ReplicatedStorage.Remotes`.

```lua
ActionRequest: (action: string, requestId: string, payload: table)
ActionResult:  { requestId: string, ok: boolean, code: string, data: table? }  -- só ao remetente
StateSnapshot: { version: number, serverNow: number, state: PublicState }
StatePatch:    { version: number, serverNow: number, patch: { [string]: any } }
GameEvent:     { kind: string, payload: table }   -- offlineReward, levelUp, hatchReveal, toast
BattleEvent:   { battleId: string, seq: number, event: table }
```

| Ação | Payload | Serviço |
|---|---|---|
| `RequestSnapshot` | `{}` | DataService |
| `BuyItem` | `{ itemId, qty }` | ShopService |
| `StartIncubation` | `{ eggId, slot }` | EggService |
| `HatchEgg` | `{ eggId }` | EggService |
| `AssignNest` | `{ dinoId, nestId }` | IslandService |
| `UnassignNest` | `{ nestId }` | IslandService |
| `UnlockNest` | `{ nestId }` | IslandService |
| `CollectNest` | `{ nestId }` | ProductionService |
| `CollectAll` | `{}` | ProductionService |
| `FeedDino` | `{ dinoId, foodId, qty }` | FoodService |
| `BuyUpgrade` | `{ upgradeId }` | UpgradeService |
| `SetTeam` | `{ dinoIds }` | DinoService |
| `StartBattle` | `{ npcId }` | BattleService |
| `BattleAction` | `{ battleId, turnNumber, unitId, actionId, targetId? }` | BattleService |
| `ForfeitBattle` | `{ battleId }` | BattleService |
| `AdvanceTutorial` | `{ step }` | TutorialService |
| `UpdateSettings` | `{ musicVolume?, sfxVolume?, fastHatch? }` | DataService |

`ActionRouter` valida nesta ordem: tipo de `action`; `requestId` (`Schema.id()`, sem repetição entre os últimos 64 do jogador); limite de frequência; schema do payload, recusando campo extra, NaN, infinito e fração onde se espera inteiro; dados do jogador carregados; execução em fila por jogador. O serviço valida posse e regra de negócio. Códigos em `Constants/ErrorCodes`, que é a fonte da verdade: não crie outro nome para o mesmo caso. Sem texto interno. Exceção em handler vira `INTERNAL_ERROR`, nunca a mensagem real.

Limites por jogador e por ação, em `Config/Economy.RateLimits`: padrão de 8 ações por segundo com rajada de 16; `BattleAction` 4 por segundo; `RequestSnapshot` 1 a cada 5 segundos. `qty` sempre inteiro de 1 a 99. Toda lista em schema declara tamanho máximo.

`FeedDino.foodId` escolhe um tipo em `Config/Food`, que define quanto Food consome e quanto XP dá. O recurso continua único em `wallet.food`, e o MVP tem só o alimento `basic`, conforme GDD §8. `AdvanceTutorial` só aceita o passo atual.

```lua
ActionRouter.Register(action, schema, handler)
-- handler(player, payload) -> (ok: boolean, code: string, data: table?)
```

### Ciclo de vida dos serviços

`src/server/init.server.luau` carrega automaticamente todo ModuleScript de `src/server/Services`, em ordem de nome, então adicionar um serviço não exige editar esse arquivo. `Bootstrap` chama todos os `Init` e, depois, todos os `Start`.

- `Service.Init()`: registra ações e conecta sinais. Não faz I/O, não espera e não depende de outro serviço já iniciado.
- `Service.Start()`: começa laços e escuta `Players`. `DataService.Start` é quem reage a `PlayerAdded`, depois de todos os `Init`.

### APIs de serviço

```lua
DataService.Get(player) -> PlayerData?
DataService.MarkDirty(player, key)
DataService.RequestSave(player)   -- não cede; agrupa escritas
DataService.PlayerLoaded: Signal(player, data)

EconomyService.Spend(player, currency, amount, reason) -> boolean
EconomyService.Add(player, currency, amount, reason)
EconomyService.Grant(player, grantId, rewards) -> boolean
-- rewards = { coins?, gems?, food?, dinoXp? = { [dinoId] = amount } }

DinoService.Create(player, speciesId) -> DinoRecord
DinoService.Get(player, dinoId) -> DinoRecord?
DinoService.AddXp(player, dinoId, amount) -> levelsGained
DinoService.GetBattleCopy(player, dinoId) -> frozen BattleDino

IslandService.GetAnchor(player) -> CFrame?
ProductionService.RateFor(player, nestId) -> number
RankingService.Submit(player, boardId, score)
RankingService.GetTop(boardId) -> cached entries
```

### Batalha

```lua
BattleResult = {
	battleId: string, winnerSide: "A" | "B",
	participantDinoIds: { string },
	defeatedEnemies: { { speciesId: string, level: number } },
	rewards: { coins: number, food: number, dinoXp: { [string]: number } },
}
```

`BattleEngine` é uma máquina de estados pura com RNG semeado, então a mesma seed reproduz a mesma batalha. `Controllers` definem humano e NPC pela mesma interface, o que prepara o PvP. Dano, seed e pesos da IA ficam em `src/server/Battle`.

### Ranking

`Config/Ranking` define os quatro quadros: `BattleRanking`, `RichestPlayers`, `DinoCollection`, `BattleChampions`. O nome de cada OrderedDataStore inclui `seasonId`, preparado para temporadas. Valores inteiros. Escrita periódica, leitura com cache de 5 minutos: o orçamento de `GetSortedAsync` por servidor é só `5 + numPlayers × 2` por minuto.

### Etapa 3: primeira experiência jogável

**Critério de pronto:** o jogador entra, recebe a própria ilha, incuba e choca um ovo com animação, vê o dinossauro no inventário, coloca no ninho, vê Coins acumulando, coleta, sai, volta e encontra tudo como deixou, com a tela de recompensa offline.

- **Primeiro ovo:** perfil novo nasce com 1 Basic Egg em `eggs`, estado `stored`. O tutorial da Etapa 6 só orienta.
- **Ilhas:** `IslandService` reserva um slot livre por jogador, gera `Workspace.Islands.Island_<slot>` por código, leva o personagem até lá e libera o slot na saída. O slot nunca é salvo. `Config/Island.MaxIslands` limita os slots e precisa cobrir `Players.MaxPlayers`.
- **Ninhos no mundo:** cada ninho é um Model com `ProximityPrompt` e os atributos `NestId` e `OwnerUserId`. O painel abre pelo servidor: `NestView` conecta `ProximityPrompt.Triggered`, confirma que `player.UserId` é o dono e envia só a ele `GameEvent { kind = "openNest", payload = { nestId } }`. O cliente não depende de `ProximityPromptService.PromptTriggered`, porque a documentação não garante que esse evento dispare no cliente. A ação continua sendo `AssignNest`, `UnassignNest` ou `CollectNest`, sempre validada contra os dados de quem enviou, então nenhum cliente alcança a ilha de outro.
- **Modelos:** `src/shared/Visual/DinoModelFactory.build(speciesId) -> Model`, de `ui-ux`, sem API de cliente. O servidor coloca o modelo no ninho, e as telas reutilizam a mesma função em `ViewportFrame`.
- **Sorteio:** `EggService` sorteia na eclosão, só no servidor, com `individual` entre 0 e `StatFormula.IndividualMax`. `ActionResult.data` de `HatchEgg` traz `{ dinoId, speciesId }`, usado na revelação. A eclosão chama `DataService.RequestSave`.
- **Produção:** nada é somado por tick. O acúmulo de um ninho é `Production.rate × min(now - lastCollectedAt, teto)`, e o cliente exibe a mesma conta a partir de `serverNow`.
- **Offline:** na carga, `ProductionService` paga o que estava acumulado até `meta.lastSeenAt`, com o teto normal e a 100%, soma o período fora a 50%, credita tudo por `Grant` com `grantId = offline:<lastSeenAt>` e avança `lastCollectedAt`. Sair sem coletar nunca perde Coins. O crédito acontece na carga, mas `GameEvent { kind = "offlineReward", payload = { coins, seconds } }` só é enviado depois do primeiro `StateSnapshot` daquele jogador, para o cliente já estar escutando. Relógio voltando para trás rende 0, nunca valor negativo.
- **Handlers:** entre validar e alterar dados não pode haver `yield`. `RequestSave` vem depois da alteração. O save final da saída espera a ação em andamento do jogador.

### Etapa 4: alimentação, evolução, upgrades e save completo

**Critério de pronto:** o jogador alimenta um dinossauro com Food e vê XP, nível e animação de level up; compra upgrades e vê o efeito em produção, incubadoras e na ilha; sai e volta com tudo salvo no DataStore real.

- **Alimentar:** `FoodService` trata `FeedDino { dinoId, foodId, qty }`. Valida posse, tipo em `Config/Food`, `IN_BATTLE`, `MAX_LEVEL` e `INSUFFICIENT_FOOD`. Cobra só as unidades que cabem até o nível máximo: Food que não vira XP não é consumido. `ActionResult.data` traz `{ fed, level, xp, levelsGained }`.
- **Mudança de taxa paga antes:** o acúmulo usa a taxa atual, então toda mudança de taxa de um ninho chama `ProductionService.Settle` antes de alterar o dado. Vale para nível de dinossauro em ninho e para o upgrade `production`, que liquida todos os ninhos. Sem isso, o jogador acumularia 1 hora e aplicaria a taxa nova retroativamente.
- **Level up:** `DinoService.LevelUp` gera `GameEvent { kind = "levelUp", payload = { dinoId, level } }`, só para o dono.
- **Upgrades:** `UpgradeService` trata `BuyUpgrade { upgradeId }`, sempre com Coins e validado no servidor. `Config/Upgrades` é a fonte única e descreve cada item por `kind`: `production` (níveis, grava `upgrades`), `incubator` (grava `island.incubatorSlots`, até `Island.MaxIncubatorSlots`), `expansion` (grava `island.expansions`) e `decoration` (grava `island.decorations`). `Island.Expansions` migra para lá.
- **Ilha:** expansões e decorações aparecem no mundo na compra e na carga, por `IslandBuilder`. O MVP mantém 6 ninhos: expansão é terreno novo e espaço de construção, não ninho extra.
- **Interface:** Food abre pelo Dino Details e mostra modelo, barra de XP, nível atual, próximo nível, Food disponível e botão de alimentar. Upgrades ganha um quinto atalho no HUD.
- **Save completo:** um teste monta o perfil máximo, com `MaxDinos`, `MaxStoredEggs`, todos os upgrades e o histórico cheio, e prova que o JSON fica bem abaixo de 4 MB. Sair e voltar no DataStore real é verificado pelo usuário, com a API ligada.

## 8. Economia inicial (provisória)

| Recurso | Fontes | Usos |
|---|---|---|
| Coins | Produção, batalhas, tutorial | Ovos, Food, ninhos, upgrades, expansões |
| Food | Compra com Coins, batalhas, tutorial | Alimentar: XP |
| Gems | Tutorial, marcos de batalha | Cosméticos e conveniências; nunca poder, ovos ou Coins |

| Ovo | Preço | Incubação | Common | Rare | Epic | Legendary | CPS esperado | Retorno |
|---|---|---|---:|---:|---:|---:|---:|---:|
| Basic Egg | 100 | 30 s | 80% | 18% | 2% | 0% | 1,82 | ~1 min |
| Forest Egg | 1.500 | 5 min | 55% | 35% | 9% | 1% | 3,80 | ~7 min |
| Volcano Egg | 12.000 | 30 min | 30% | 45% | 20% | 5% | 7,60 | ~26 min |

| Raridade | Produção-base | Espécies provisórias |
|---|---|---|
| Common | 1/s | Mossling (Nature), Pebbletop (Earth), Puddlesnout (Water), Cindertail (Fire) |
| Rare | 4/s | Thornback (Nature), Cragjaw (Earth), Rippleclaw (Water), Emberhorn (Fire) |
| Epic | 15/s | Abyssfin (Water), Stonecrown (Earth) |
| Legendary | 50/s | Worldroot (Nature), Solarex (Fire) |

- **Chances exibidas:** cada espécie tem sua chance individual, e a soma por ovo é exatamente 100%, validada em teste.
- **Início:** 150 Coins, 2 ninhos abertos de 6, primeiro ovo grátis no tutorial.
- **Ninhos 3 a 6:** 500, 2.000, 8.000 e 30.000 Coins.
- **Acúmulo por ninho:** até 1 hora de produção, até a coleta.
- **Offline:** 50% da taxa, teto de 8 horas, creditado na carga junto com o acumulado até a saída e a atualização de `lastCollectedAt`. Como crédito e horário estão no mesmo registro, não há pagamento duplo.
- **XP para subir do nível `n`:** `20 + 15(n-1) + 5(n-1)(n-2)/2`, que gera 20, 35, 55, 80 como no GDD.
- **Nível máximo:** 30. Cada nível dá +4% de produção.
- **Food:** 5 Coins cada, 10 XP por unidade.
- **Upgrades:** `Production` +10% por nível, custo multiplicado por 1,6 a cada nível.
- **Elementos:** forte ×1,5; fraco ×0,75. Water > Fire > Nature > Water. Earth é neutro ao atacar e recebe ×0,9.

## 9. Ordem de implementação

Segue as fases do GDD §19, com o ajuste da seção 4. "Primeira experiência jogável" é a meta da Etapa 3.

| Etapa | Fases do GDD | Entrega | Responsável |
|---|---|---|---|
| 0 | 1 | Este documento, ferramentas, harness, commit inicial | Líder |
| 1 | 2 | `Types`, `Constants`, `Schema`, inicialização | Líder |
| 2 | 2, 4 | `Net`, `Data` básico, `Economy`, `Config`; `Stats` e motor puro; tema, `Store`, `Net` cliente, componentes, HUD | Todos em paralelo |
| 3 | 3, 5, 6, 7 | Ilha → ovo → eclosão → inventário → ninho → Coins → save | gameplay, ui-ux |
| 4 | 8, 9 | Alimentação, evolução, upgrades, save robusto | gameplay, ui-ux |
| 5 | 10 | Batalha contra NPC com recompensa real | battle-system, ui-ux |
| 6 | 11, 12 | Rankings, telas restantes, tutorial, polimento | Todos |
| 7 | 13 | Integração, multiplayer, segurança, desempenho | Líder, qa-security, `qa-audit` (Sonnet) |
| 8 | 14 | Preparação para publicação | Líder |

Etapa só fecha com testes verdes e roteiro no Studio executado pelo usuário quando depender do motor.

## 10. Riscos técnicos

| # | Risco | Mitigação |
|---|---|---|
| 1 | Duplicação por requisições concorrentes | Fila por jogador, `requestId`, `grantId`, débito antes do crédito |
| 2 | Perda ou sobrescrita de save entre servidores | Lock em `UpdateAsync`, carga falha nunca grava, teste com dois servidores simulados |
| 3 | Lock próprio com bug | Adaptador injetável, testes de falha, auditoria em Sonnet |
| 4 | Remotes abusados | Router único, schema estrito, testes de abuso |
| 5 | Nenhum agente vê o jogo rodando | Roteiro no Studio por etapa, executado pelo usuário |
| 6 | Harness diverge do Roblox real | Só módulos puros dependem dele; serviços são cobertos por roteiro |
| 7 | DataStore indisponível no Studio | Exige lugar publicado e acesso às APIs, com adaptador em memória como alternativa |
| 8 | Orçamento de DataStore e ranking | Autosave escalonado, cache de 5 min, escrita periódica |
| 9 | Replicação de muitos modelos em ilhas | Modelos simples, limite por ilha, teste com servidor cheio |
| 10 | Política de itens aleatórios | Ovos só com Coins, chances exibidas, Gems sem conversão |
| 11 | Conteúdo sem identidade própria | Nomes e arte originais, nada copiado de outros jogos |

## 11. Regras de trabalho

- **Propriedade:** ninguém edita arquivo de outro dono. Precisa de mudança, peça ao dono ou ao líder.
- **Git:** cada implementador trabalha no próprio worktree em `.worktrees/<agente>` e branch `feat/<agente>/<tema>`. Só o líder integra em `master`. Nunca `git checkout` na pasta principal, pois ela é compartilhada.
- **Portão de qualidade:** `./scripts/check.sh [filtro]`, no Git Bash. Roda StyLua, selene, checagem de tipos, testes e `rojo build`. Formate com `stylua src tests`. Ferramentas em `~/.aftman/bin`.
- **Testes:** módulos puros seguem TDD, com specs em `tests/<área>/*.spec.luau`, no formato `return function(T, Harness) ... end`. `Harness.new()` monta a árvore real do Rojo e carrega módulos por caminho, como `sandbox.require("ServerScriptService/Server/Services/DataService")`. O harness oferece relógio controlado (`sandbox:advance`), DataStore falso com falhas injetáveis (`sandbox.dataStoreBackend.failures`) e backend compartilhável para simular dois servidores. Mudanças em `tests/lib` passam pelo líder.
- **Instâncias nos testes:** `Instance.new` usa a API real do Roblox via `@lune/roblox`, o que recusa classe, propriedade, tipo e enum inválidos em interface, partes, modelos e prompts. As exceções são `Folder` e classes de rede, que seguem no falso simples. Todo componente, tela e construtor de mundo precisa ser exercitado em um spec. Eventos disparam com `objeto.Activated:Fire()`. `TweenService` aplica o destino na hora. Evento ou serviço que faltar no harness: peça ao líder.
- **Limite do harness:** ele prova lógica e uso correto da API, não o motor. Aparência, layout, física, replicação e DataStore real só são verificados no Studio.
- **APIs Roblox:** confira na documentação atual antes de usar. Não invente API.
- **Escopo do MVP:** sem roubo, cruzamento, trading, clãs ou batalha em tempo real. Nada de comentário "implementar depois" em função que faz parte do escopo.

### Definição de pronto

Entrega ao líder, sempre com: arquivos criados; arquivos modificados; funcionalidades; dependências; testes executados, com resultado; testes pendentes; problemas encontrados. Sem teste executado, a tarefa não está pronta.
