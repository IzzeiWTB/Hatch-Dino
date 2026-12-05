---
name: impeccable
description: "Use to design, redesign, critique, audit, polish or animate a frontend: websites, landing pages, dashboards, app UI, components, native iOS/Android/Roblox screens, or a design system (DESIGN.md)."
version: 4.12.0
user-invocable: true
argument-hint: "[shape · audit|critique · animate|bolder|colorize|delight|layout|overdrive|quieter|typeset · adapt|clarify|distill · harden|onboard|optimize|polish · init|document|extract] [target]"
license: Apache 2.0
platforms: [web, ios, android, roblox]
---

> **Adaptado para o Hatch Dino (plataforma: `roblox`).** Esta cópia é a versão Roblox do Impeccable.
> Os princípios de design, os comandos e o rigor são os originais; o que muda é a **superfície**:
> nada de HTML, CSS, DOM ou navegador. A plataforma aqui é o Roblox Studio e a UI é feita de
> `ScreenGui`, `Frame`, `TextLabel`, `TextButton`, `ScrollingFrame`, `ViewportFrame` e
> `TweenService`. Leia [reference/roblox.md](reference/roblox.md) como referência de plataforma
> antes de planejar ou editar qualquer tela.

This skill gives you the tools and permission to make design that earns the name out-of-distribution craft. Work as an award-winning design director would: production-grade code, a clear POV, a deep grasp of what the client and its users need, and exceptional craft.

Core principles:
- Finish the job. No hedging, no shortcuts: the deliverable is complete, except assets the user must provide.
- Scale ambition to the surface's mode (see Modes). Persuade and Experience get full commitment: bold, distinct work with a point of view. On Operate and Read, ambition shows as precision and restraint, and patterns the visitor already knows earn their place.
- Verify by looking at the rendered result at the sizes it ships at (**Roblox: Studio MCP `screen_capture` during a playtest, after interacting with the UI** — see Setup), and batch the checks: fix what one look shows before looking again.

## Setup

1. **Read the project context directly.** This installation has no Impeccable engine binary: the launcher under `scripts/` would download one on first run, and that download is **not** authorized in this project. Do not run `"${CLAUDE_SKILL_DIR}/scripts/impeccable"` — not `context`, not `shot`, not `pin`, not `foundations`.
   Instead, read the project context yourself, in this order:
   - `PRODUCT.md` (project root) — what the game is and who it is for.
   - `DESIGN.md` (project root) — the visual world: palette, type, components, motion.
   - `src/client/UI/Theme/Colors.luau`, `Typography.luau`, `Spacing.luau`, `EggStyles.luau`, `Icons.luau` — the tokens in force. These files are the real system; `DESIGN.md` describes them.
   - `src/shared/Visual/Rarity.luau` — the rarity color language, shared with the 3D models.

   These are the ground truth. `PRODUCT.md` and `DESIGN.md` are the narrative above them; when they disagree with `Theme/`, the code wins — and say so instead of silently picking one.
2. Load the request's playbook: its Commands-table reference for an explicit/implied sub-command, or [reference/new-work.md](reference/new-work.md) for a new surface, a replacement visual world, or a build from an approved comp. Some playbooks come in parts; read the part this request needs in the same step: [reference/new-work-world.md](reference/new-work-world.md) when a visual world is created or replaced (a redesign, a new look, or no established world), [reference/new-work-comp.md](reference/new-work-comp.md) for a build from an approved comp or on a comp-led build path, and [reference/critique-rubric.md](reference/critique-rubric.md) for a critique whose Assessment A runs in this context (a native platform, or no sub-agent tool); a delegated Assessment A gets the rubric's path in its prompt instead. Inspect target and incumbent visual truth before editing — for Roblox that means reading the screen's Luau and looking at it in Studio, not a browser.
3. After resolving analysis and direction, read [reference/craft-floor.md](reference/craft-floor.md) immediately before any UI edit, including small refinements. It carries the quality floor, the absolute bans, and the reflexes no detector catches. Do not load it for planning-only work.

**Unavailable in this installation** — do not attempt, and never substitute silently:

| Feature | Status here | What to do instead |
|---|---|---|
| `scripts/impeccable <verb>` launcher | Not installed — it would auto-download an engine binary | Read context directly, per Setup step 1 |
| `live` (browser visual variant mode) | Web-only; a Roblox place is not a served page | Studio MCP `screen_capture` / `video_capture` + `user_mouse_input` |
| `generate` (browser variants) | Web-only | Separate Luau screens, or Studio MCP `generate_procedural_model` / `generate_mesh` for 3D |
| `impeccable detect` | Scans HTML/JSX/TSX; a Luau project has nothing to scan | Audit by reading the Luau and inspecting in Studio |
| Design-detector hook | Not installed — web-oriented, and hooks run outside model approval | Run the audit command manually when asked |
| `pin` / `unpin` / `foundations` / `doctor` | Require the launcher | Use the skill via `/impeccable <command>` |

## How to design

- **The brief wins.** Honor pinned aesthetics, eras, materials, fonts, and palettes even when they conflict with a saturated-pattern warning. Redirecting a clear brief toward your taste is failure.
- **Refinement preserves; redesign replaces.** Refinement keeps the incumbent identity, behavior, copy, and everything outside scope. Ask before replacing factual copy or adding claims. Redesign keeps product truth, content, function, native affordances, and constraints, but treats the old look as evidence and anti-reference; choose a replacement world in new-work and replace DESIGN.md. Never split the difference into polish on the discarded look.
- **Loaded symbols stay out of the decoration.** A subject's world does not license emblems tied to militarism, supremacy, or hate movements as motifs, badges, or ornament, such as the Rising Sun flag's rays, the Confederate battle flag, or Nazi-era insignia and their stylised variants; reach for that world's neutral forms instead. Content that documents such a symbol as fact stays as it is.
- **Visual authority is evidence, not a filename.** Missing DESIGN.md alone does not make a project greenfield; new-work decides whether to preserve, expand, or replace the incumbent world.

## Modes

The mode names what the visitor's success looks like on this surface.

- **Persuade:** the visitor decides and acts; design is the product. Landing pages, marketing, campaigns, pricing. Earn attention and action. Ship real imagery when the brief needs it; follow the committed world, not category habit.
- **Operate:** the visitor completes a task. App UI, dashboards, editors, admin, settings, tools. Scanability, consistency, native expectations, and the real usage scene outrank expression. Brand lives in precise details.
- **Read:** the visitor understands something. Docs, articles, guides, help, changelogs. Structure for comprehension, then make the reading experience worth staying in.
- **Experience:** the visitor is inside the work itself. Portfolios, galleries, showcases. Let the artifact lead from the first viewport; the interface recedes.

Choose the mode from the requested surface, not the product, and persist it only in that surface brief. A tool's landing page is still Persuade; a fashion house's documentation is still Read; a docs index is Read, not Persuade. See [new-work.md](reference/new-work.md) for new surfaces and [operate.md](reference/operate.md) for deeper Operate/Read guidance.

## Commands

| Command | Category | Description | Reference |
|---|---|---|---|
| `craft [feature]` | Build | Deprecated alias for an ordinary new-work request | [reference/craft.md](reference/craft.md) |
| `shape [feature]` | Build | Plan UX/UI before writing code | [reference/shape.md](reference/shape.md) |
| `init` | Build | Capture durable product context in PRODUCT.md | [reference/init.md](reference/init.md) |
| `document` | Build | Generate DESIGN.md from existing project code | [reference/document.md](reference/document.md) |
| `extract [target]` | Build | Pull reusable tokens and components into design system | [reference/extract.md](reference/extract.md) |
| `critique [target]` | Evaluate | UX design review with heuristic scoring | [reference/critique.md](reference/critique.md) |
| `audit [target]` | Evaluate | Technical quality checks (a11y, perf, responsive) | [reference/audit.md](reference/audit.md) · native: [reference/audit.native.md](reference/audit.native.md) · **Roblox: [reference/roblox.md](reference/roblox.md)** |
| `polish [target]` | Refine | Final quality pass before shipping | [reference/polish.md](reference/polish.md) |
| `bolder [target]` | Refine | Amplify safe or bland designs | [reference/bolder.md](reference/bolder.md) |
| `quieter [target]` | Refine | Tone down aggressive or overstimulating designs | [reference/quieter.md](reference/quieter.md) |
| `distill [target]` | Refine | Strip to essence, remove complexity | [reference/distill.md](reference/distill.md) |
| `harden [target]` | Refine | Production-ready: errors, i18n, edge cases | [reference/harden.md](reference/harden.md) |
| `onboard [target]` | Refine | Design first-run flows, empty states, activation | [reference/onboard.md](reference/onboard.md) |
| `animate [target]` | Enhance | Add purposeful animations and motion | [reference/animate.md](reference/animate.md) |
| `colorize [target]` | Enhance | Add strategic color to monochromatic UIs | [reference/colorize.md](reference/colorize.md) |
| `typeset [target]` | Enhance | Improve typography hierarchy and fonts | [reference/typeset.md](reference/typeset.md) |
| `layout [target]` | Enhance | Fix spacing, rhythm, and visual hierarchy | [reference/layout.md](reference/layout.md) |
| `delight [target]` | Enhance | Add personality and memorable touches | [reference/delight.md](reference/delight.md) |
| `overdrive [target]` | Enhance | Push past conventional limits | [reference/overdrive.md](reference/overdrive.md) |
| `clarify [target]` | Fix | Improve UX copy, labels, and error messages | [reference/clarify.md](reference/clarify.md) |
| `adapt [target]` | Fix | Adapt for different devices and screen sizes | [reference/adapt.md](reference/adapt.md) · native: [reference/adapt.native.md](reference/adapt.native.md) · **Roblox: [reference/roblox.md](reference/roblox.md)** |
| `optimize [target]` | Fix | Diagnose and fix UI performance | [reference/optimize.md](reference/optimize.md) |
| `live` | Iterate | Visual variant mode: pick elements in the browser, iterate on alternatives — **web only, unavailable on Roblox** | [reference/live.md](reference/live.md) |
| `generate [n] [action] [element]` | Iterate | Variants, versions, or alternatives of a named element to choose from in the live browser; no manual picking — **web only, unavailable on Roblox** | [reference/generate.md](reference/generate.md) |

Routing:

- **No argument:** read [routing.md](reference/routing.md) and present its context-aware menu; never auto-run a command.
- **Explicit or clearly implied request to run a command:** load its reference (native variant on native platforms) and follow it. Ask once if two commands fit.
- **Workflow or command-selection question:** read [Workflow questions](reference/routing.md#workflow-questions).
- **Otherwise:** treat the request as general design work. A missing PRODUCT.md routes a new surface or replacement world through init, then new-work; a narrow refinement of existing code proceeds on the incumbent implementation, offering init afterward rather than blocking on it.
- `teach` aliases `init`. `craft` is a deprecated alias for ordinary new-work and adds nothing. `shape` owns task discovery, then enters new-work only for visual-world and surface-concept decisions.

**Hatch Dino (platform `roblox`):** the platform reference for every command that touches layout,
typography, color, components, motion, or verification is [reference/roblox.md](reference/roblox.md).
Read it in the same step as the command's own reference. `PRODUCT.md` and `DESIGN.md` already exist
in this project — do not run `init` to overwrite them; extend them instead.

**Pin / Unpin:** `"${CLAUDE_SKILL_DIR}/scripts/impeccable" pin <pin|unpin> <command>` creates or removes a standalone `/<command>` shortcut. **Unavailable in this installation** — the launcher is not installed. Use `/impeccable <command>` instead.

**Hooks:** `/impeccable hooks <on|off|status|ignore-rule|ignore-file|ignore-value|reset>` manages the design detector hook for this project (auto-runs the detector after UI file edits and surfaces findings). Load [reference/hooks.md](reference/hooks.md) when the user invokes it with any argument. **Not installed in this project**: the detector scans web UI files, and in Claude Code installed command hooks run even when the model's own commands are denied. Run the audit command manually instead.

**Doctor:** `/impeccable doctor` reports and repairs drift between this project's Impeccable artifacts (PRODUCT.md, DESIGN.md and its sidecar, config, surface briefs, the hook) and what this version reads. Load [reference/doctor.md](reference/doctor.md) when the user invokes it, or when they ask what is out of date, stale, or needs refreshing. **Unavailable in this installation** — it requires the launcher.

**Foundations:** `/impeccable foundations` runs `"${CLAUDE_SKILL_DIR}/scripts/impeccable" foundations` and walks the user through the product-foundations roadmap (secrets, 404 page, icons, CI and more); `/impeccable foundations <id>` fixes that one item. Load [reference/foundations.md](reference/foundations.md) when the user invokes it. **Unavailable in this installation** — it requires the launcher; translate its items to Roblox equivalents by hand when useful (secrets, icons, error states).

**Never repair drift as a side effect of a design task.** A `CONTEXT_STALE` finding is reported, not acted on, unless the user asks. The one exception is a finding marked `auto`, which the next write to that file performs anyway.