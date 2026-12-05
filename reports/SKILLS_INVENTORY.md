# Inventário de Skills — Hatch Dino

Gerado em **2026-11-30**. Registro de tudo que foi instalado, de onde veio, com que
commit, o que cada uma faz e onde estão suas limitações.

## Resumo

| | Quantidade |
|---|---|
| Antes da instalação | **7** skills |
| Depois da instalação | **28** skills |
| Instaladas (externas) | 20 |
| Criadas (internas) | 1 (`hatch-dino-orchestrator`) |
| Preservadas sem alteração de estrutura | 7 |
| Adaptadas | 4 (`impeccable`, `roblox-game`, `hatch-dino-autotest`, `CLAUDE.md`) |
| Rejeitadas | 0 skills solicitadas foram rejeitadas |
| Arquivos totais em `.claude/skills/` | 205 |
| Tamanho total | ~4,3 MB |

## Repositórios de origem

| Repositório | Commit | Licença | Origem do código |
|---|---|---|---|
| [gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) | `93d39af1870675611f2542b4aa417cd42b2314a0` (2026-11-30) | Apache-2.0 | `skills/` |
| [pbakaus/impeccable](https://github.com/pbakaus/impeccable) | `89dd7ea1627fa5a68fc528212293fa9e46ee8972` (2026-11-28) | Apache-2.0 | `plugin/skills/impeccable/` |
| [brockmartin/roblox-game-skill](https://github.com/brockmartin/roblox-game-skill) | `3f38c3f6cce34d325b7e504bb7f39f41051d4c47` (2026-03-04) | **sem arquivo LICENSE** | raiz do repositório |

> ⚠️ **`roblox-game-skill` não declara licença.** O repositório não tem arquivo `LICENSE` nem
> menção a licença no README. Ele foi instalado como referência técnica local e não será
> redistribuído. Se o projeto for publicado com o conteúdo dessas skills, revisar a situação
> antes.

## Como a instalação foi feita

- **Cópia manual** (não `npx`, não `npm install`), no escopo local do projeto
  (`.claude/skills/`). Nenhum pacote npm foi instalado; nenhum binário foi baixado.
- Para o `impeccable`, o método oficial `npx impeccable install` foi **descartado** porque:
  instala hooks de design-detection (web), baixa um binário engine para `~/.impeccable/bin/`,
  e mexe em `.claude/settings.json`. O README do upstream documenta a cópia manual como caminho
  suportado ("A manual copy skips the design hook and subagents") — foi esse o caminho usado.
- O `.git` aninhado do `roblox-game` foi removido da cópia (viraria submódulo no repo do projeto).
- `agents/openai.yaml` das skills do awesome-gamedev foram preservados. São metadados de
  4 linhas para outro harness; inertes no Claude Code.

## Auditoria de segurança (resultado)

Escaneado o conteúdo de todas as skills instaladas em busca de: rede/HTTP, comandos
destrutivos, leitura de segredos/ambiente, `subprocess`, hooks e dependências.

| Verificação | Resultado |
|---|---|
| Requisições HTTP / download de payload | Nenhuma nas skills instaladas |
| Leitura de credenciais, tokens, `.ssh`, env | Nenhuma |
| Comandos destrutivos (`rm -rf`, `Drop table`, `format c:`) | Nenhum |
| `subprocess` / `os.system` / `shell=True` | Nenhum nas instaladas (só em skills Unity/Ebitengine/Steam que **não** foram instaladas) |
| Hooks automático | Nenhum instalado. O `hooks.json` do impeccable é web e ficou de fora |
| Binário engine do impeccable | **Não** baixado; o launcher está documentado como indisponível |
| Execução de script desconhecido | Nenhuma executada na auditoria |

### Scripts auxiliares instalados (todos offline e somente-leitura)

| Script | Skill | Requer | Observação |
|---|---|---|---|
| `scripts/economy_math.luau` | `roblox-simulator-economy` | Lune 0.11+ | Módulo puro, roda também dentro do Roblox |
| `scripts/balance.luau` | `roblox-simulator-economy` | Lune 0.11+ | Lê um JSON opcional e imprime no stdout |
| `scripts/test_economy_math.luau` | `roblox-simulator-economy` | Lune 0.11+ | Testes; sai 1 se falhar |
| `scripts/asset_report.py` | `create-game-assets` | Python 3.10+, Pillow 10–13 | Inspeciona PNG/JPG; sai 1 se violar restrição |
| `scripts/build_preview_sheet.py` | `create-game-assets` | Python 3.10+, Pillow | Gera contact sheet |
| `scripts/check_docs.py` | `game-docs` | Python 3 | Verifica links/estado dos docs |

**Nenhuma dependência foi instalada.** Pillow e Lune 0.11.1 não estão no ambiente local
(Pillow não instalado; Lune 0.11.1 **está** pelo Aftman do projeto). Os scripts de Python
só rodam se o usuário instalar Pillow — não é necessário para o fluxo normal do projeto.

## Inventário por skill

### A — Skills internas do Hatch Dino (preservadas)

| Skill | Caminho | Arquivos | Finalidade | Quando usar | Status |
|---|---|---|---|---|---|
| `hatch-dino-scripting` | `.claude/skills/hatch-dino-scripting/` | 1 | Convenções de Luau strict do projeto | Antes de escrever/alterar qualquer script em `src/` | ✅ preservada |
| `hatch-dino-testing` | `.claude/skills/hatch-dino-testing/` | 1 | Lint, TestEZ e portão de qualidade | Depois de qualquer mudança | ✅ preservada |
| `hatch-dino-ui` | `.claude/skills/hatch-dino-ui/` | 1 | Mount, telas, Store, Navigation, tema | Antes de criar/alterar tela em `src/client/UI` | ✅ preservada |
| `hatch-dino-visual` | `.claude/skills/hatch-dino-visual/` | 1 | DinoModelFactory, Rarity, ViewportFrame, Tween | Antes de mexer em modelo, animação ou VFX | ✅ preservada |
| `hatch-dino-world` | `.claude/skills/hatch-dino-world/` | 1 | IslandBuilder, NestView, coordenadas | Antes de alterar `src/server/World/` ou o mapa | ✅ preservada |
| `hatch-dino-autotest` | `.claude/skills/hatch-dino-autotest/` | 1 | Ciclo de playtest obrigatório | Após qualquer mudança que afete gameplay | ✅ **adaptada** (ciclo com Rojo + MCP) |
| `rojo-workflow` | `.claude/skills/rojo-workflow/` | 1 | Sincronização Rojo, o que vive em arquivo | Ao criar/mover/renomear script, ou ao diagnosticar divergência | ✅ preservada |
| `hatch-dino-orchestrator` | `.claude/skills/hatch-dino-orchestrator/` | 1 | **Roteador**: escolhe o conjunto mínimo de skills por tarefa | No início de qualquer pedido novo sobre o projeto | 🆕 **criada** |

### B — Roblox (awesome-gamedev-agent-skills)

| Skill | Caminho | Arquivos | Finalidade | Quando usar | Dependências | Limitações / conflitos |
|---|---|---|---|---|---|---|
| `roblox-luau` | `.claude/skills/roblox-luau/` | 2 | Luau estrito, serviços, `task`, `Script` vs `LocalScript` | Dúvida de linguagem/API; `LocalScript` que não roda | selene, luau-lsp | Genérica — as convenções do projeto (que vem primeiro) prevalecem |
| `roblox-datastores` | `.claude/skills/roblox-datastores/` | 2 | Persistência, sessão, limites, versionamento | `PlayerData`, migrações, perda de dado | — | Recomenda padrões genéricos; o projeto usa `DataStoreAdapter` próprio |
| `roblox-ui` | `.claude/skills/roblox-ui/` | 6 | `ScreenGui`, `UDim2`, `UIListLayout`, foco de gamepad, toque | HUD, loja, menu que corta no celular | — | Dice que `game-ui-ux` deve ser carregado junto |
| `roblox-networking` | `.claude/skills/roblox-networking/` | 3 | Contrato de remote, validação, anti-exploit, rate limit | Ao adicionar/alterar action ou RemoteEvent | — | Sobrescreve `roblox-game/references/security-hardening.md` — usar o mais próximo do fluxo local |
| `roblox-characters` | `.claude/skills/roblox-characters/` | 3 | Ciclo `CharacterAdded`, Humanoid, R6/R15, animação | Personagem do jogador, rig de dinossauro animado | — | O jogo usa dinos como `Model` de Parts, não avatares R15 — aplicável só ao avatar do jogador |
| `roblox-physics` | `.claude/skills/roblox-physics/` | 3 | Raycast, assemble, network ownership, colisão | Mover dino,ildes, partículas físicas | — | Pouco usado: o jogo é de UI + produção passiva |
| `roblox-studio-workflow` | `.claude/skills/roblox-studio-workflow/` | 4 | Fluxo Studio + MCP, verificação, place file | Editar place, verificar resultado no Studio | — | Menciona servidor MCP da comunidade — **adaptado** pela `roblox-game/references/mcp-orchestration.md` do `roblox-game` |
| `roblox-simulator-economy` | `.claude/skills/roblox-simulator-economy/` | 7 | Curvas de custo, income/s, rebirth, odds, números grandes | `baseCost`, ritmo de progressão, chance de ovo | Lune 0.11+ | Números genéricos de simulador — os valores do projeto estão em `Config/Economy.luau` |

### C — Game design (awesome-gamedev-agent-skills)

| Skill | Caminho | Arquivos | Finalidade | Quando usar | Dependências | Limitações / conflitos |
|---|---|---|---|---|---|---|
| `game-ui-ux` | `.claude/skills/game-ui-ux/` | 2 | Regras de HUD/menu neutras de engine | Layout, safe area, acessibilidade mínima | — | Genérica — casar com `roblox-ui` e `hatch-dino-ui` |
| `game-feel` | `.claude/skills/game-feel/` | 2 | Juice: shake, hit-stop, squash, easing | Animação de recompensa, feedback de impacto | — | Conceitual — implementar com `Core/Tween` do projeto |
| `create-game-assets` | `.claude/skills/create-game-assets/` | 11 | Direção de arte, pipeline raster/3D, proveniência | Criar sprites, texturas, manifesto de assets | Python 3.10+ e Pillow (scripts) | Pipeline focado em raster/3D desktop; no Roblox o asset entra como `rbxassetid://` |
| `game-ai` | `.claude/skills/game-ai/` | 3 | FSM, percepção, steering, pathfinding | IA de NPC de batalha | — | A batalha do projeto já tem motor próprio — usar como referência |
| `rpg` | `.claude/skills/rpg/` | 2 | Progressão, curva de XP, pilha de modificadores, fórmulas de dano | Balancear atributos, XP, habilidades | — | Números genéricos de RPG — casar com `Config/Species.luau` e `Config/Skills.luau` |
| `performance-optimization` | `.claude/skills/performance-optimization/` | 2 | Perf: loop, alocação, frame budget | Queda de FPS, listagem grande, GC spike | — | Genérica de engine — aplicar com `rbx-performance` |
| `level-design` | `.claude/skills/level-design/` | 2 | Ritmo, fluxo, pacing, soft-lock | Desenhar a ilha, ritmo de progressão | — | Conceitual — o mundo do projeto é gerado por `IslandBuilder` |
| `audio-design` | `.claude/skills/audio-design/` | 2 | Mixagem, música adaptativa, SFX | Criar/ajustar som do jogo | — | O projeto ainda não tem áudio — guia para quando houver |
| `save-systems` | `.claude/skills/save-systems/` | 2 | Versionamento, migração de schema, atômico | Mudar o schema de `PlayerData` | — | Casar com `src/server/Data/Migrations.luau` |
| `game-docs` | `.claude/skills/game-docs/` | 8 | GDD de uma página, índice de features, checker | Manter docs verdadeiras com o código | Python 3 (checker) | `docs/GDD.md` e `docs/ARCHITECTURE.md` do projeto já existem — o checker é o gancho |

### D — Impeccable (adaptado para Roblox)

| Skill | Caminho | Arquivos | Finalidade | Quando usar | Dependências | Limitações / conflitos |
|---|---|---|---|---|---|---|
| `impeccable` | `.claude/skills/impeccable/` | 64 | Método de design: critique, audit, polish, bolder, animate, delight, colorize, layout, typeset, adapt, optimize, harden, onboard, extract, document, clarify, shape, init, distill, quieter, overdrive | Redesign, crítica de tela, passage de polimento | Nenhuma (engine **não** instalado) | Ver limitações abaixo |

**Comandos disponíveis** (todos confirmados na versão instalada, 4.12.0):
`shape`, `init`, `document`, `extract`, `critique`, `audit`, `polish`, `bolder`, `quieter`,
`distill`, `harden`, `onboard`, `animate`, `colorize`, `typeset`, `layout`, `delight`,
`overdrive`, `clarify`, `adapt`, `optimize`.
**Indisponíveis** (exigem launcher/binário web): `live`, `generate`, `pin`, `unpin`,
`doctor`, `foundations`, `hooks`, `impeccable detect`.

**Adaptações Roblox aplicadas:**
- `impeccable/reference/roblox.md` **novo** — referência de plataforma (`ScreenGui`, `Frame`, `TextLabel`,
  `TextButton`, `ImageButton`, `ImageLabel`, `ScrollingFrame`, `UIStroke`, `UICorner`,
  `UIGradient`, `UIListLayout`, `UIGridLayout`, `UIScale`, `UIAspectRatioConstraint`,
  `ViewportFrame`, `CanvasGroup`, `TweenService`) com as regras do Hatch Dino.
- `SKILL.md` reescrito: Setup passa a ler `PRODUCT.md` + `DESIGN.md` + `src/client/UI/Theme/`
  diretamente; tabela de "indisponível nesta instalação"; `platforms: [web, ios, android, roblox]`.
- Nenhum HTML, CSS, DOM, bundler ou dependência web foi introduzido.
- **Nenhum hook instalado.** O `hooks.json` do upstream (SessionStart/PostToolUse/Stop) é
  web-oriented e roda fora da aprovação do modelo.

### E — roblox-game-skill (adaptado para o MCP real)

| Skill | Caminho | Arquivos | Finalidade | Quando usar | Dependências | Limitações / conflitos |
|---|---|---|---|---|---|---|
| `roblox-game` | `.claude/skills/roblox-game/` | 67 | Roteador + 16 referências + 7 templates + 8 workflows | Padrão de código Roblox, auditoria, referência de genre | — | Templates **não** substituem os sistemas existentes |

**Referências instaladas:** `luau-mastery`, `architecture-patterns`, `mcp-orchestration`
(adaptada), `security-hardening`, `datastore-persistence`, `gui-systems`,
`performance-optimization`, `monetization-systems`, `combat-systems`, `inventory-systems`,
`game-design-roblox`, `tooling-ecosystem`, `animation-vfx`, `multiplayer-networking`,
`testing-patterns`, `sharp-edges`.

**Workflows instalados:** `new-game`, `debug-loop`, `code-review`, `security-audit`,
`performance-audit`, `publish-checklist`, `monetization-audit`.

**Templates instalados:** `game-scaffold`, `genre-simulator`, `genre-tycoon`, `genre-obby`,
`genre-rpg`, `genre-horror`, `genre-battle-royale`.

**Adaptações aplicadas:**
- `roblox-game/references/mcp-orchestration.md` **reescrito** para as **41 ferramentas reais** do
  servidor oficial (o upstream descrevia um servidor da comunidade com 39 ferramentas e nomes
  diferentes: `get_file_tree`, `grep_scripts`, `get_instance_properties`, `run_code`...).
  Inclui o catálogo completo, as regras de Rojo do Hatch Dino e os padrões de orquestração.
- `SKILL.md` **adaptado**: detecção de MCP em 3 modos (`official`/`community`/`offline`),
  tabela de roteamento específica do Hatch Dino e aviso de não recriar os sistemas existentes.
- `docs/plans/` (histórico de autoria do upstream, 34 arquivos) foi preservado como
  proveniência. **Não é carregado pelo roteador.**

## Adaptação do Roblox Studio MCP

O servidor oficial está instalado com **41 ferramentas**. Os nomes reais foram levantados e
documentados em `.claude/skills/roblox-game/references/mcp-orchestration.md`.

Ferramentas discoveries neste ambiente: `list_roblox_studios`, `get_studio_state`,
`list_roblox_skills`, `get_roblox_skill`, `create_skill`, `edit_skill`, `submit_feedback`,
`search_game_tree`, `inspect_instance`, `script_read`, `script_search`, `script_grep`,
`execute_luau`, `multi_edit`, `subagent`, `start_stop_play`, `get_console_output`,
`screen_capture`, `video_capture`, `user_mouse_input`, `user_keyboard_input`,
`character_navigation`, `wait_job_finished`, `generate_mesh`, `generate_procedural_model`,
`generate_scene`, `generate_texture`, `generate_material`, `generate_animation`,
`generate_avatar`, `auto_setup_avatar`, `segment_mesh`, `search_asset`, `insert_asset`,
`store_image`, `upload_image`, `open_cloud_invoke`, `save_place`, `list_plugin_actions`,
`open_plugin`, `http_get`.

O Studio conectado nesta sessão: `Incubar Dinossauro` (placeId `81832395401264`,
universeId `10774898981`).

**Nenhum servidor MCP foi instalado, alterado ou desabilitado.** O `StudioMCP.exe` não foi
tocada. Nenhuma permissão foi alterada.

## Conflitos encontrados e como foram resolvidos

| Conflito | Resolução |
|---|---|
| `roblox-game` descrevia MCP da comunidade com nomes inexistentes aqui | `mcp-orchestration.md` reescrito para o catálogo real de 41 ferramentas |
| `roblox-game` e `impeccable` assumem que se pode *criar* o jogo do zero | Ambos agora avisam explicitamente que o Hatch Dino **já tem** arquitetura e que os templates são referência |
| `roblox-networking` e `roblox-game/references/security-hardening.md` cobrem o mesmo domínio | O roteador escolhe o mais próximo do fluxo local; `hatch-dino-scripting` mantém as convenções do projeto |
| `roblox-simulator-economy` e `rpg` trazem números genéricos | `hatch-dino-scripting` + `Config/` do projeto têm precedência (prioridade 3 > 6 no CLAUDE.md) |
| `impeccable` assume web (HTML/CSS/browser/`shot`/`live`/hook) | `impeccable/reference/roblox.md` criado; `live`, `generate`, `detect`, hooks e launcher marcados indisponíveis |
| `impeccable` tentaria baixar o engine binary na primeira execução | Launcher explicitamente proibido no `SKILL.md` e no `CLAUDE.md` |
| `roblox-game` e `roblox-characters` assumem avatares R15 | O projeto usa dinos de `Model` de Parts — as skills se aplicam ao avatar do jogador |
| `game-docs` e `docs/GDD.md`/`ARCHITECTURE.md` do projeto | Docs existentes são preservados; o checker do `game-docs` é o gancho de consistência |
| `rojo-workflow` (interna) vs. `rojo-workflow` do upstream | O upstream não tem — a skill interna foi preservada sem alteração |
| `hatch-dino-ui` (interna) vs. `roblox-ui`/`game-ui-ux`/`impeccable` | `hatch-dino-ui` define a montagem real; as externas entram como referência de padrão |

## Nenhuma mudança no código do jogo

Verificado: `src/` **não foi tocado** durante esta instalação. `tests/` **não foi tocado**.
`default.project.json`, `aftman.toml`, `selene.toml`, `stylua.toml` **não foram tocados**.
`.claude/settings.json` **não foi tocado** (o plugin `roblox-dev` segue habilitado).
Nenhum commit, nenhum push, nenhum publish.

## Estado de reconhecimento pela sessão

Skills do projeto são descobertas pelo Claude Code na próxima leitura de `.claude/skills/`.
**As 21 skills novas + a orchestrator exigem reiniciar a sessão do Claude Code** para
aparecerem na lista de skills invocáveis. As 7 skills internas já estavam reconhecidas.

Comandos slash: as skills do `awesome-gamedev-agent-skills` e do `roblox-game` são
invocáveis por nome de skill. O `impeccable` é `user-invocable` e usa
`/impeccable <comando>`.
