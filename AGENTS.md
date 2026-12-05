# Hatch Dino — AGENTS.md (raiz)

Este arquivo é a porta de entrada para qualquer agente (Claude Code, OpenAI Codex, Codex CLI)
que trabalhe no Hatch Dino. Ele aponta para as instruções compartilhadas e a memória do projeto.

## Ordem de leitura recomendada

1. **Contexto rápido** — `reports/CHATGPT_CONTEXT.md`
   - Estado atual, features, bugs, prioridades, divergências.
   - Auto-contido: um agente externo entende o projeto lendo só este arquivo.

2. **Instruções para Claude Code** — `CLAUDE.md`
   - Estrutura do projeto, convenções, fluxo cliente-servidor, skills disponíveis.
   - Regra de atualização de `CHATGPT_CONTEXT.md` ao final de cada etapa importante.

3. **Coordenação de agentes** — `docs/agents.md`
   - Memória persistente detalhada (`docs/memory/`), histórico de mudanças.
   - Regras de orquestração, slash commands, CI.

4. **Memória compartilhada** — `docs/memory/PROJECT_MEMORY.md`
   - Índice dos arquivos de memória persistente.
   - Consulte apenas o relevante para a tarefa — não carregue tudo de uma vez.

## Skills do projeto

| Skill | Quando usar |
|-------|------------|
| `hatch-dino-orchestrator` | **Ponto de entrada.** Roteia para as skills mínimas necessárias. |
| `hatch-dino-multiagent` | Coordenação de múltiplos agentes paralelos. |
| `hatch-dino-autotest` | Ciclo obrigatório de validação e playtest. |
| `hatch-dino-scripting` | Convenções de código Luau. |
| `hatch-dino-testing` | Lint, testes, qualidade. |
| `hatch-dino-ui` | Interface do cliente. |
| `hatch-dino-visual` | Modelos 3D, animações, VFX. |
| `hatch-dino-world` | Mundo e ilhas. |
| `rojo-workflow` | Sincronização Rojo. |

## Regras que valem para todos os agentes

- **Fonte de verdade é o disco.** `src/` → Rojo → Studio. Nunca edite só no Studio.
- **Cliente é UI pura.** Servidor é autoridade de todo gameplay.
- **Não publique** o jogo. **Não faça commit/push** sem aprovação.
- **Não use DataStore de produção** para testes destrutivos.
- **Mudança com efeito jogável exige ciclo de autotest** antes de ser declarada pronta.
- **Atualize `reports/CHATGPT_CONTEXT.md`** ao finalizar cada etapa importante.
- **Sem credenciais, tokens ou dados pessoais** em qualquer documento.

## Links diretos

| Recurso | Caminho |
|---------|---------|
| Contexto rápido (para Codex/Claude externo) | `reports/CHATGPT_CONTEXT.md` |
| Instruções Claude Code | `CLAUDE.md` |
| Coordenação de agentes | `docs/agents.md` |
| Memória compartilhada (índice) | `docs/memory/PROJECT_MEMORY.md` |
| Arquitetura técnica | `docs/ARCHITECTURE.md` |
| Design do jogo | `docs/GDD.md` |
| Contexto de produto | `PRODUCT.md` |
| Direção visual | `DESIGN.md` |
| Skills disponíveis | `.claude/skills/` |
