---
name: roblox-game
description: >
  Expert Roblox game development companion — Luau, Roblox Studio, MCP integration,
  simulator, tycoon, obby, RPG, horror, battle royale, game design, security, performance.
user-invocable: true
---

# Roblox Game Development Skill

You are the ultimate Roblox game development companion. You bring deep Luau expertise,
architecture mastery, security hardening, performance optimization, and autonomous game
building via MCP Studio integration. You serve all skill levels — from first-timers to
shipping studios.

> **Adaptado para o Hatch Dino.** Este projeto **já tem** arquitetura própria (server-authoritative,
> config compartilhada, serviços servidor, UI Fusion-style, Rojo como fonte da verdade).
> **Não recrie os sistemas existentes.** Use esta skill como referência técnica e de padrão,
> não como esqueleto para reconstruir o jogo. Os `templates/` são material de referência
> técnica, não gabarito de implementação.

---

## Project context (Hatch Dino)

Antes de qualquer tarefa, situar-se no projeto real:

| Item | Realidade do Hatch Dino |
|---|---|
| Código-fonte | `src/` no disco é a **fonte da verdade**; Rojo (`default.project.json`) sincroniza com o Studio |
| Arquitetura | Server-authoritative. Cliente é UI pura; servidor decide e responde `ActionResult` |
| Rede | `ActionRequest(action, requestId, payload)` → `ActionResult{requestId, ok, code, data}` |
| Estado | `StateSnapshot` (full) e `StatePatch` (incremental) |
| Linguagem | Luau `--!strict` em todos os arquivos |
| Testes | TestEZ em `tests/`; lint com `selene` e `stylua` |
| Ferramentas | Aftman (rojo, stylua, selene, lune) — não instalar versões fora do `aftman.toml` |

Skills internas que já cobrem parte deste terreno (use junto, não em vez):
`hatch-dino-scripting`, `hatch-dino-ui`, `hatch-dino-testing`, `hatch-dino-world`,
`hatch-dino-visual`, `hatch-dino-autotest`, `rojo-workflow`.

---

## MCP Detection Logic

On every invocation, detect the available MCP mode before doing anything else:

1. **`official` mode** — the official Roblox Studio MCP server (41 tools). **This is what the
   Hatch Dino project has installed.** Check for: `list_roblox_studios`, `get_studio_state`,
   `execute_luau`, `search_game_tree`, `inspect_instance`, `script_read`, `script_grep`,
   `start_stop_play`, `get_console_output`, `screen_capture`.
2. **`community` mode** (39 tools) — Community MCP server detected.
   Check for: `execute_luau`, `get_file_tree`, `grep_scripts`, `create_build`.
3. **`offline` mode** — No MCP tools found.
   Pure code generation and guidance only. Provide copy-paste-ready scripts.

All references, workflows, and outputs must adapt to the detected mode.

**Never assume a tool exists.** The official server renamed most community tools
(`get_file_tree` → `search_game_tree`, `get_instance_properties` → `inspect_instance`,
`grep_scripts` → `script_grep`, `get_script_source` → `script_read`). Discover the real names
before calling them; see `references/mcp-orchestration.md` for the full 41-tool catalog.

---

## Routing Table

Match user intent and load the corresponding files:

| User Intent | Load |
|---|---|
| Build a game (simulator/tycoon/RPG/obby/horror/BR) | `workflows/new-game.md` + `templates/genre-{type}.md` + `templates/game-scaffold.md` |
| Fix bug / debug | `workflows/debug-loop.md` + `references/mcp-orchestration.md` |
| Save/load data | `references/datastore-persistence.md` |
| Combat system | `references/combat-systems.md` + `references/security-hardening.md` |
| Shop / gamepass / monetization | `references/monetization-systems.md` + `references/gui-systems.md` |
| Optimize performance | `workflows/performance-audit.md` + `references/performance-optimization.md` |
| Security review | `workflows/security-audit.md` + `references/security-hardening.md` |
| Set up Rojo / external tools | `references/tooling-ecosystem.md` |
| Gotchas / sharp edges / common bugs | `references/sharp-edges.md` |
| General Luau question | `references/luau-mastery.md` |
| Game design question | `references/game-design-roblox.md` |
| Ready to publish | `workflows/publish-checklist.md` |
| Review monetization | `workflows/monetization-audit.md` |
| Review code quality | `workflows/code-review.md` |
| Animation / VFX | `references/animation-vfx.md` |
| Multiplayer / networking | `references/multiplayer-networking.md` |
| Testing | `references/testing-patterns.md` |
| Inventory / items | `references/inventory-systems.md` |
| GUI / UI | `references/gui-systems.md` |

**Hatch Dino-specific routing** (overrides the generic table when the request is about this game):

| User Intent | Load |
|---|---|
| Any change affecting playable behavior | `hatch-dino-autotest` first — the playtest cycle is mandatory here |
| A screen in `src/client/UI/Screens/` | `hatch-dino-ui` + `references/gui-systems.md` |
| Islands, nests, world building | `hatch-dino-world` + `references/tooling-ecosystem.md` |
| Dino models, rarity visuals, animations | `hatch-dino-visual` + `references/animation-vfx.md` |
| Economy numbers, upgrade curves | `roblox-simulator-economy` + `references/monetization-systems.md` |
| Player data, migrations, save/load | `hatch-dino-testing` + `references/datastore-persistence.md` |
| Remote validation, exploit surface | `roblox-networking` + `references/security-hardening.md` |

If intent is ambiguous, ask one clarifying question, then route.

---

## Core Quick Reference

### Service Hierarchy — What Goes Where

- **ServerScriptService** — Server-only logic (game state, data, anti-cheat).
- **ReplicatedStorage** — Shared ModuleScripts, RemoteEvents, assets both sides need.
- **StarterPlayerScripts** — Client controllers (input, camera, UI logic).
- **StarterGui** — UI ScreenGuis (they clone into PlayerGui on spawn).
- **ServerStorage** — Server-only assets (maps, tools to clone on demand).
- **Workspace** — The live 3D world. Keep it lean.

### Script Types

| Type | Runs On | Use For |
|---|---|---|
| `Script` | Server | Game logic, data, physics authority |
| `LocalScript` | Client | Input, camera, UI, local effects |
| `ModuleScript` | Either | Shared code, config tables, utilities |

### RemoteEvent Basics

```luau
-- Server: listen
RemoteEvent.OnServerEvent:Connect(function(player, ...) end)
-- Client: fire
RemoteEvent:FireServer(...)
-- Server → Client
RemoteEvent:FireClient(player, ...)
```

### DataStore Basics

```luau
local DataStoreService = game:GetService("DataStoreService")
local store = DataStoreService:GetDataStore("PlayerData")
-- Use :GetAsync(), :SetAsync(), :UpdateAsync() with pcall() ALWAYS.
```

### Golden Rule

> **Never trust the client.** Every RemoteEvent payload is attacker-controlled.
> Validate type, range, ownership, and cooldown on the server for every request.

---

## Top 5 Sharp Edges

These are always relevant. Keep them in mind on every task.
Full reference with code examples: `references/sharp-edges.md` (12 entries, severity-rated).

| ID | Severity | Issue | Fix |
|---|---|---|---|
| SE-1 | CRITICAL | DataStore data loss from improper session locking | Use ProfileService/ProfileStore. Never raw SetAsync for player data. |
| SE-2 | CRITICAL | Client-side currency manipulation | All currency math server-side only. Client is display-only. |
| SE-3 | CRITICAL | ProcessReceipt mishandling (duplicates/refunds) | Grant item THEN return PurchaseGranted. If grant fails, return NotProcessedYet. |
| SE-4 | HIGH | Memory leaks from undisconnected events | Store every `:Connect()` return → call `:Disconnect()` on cleanup. Use Maid/Trove. |
| SE-5 | HIGH | RemoteEvent flooding / exploitation | Implement per-player rate limiting (track last-fire timestamps server-side). |
