# Roteamento de Skills — Hatch Dino

Mapa de "qual skill abrir" por tipo de tarefa. Complementa
`.claude/skills/hatch-dino-orchestrator/SKILL.md`, que é o ponto de entrada — este
documento é a referência completa e auditável.

## Regra de ouro

**Abra no máximo ~3 skills por tarefa.** Mais que isso e as instruções começam a se
contradizer em vez de somar. `references/` dentro de uma skill só é lido quando o comando
escolhido pede.

## Ordem de composição

```
1. Convenções do projeto   (hatch-dino-scripting)      — sempre primeiro
2. Conceito da disciplina  (skill externa escolhida)
3. Referência específica   (references/ sob demanda)
4. Verificação             (hatch-dino-autotest)        — sempre por último
```

---

## Programação e arquitetura

| Tarefa | Skills | Referências |
|---|---|---|
| Escrever/alterar Luau | `hatch-dino-scripting` | — |
| Dúvida de linguagem/API Luau | `hatch-dino-luau` → `roblox-luau` | `roblox-game/references/luau-mastery.md` |
| Estruturar um sistema novo | `hatch-dino-scripting` + `roblox-game` | `roblox-game/references/architecture-patterns.md` |
| Refactor de serviço | `hatch-dino-scripting` | — |

**Precedência:** `hatch-dino-scripting` define o estilo do projeto. `roblox-luau` e
`roblox-game` são referência de padrão, não de convenção.

## Diagnóstico de bugs

| Tarefa | Skills | Referências |
|---|---|---|
| Bug em runtime | `hatch-dino-autotest` + `roblox-studio-workflow` | `roblox-game/workflows/debug-loop.md`, `roblox-game/references/sharp-edges.md` |
| Erro de lint/teste | `hatch-dino-testing` | — |
| Suspeita de exploit | `roblox-networking` + `hatch-dino-testing` | `roblox-game/workflows/security-audit.md`, `roblox-game/references/security-hardening.md` |
| Cliente nil / estado vazio | `hatch-dino-ui` + `hatch-dino-testing` | `roblox-ui` |

**Fluxo:** lint → Rojo → Play → `get_console_output` → `script_grep` → `script_read` →
corrigir no disco → repetir. Detalhes em `hatch-dino-autotest`.

## Interface e UX

| Tarefa | Skills | Referências |
|---|---|---|
| Criar/alterar tela | `hatch-dino-ui` + `roblox-ui` | `roblox-game/references/gui-systems.md` |
| Layout, safe area, responsivo | `hatch-dino-ui` + `game-ui-ux` | `roblox-game/references/gui-systems.md` |
| Crítica de design | `impeccable` (variante Roblox) | `impeccable/reference/roblox.md` |
| Polimento / polir | `impeccable` + `game-feel` | `impeccable/reference/craft-floor.md` |
| Cor e hierarquia | `impeccable` + `hatch-dino-ui` | `impeccable/reference/roblox.md` |
| Tipografia | `impeccable` + `hatch-dino-ui` | `src/client/UI/Theme/Typography.luau` |
| Audit técnico da UI | `impeccable` | `impeccable/reference/audit.native.md` + `roblox.md` |
| Acessibilidade | `game-ui-ux` + `roblox-ui` | `impeccable/reference/roblox.md` |

**Ordem:** `hatch-dino-ui` (como a UI do projeto é montada) → `roblox-ui`/`game-ui-ux`
(regras de plataforma) → `impeccable` (método de design, sempre na variante Roblox).

## Economia e balanceamento

| Tarefa | Skills | Referências |
|---|---|---|
| Curvas de custo, income/s | `hatch-dino-scripting` + `roblox-simulator-economy` | `roblox-simulator-economy/references/formulas.md` |
| Ritmo de progressão / rebirth | `roblox-simulator-economy` | `roblox-simulator-economy/scripts/balance.luau` (Lune) |
| Chance de ovo, números grandes | `roblox-simulator-economy` | `roblox-simulator-economy/references/server-patterns.md` |
| Atributos, XP, dano | `rpg` | `rpg/references/stats-combat-quests.md` |
| Gemas, conveniências, Robux | `roblox-simulator-economy` + `roblox-game` | `roblox-game/references/monetization-systems.md` |

**Precedência:** os números do jogo estão em `src/shared/Config/Economy.luau`,
`Species.luau`, `Eggs.luau`. As skills externas dão o método, não o valor.

## Persistência

| Tarefa | Skills | Referências |
|---|---|---|
| Salvar/carregar | `hatch-dino-testing` + `roblox-datastores` | `roblox-game/references/datastore-persistence.md` |
| Mudança de schema | `save-systems` + `hatch-dino-scripting` | `save-systems/references/versioning-and-migration.md` |
| Perda de dado, sessão, lock | `roblox-datastores` | `roblox-datastores/references/sessions-and-limits.md` |
| Anti-duplicação de recompensa | `hatch-dino-scripting` + `roblox-datastores` | `roblox-game/references/sharp-edges.md` (SE-1) |

## Batalhas

| Tarefa | Skills | Referências |
|---|---|---|
| Motor de batalha | `hatch-dino-scripting` + `rpg` | `roblox-game/references/combat-systems.md` |
| IA de NPC | `game-ai` | `roblox-game/references/combat-systems.md` |
| Rede em batalha | `roblox-networking` | `roblox-game/references/multiplayer-networking.md` |
| Feedback de impacto | `game-feel` + `hatch-dino-visual` | `roblox-game/references/animation-vfx.md` |

**Nota:** o motor do projeto (`src/server/Battle/`) é puro e server-side. `rpg` e `game-ai`
servem de referência de fórmula e comportamento — não de arquitetura.

## Segurança

| Tarefa | Skills | Referências |
|---|---|---|
| Revisão de superfície de exploit | `roblox-networking` + `hatch-dino-testing` | `roblox-game/workflows/security-audit.md` |
| Rate limit, validação de payload | `roblox-networking` | `roblox-networking/references/validation-and-testing.md` |
| Hardening geral | `roblox-luau` | `roblox-game/references/security-hardening.md` |

## Modelos de dinossauros e 3D

| Tarefa | Skills | Ferramentas MCP |
|---|---|---|
| Criar/ajustar modelo de dino | `hatch-dino-visual` + `create-game-assets` | `generate_procedural_model`, `generate_mesh`, `segment_mesh` |
| Textura / material | `create-game-assets` | `generate_texture`, `generate_material` |
| Animação | `hatch-dino-visual` | `generate_animation` |
| Avatar do jogador (R15) | `roblox-characters` | `generate_avatar`, `auto_setup_avatar` |
| Cor por elemento/raridade | `hatch-dino-visual` | — |
| Importar asset do Creator Store | `create-game-assets` | `search_asset`, `insert_asset` |

**Regra do projeto:** o modelo do dino é feito **só com Parts** (`DinoModelFactory`), cor vem
do elemento, escala da raridade. Asset externo é exceção, não padrão.

## Mapa e ilhas

| Tarefa | Skills | Referências |
|---|---|---|
| Construir ilha / ninho | `hatch-dino-world` | — |
| Layout do mundo, ritmo | `level-design` | `roblox-game/references/game-design-roblox.md` |
| Colisão, raycast, física | `roblox-physics` | `roblox-physics/references/queries-and-ownership.md` |
| Vegetação e decor | `create-game-assets` | `hatch-dino-world` |

## Animações e efeitos

| Tarefa | Skills | Referências |
|---|---|---|
| Animação de UI | `hatch-dino-visual` + `impeccable` | `roblox-game/references/animation-vfx.md` |
| Juice e feedback | `game-feel` | `game-feel/references/feedback-recipes.md` |
| Som e mixagem | `audio-design` | `audio-design/references/adaptive-music.md` |
| VFX de mundo | `hatch-dino-visual` + `roblox-characters` | `roblox-game/references/animation-vfx.md` |

## Otimização

| Tarefa | Skills | Referências |
|---|---|---|
| FPS, hitch, alocação | `performance-optimization` + `roblox-luau` | `roblox-game/references/performance-optimization.md` |
| Auditoria de performance | `hatch-dino-testing` | `roblox-game/workflows/performance-audit.md` |
| Rede e replicação | `roblox-networking` | `roblox-game/references/multiplayer-networking.md` |

## Documentação

| Tarefa | Skills |
|---|---|
| Atualizar GDD / docs de feature | `game-docs` |
| Registrar o design system | `impeccable` (comando `document`) |
| Contexto de produto | `impeccable` (comando `init`) — **não usar**: `PRODUCT.md` já existe |
| Roteamento entre skills | `hatch-dino-orchestrator` |

## Monetização (futura, somente com autorização)

`roblox-game/references/monetization-systems.md` e
`roblox-game/workflows/monetization-audit.md`. Consultar **apenas** quando houver tarefa
autorizada sobre Game Passes, Developer Products ou Robux. Não alterar a monetização atual
durante a instalação de skills — e não implementar nada de monetização sem pedido.

---

## Matriz de conflito — quem manda quando duas skills discordam

| Tema | Vencedor | Por quê |
|---|---|---|
| Estilo de código | `hatch-dino-scripting` | Prioridade 4 > 6 |
| Estrutura de serviço | `src/` + `docs/ARCHITECTURE.md` | Prioridade 3 — o código real vence a documentação |
| Números de gameplay | `src/shared/Config/` | Idem |
| Padrão visual | `src/client/UI/Theme/` | O código manda; `DESIGN.md` descreve |
| Padrão de API Roblox | `roblox-luau` / `roblox-game` | Especializado, e compatível com a arquitetura |
| Verificação | `hatch-dino-autotest` | O portão de qualidade do projeto |
| Ferramenta MCP | `roblox-game/references/mcp-orchestration.md` | Catálogo real de 41 ferramentas |

## Fontes de verdade por tema

| Tema | Fonte |
|---|---|
| Produto (o que é, para quem) | `PRODUCT.md` |
| Design system (cor, tipo, componentes) | `DESIGN.md` + `src/client/UI/Theme/` |
| Arquitetura e contratos | `docs/ARCHITECTURE.md` + `src/shared/Types.luau` |
| Escopo do produto / MVP | `docs/GDD.md` |
| Números do jogo | `src/shared/Config/` |
| Ferramentas MCP | `.claude/skills/roblox-game/references/mcp-orchestration.md` |
| Ciclo de validação | `.claude/skills/hatch-dino-autotest/SKILL.md` |
| Roteamento | `.claude/skills/hatch-dino-orchestrator/SKILL.md` |
