# Hatch Dino — CLAUDE.md

## Visão geral

Hatch Dino é um simulador de incubação de dinossauros na Roblox. O jogador coleta ovos, choca dinossauros, atribui a ninhos para produção passiva de moedas e batalha contra NPCs. Construído em Luau (strict) com config compartilhada, serviços servidor e UI no cliente (Fusion-style).

## Memória persistente

Antes de iniciar qualquer tarefa, consulte os arquivos em `docs/memory/`.
Eles são a memória compartilhada entre Claude Code e OpenAI Codex — não confie apenas no contexto da sessão.

**Ordem de leitura:**
1. `docs/memory/CURRENT_STATE.md` — status atual, testes, blockers
2. `docs/memory/DECISIONS.md` — decisões relevantes para a tarefa
3. `docs/memory/KNOWN_ISSUES.md` — bugs que podem afetar o trabalho
4. Outros arquivos sob demanda (GAME_DESIGN, ARCHITECTURE, ROADMAP, LESSONS_LEARNED, CHANGELOG)

**Regras:**
- Não carregue todos os arquivos de uma vez — leia apenas o relevante.
- Após cada tarefa importante, atualize o arquivo de memória apropriado.
- Somente o coordenador consolida alterações na memória compartilhada.
- Não registre segredos, chaves de API, tokens ou dados de jogadores.

## Estrutura do projeto

```
src/
  client/
    Core/           -- Store, Net, Selectors, Format, Tween, Responsive
    Controllers/    -- NavigationController
    UI/
      Components/   -- Button, CurrencyPill, Create, Modal, Panel, Toast, Window, ...
      Screens/      -- HUD, Shop, Inventory, Hatch, Battle, DinoDex, ...
      Theme/        -- Colors, Icons, Spacing, Typography
    init.client.luau -- Entry point (LocalScript)
  server/
    init.server.luau -- Entry point
    Bootstrap.luau    -- Service loader (Init → Start)
    Net/              -- ActionRouter, Remotes, RateLimiter
    Services/         -- DataService, EconomyService, DinoService, IslandService, ...
    Battle/           -- Pure battle engine + NPC AI
    World/            -- IslandBuilder, NestView
    Data/             -- DataStoreAdapter, Migrations, PlayerData
  shared/
    Config/           -- Species, Eggs, Island, Battle, Skills, Economy, Strings
    Modules/          -- Stats, Schema, Signal, Guid, Rng
    Types/            -- Shared contracts
    Constants/        -- Actions, ErrorCodes, RemoteNames
```

## Convenções

- **Strict typing** (`--!strict`) em todos os arquivos
- `export type` para tipos públicos, `type` para internos
- `table.freeze()` em configs e outputs
- `table.clone()` antes de mutar estado compartilhado
- Tabs para indentação
- Comentários em português, nomes de variável em inglês
- Cliente puramente UI — sem lógica de gameplay
- Servidor é authority — cliente nunca confia no resultado antes de receber `ActionResult`

## Fluxo cliente-servidor

1. Cliente envia `ActionRequest(action, requestId, payload)` via RemoteEvent
2. ActionRouter valida: rate limit → requestId único → schema → isLoaded → fila por jogador
3. Handler executa e responde com `ActionResult { requestId, ok, code, data }`
4. Estado público replicado via `StateSnapshot` (full) e `StatePatch` (incremental)

## Ordem de prioridade das instruções

Quando duas fontes se contradisserem, resolva nesta ordem. A fonte de cima sempre vence.

1. **Restrições de segurança e autorizações do usuário** — as seções *Restrições* e *Regra de
   ouro* deste arquivo, mais as decisões explícitas do usuário na conversa.
2. **Instruções específicas do Hatch Dino** — este arquivo, `PRODUCT.md`, `DESIGN.md`,
   `docs/GDD.md`, `docs/ARCHITECTURE.md`.
3. **Arquitetura e contratos reais do código existente** — `src/`, `default.project.json`,
   `shared/Types.luau`, `shared/Constants/`. O código como ele está ganha de qualquer
   documentação.
4. **Skills personalizadas do Hatch Dino** — `hatch-dino-*` e `rojo-workflow`.
5. **Documentação oficial da Roblox e capacidades reais do MCP** — `list_roblox_skills` /
   `get_roblox_skill` e o catálogo de 41 ferramentas do Studio MCP.
6. **Skills externas especializadas** — `roblox-*`, `impeccable` (variante Roblox), `rpg`,
   `game-ai`, `game-feel`, `performance-optimization`, `level-design`, `audio-design`,
   `save-systems`, `create-game-assets`, `game-docs`.
7. **Referências gerais de game design** — `game-ui-ux` e congênere.

**Nenhuma skill externa autoriza uma ação proibida pelo usuário.** Quando uma skill externa
conflitar com a arquitetura atual, preserve a arquitetura atual e investigue antes de alterar.

## Skills disponíveis

### Roteador

- `hatch-dino-orchestrator` — **ponto de entrada.** Escolhe o conjunto mínimo de skills para
  cada tarefa. Use no começo de qualquer pedido novo sobre o projeto em que você não saiba
  quais skills abrir.

### Skills do Hatch Dino (personalizadas, prioridade 4)

- `hatch-dino-scripting` — Convenções de código Luau (use antes de escrever/alterar scripts)
- `hatch-dino-testing` — Lint e testes (use depois de mudanças)
- `hatch-dino-ui` — Interface (use antes de criar/alterar telas)
- `hatch-dino-visual` — Visuais e animações
- `hatch-dino-world` — Mundo e ilhas
- `rojo-workflow` — Sincronização Rojo
- `hatch-dino-autotest` — **Ciclo de autotest e playtest** (use depois de qualquer mudança que afete gameplay)

### Skills externas (prioridades 5–7)

| Área | Skills |
|---|---|
| Roblox técnico | `roblox-luau`, `roblox-networking`, `roblox-datastores`, `roblox-physics`, `roblox-characters`, `roblox-studio-workflow` |
| Roblox referência ampla | `roblox-game` (roteador + 16 referências + 7 templates + 8 workflows) |
| Interface e design | `impeccable` (**variante Roblox**), `roblox-ui`, `game-ui-ux` |
| Game design e gameplay | `rpg`, `game-ai`, `game-feel`, `level-design` |
| Economia e assets | `roblox-simulator-economy`, `create-game-assets`, `audio-design` |
| Persistência e performance | `save-systems`, `performance-optimization` |
| Documentação | `game-docs` |

Detalhes de origem, compatibilidade e conflitos: `reports/SKILLS_INVENTORY.md`.
Mapa de roteamento por tipo de tarefa: `reports/SKILLS_ROUTING.md`.

## Regra de ouro: Autotest obrigatório

**Sempre que houver alterações que afetem funcionalidades jogáveis**, execute o ciclo da skill `hatch-dino-autotest`:

```
Implementar → Lint + testes → Sincronizar (Rojo) → Play real
→ Inspecionar (console + screenshots + interação) → Diagnosticar → Corrigir → Repetir
```

Não declare algo como "corrigido" ou "funcionando" sem passar pelo playtest completo da skill.
Testes unitários passando **não** bastam. Não invente resultado de teste que não foi executado.

## Regra permanente: Sincronizar CHATGPT_CONTEXT.md

**Ao finalizar cada etapa importante de desenvolvimento**, atualize `reports/CHATGPT_CONTEXT.md`
para que Claude (Codex) e ChatGPT/Codex tenham um ponto de entrada único e atualizado.

O arquivo deve sempre refletir:
- Estado atual do projeto (testes, features, blockers)
- Funcionalidades implementadas e efetivamente testadas
- Decisões de game design e alterações arquiteturais
- Resultados de auditorias (Codex) e playtests
- Bugs corrigidos e pendentes
- Próximas prioridades
- Divergências entre agentes
- Bloqueios técnicos
- Data da última atualização

Regras:
- **Objetivo e autocontido** — um agente externo deve entender o projeto lendo apenas este arquivo + links.
- **Sincronizado com `docs/memory/`** — se houver divergência, a memória detalhada vence.
- **Sem credenciais ou dados pessoais.**
- **Somente o coordenador consolida** — evita conflitos entre agentes paralelos.
- Claude e Codex devem consultar este arquivo antes de iniciar novas tarefas.

## Build e sync

- **Rojo**: sincroniza `src/` com o Studio. O `default.project.json` define o mapeamento.
- **Wally**: gerencia dependências (`Wally.lock`, `Wally.toml`).
- Não altere instâncias no Studio diretamente — elas são perdidas no próximo sync do Rojo.
- Não edite `src/` pelo Studio MCP. Edite no disco e deixe o Rojo sincronizar.
- Após criar um módulo novo, reconecte o plugin Rojo (Disconnect → Connect) — módulos novos
  podem duplicar no place.

## Testes

- Lint: `selene src/`, `stylua --check src/`
- Unit tests: TestEZ (quando configurados)
- Playtest manual: skill `hatch-dino-autotest`
- Para E2E automatizado, consulte a skill `hatch-dino-testing`

## Restrições

- Não publique o jogo
- Não faça commit/push sem aprovação
- Não use DataStore de produção para testes destrutivos
- Não apague dados de jogadores
- Não altere autenticação KPA
- Não implemente novas funcionalidades durante sessões de correção
- Não rode o launcher do Impeccable (`scripts/impeccable`) — ele baixa um binário automaticamente.
  O Impeccable aqui é só método: leia `PRODUCT.md`, `DESIGN.md` e `impeccable/reference/roblox.md`
- Não use o modo `live` do Impeccable e não habilite os hooks dele — o jogo não é uma página web
- Não instale outro servidor MCP e não altere o Rojo ou a configuração do Studio MCP

