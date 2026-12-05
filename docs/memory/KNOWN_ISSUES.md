# Hatch Dino — Known Issues

Issues confirmados que afetam funcionalidade ou qualidade. Cada entrada tem severidade e status.

**Última revisão:** 2026-12-05 (após o ciclo de autotest da battle turn-based + DinoDex).

## P0 — Bloqueadores de teste

Nenhum aberto. Todos os specs carregam e passam (57 specs / 585 testes).

## P1 — Divergências config/testes

Nenhum aberto. As divergências listadas na auditoria de 2026-11-30 foram re-trabalhadas
durante a passada de 2026-12-04/05 (ver "Resolvidos", R11–R19).

## P1 — Segurança (audit Codex Fase 4)

| # | Issue | Severity | Arquivo | Status |
|---|-------|----------|---------|--------|
| 10 | `PlayerData.validate` não validava profundamente todos os campos (xp string, NaN, inf) — loader thread pode morrer sem `pcall` | Média | `src/server/Data/PlayerData.luau`, `src/server/Services/DataService.luau` | **Resolvido** (2026-12-05) — `isFinite`/`isIntInRange`/`isFlag`/`isFlagMap`/`isCountMap`, validação por campo com `pcall` no loader, `dex` incluído no schema v2 |
| 11 | Battle rewards calculadas mas nunca creditadas via `EconomyService.Grant` | Média | `src/server/Services/BattleService.luau` | **Resolvido** (2026-12-05) — `BattleService` chama `EconomyService.Grant` com `grantId = Rewards.grantId(battleId)`; `Rewards.compute` só inclui `dinoXp` quando `xp > 0` (mapa vazio era rejeitado na validação "tudo ou nada") |
| 12 | Grant history evicta IDs antigos (limite 256) — after eviction, same ID could re-credit | Baixa | `src/server/Services/EconomyService.luau` | Mitigado (DinoDex tem `rewardsClaimed` persistente) |

## P2 — Limitações operacionais

| # | Issue | Severity | Arquivo | Status |
|---|-------|----------|---------|--------|
| 13 | `BindToClose` aguarda no máximo 250 × 0.1s — saves lentos podem ser abortados | Média | `src/server/Services/DataService.luau` | Conhecido |
| 14 | Bootstrap `Start` usa `task.spawn` sem barreira de prontidão | Baixa | `src/server/Bootstrap.luau` | Não explorável atualmente |
| 15 | `Schema.string()` sem limite de comprimento em alguns campos | Baixa | `src/shared/Modules/Schema.luau` | Mitigado por validação nos serviços |

## P3 — Notas de operação (MCP / Rojo)

Não são bugs do jogo, mas já custaram tempo de diagnóstico:

| # | Nota | Impacto |
|---|------|---------|
| N1 | `screen_capture` do Studio MCP desloca a imagem ~57 px na vertical (faixa azul do Studio no topo) | Coordenada real = `y_imagem − 57`. Clicar na coordenada da imagem erra o alvo |
| N2 | `user_mouse_input` exige `mouse_button: "left"` explicitamente | Sem isso o clique não acontece |
| N3 | `string.find` trata `+`, `-` e `.` como operadores de padrão | Busca por `"260 + 120 + 16"` dá falso negativo; usar `string.find(s, needle, 1, true)` |
| N4 | `%"` não é escape válido em Luau | Código passado a `execute_luau` falha com "Failed to parse command code"; usar aspas simples |
| N5 | `UIListLayout` empilha filhos em sequência: tamanho = `Scale * parentSize + Offset` | Filhos com `Scale` não descontam irmãos de tamanho fixo e transbordam a linha. Preferir colunas proporcionais ancoradas quando houver largura fixa ao lado |
| N6 | Asset `203785492` — "Asset type does not match requested type" | Warning repetido no console do Play; não afeta gameplay (já documentado em `reports/CHATGPT_CONTEXT.md`) |
| N7 | DataStore API access off no Studio → in-memory storage | Warning esperado; progresso não persiste entre sessões de Play |

## Resolvidos

| # | Issue | Resolução | Data |
|---|-------|-----------|------|
| R1 | `math.random()` usado em código | Substituído por `Random.new(seed)` / módulo `Rng` | 2026-11 |
| R2 | BattleService faltando (audit HIGH-3) | Criado `BattleService.luau` | 2026-11 |
| R3 | Fusion.luau variável `slotAInfo` não declarada | Corrigido | 2026-11 |
| R4 | Inventory.luau `VALID_PROPS` duplicado | Consolidado + adicionado `ALL` | 2026-11 |
| R5 | Strings `Hud.Upgrades` e `Upgrades.Loading` faltando | Adicionados | 2026-11 |
| R6 | HUD ausente na inicialização | Adicionado + ConnectionNotice | 2026-11 |
| R7 | BOM em arquivos Luau causando erro de parse | Removido | 2026-11 |
| R8 | Caminhos incorretos de `require` | Corrigidos | 2026-11 |
| R9 | DataStore em ambiente de teste | Harness usa in-memory fallback | 2026-11 |
| R10 | Egg drop sums !== 10000 | Corrigidos todos os 4 ovos | 2026-11 |
| R11 | `GameEvent` não faked no harness → 18 testes bloqueados | O remote `GameEvent` saiu do contrato; `GameEventController` usa `Signal` e o `Dependencies` treats `GameEvent` como opcional. Os specs de inventory/nest/integration existem e passam | 2026-12 |
| R12 | `GuiInstance` não criava `.Instance` para TextLabel | `wrap()` agora usa `proxies[value:GetAttribute("HarnessProxyId")]` — não depende mais de `_members` | 2026-12 |
| R13 | `takeHandlerErrors` acumulava entre specs | `tests/run.luau:46` limpa os erros de handler ao final de cada spec | 2026-12 |
| R14 | String `DinoDexDetails` faltando | `Strings.DinoDexDetails = "Dino Details"` (mais o bloco `Strings.Dex`) | 2026-12 |
| R15 | `nest_1` não encontrado no world builder durante testes | `tests/integration/first_session.spec.luau` resolve o ninho via `named(island, "nest_1")` | 2026-12 |
| R16 | 26 espécies vs GDD (~12) | `tests/battle/species.spec.luau` afirma as 26 espécies e os ids exatos (GDD é a referência antiga; `PRODUCT.md` confirma 26) | 2026-12 |
| R17 | 4 ovos vs teste esperando 3 | `tests/gameplay/config.spec.luau` afirma `#Eggs.List == 4` | 2026-12 |
| R18 | Rarity odds desatualizadas | Tabela de odds substituída por pesos por espécie em `src/shared/Config/Species.luau`; specs de components/hatch alinhados | 2026-12 |
| R19 | Drop order mudou → egg.spec boundary tests quebram | `tests/gameplay/egg.spec.luau` reescrito contra a ordem real de drops | 2026-12 |
| R20 | Erro de UDim ao montar a janela de batalha (`Battle:819`) | Valores de UDim invalidados na construção da janela | 2026-12 |
| R21 | BattleWindow fechava sozinha ao clicar dentro do painel | `Modal.luau` guarda a posição do ponteiro: o overlay só fecha quando o clique veio de fora do painel | 2026-12 |
| R22 | DinoDetails: "Feed" e "Back" sobrepostos na barra inferior | Botões ancorados à direita com offsets fixos e largura calculada | 2026-12 |
| R23 | DinoDexDetails: coluna "Basic"/"Special" fora do painel | Linha de skill sem `UIListLayout`; colunas proporcionais 0.40 / 0.30 / 0.28 em 0 / 0.42 / 0.72 | 2026-12 |
| R24 | DinoDexDetails: valor do stat renderizava ao lado do nome | `LayoutOrder` explícito (Name 1, Bar 2, Value 3) e barra `1, -136` | 2026-12 |
