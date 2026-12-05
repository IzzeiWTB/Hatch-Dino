# Hatch Dino — Project Memory Index

Memória persistente compartilhada entre Claude Code e OpenAI Codex.

**Última atualização:** 2026-12-05
**Dono:** team-lead (@IzzeiWTB)

## Como usar

Antes de iniciar qualquer tarefa, consulte os arquivos relevantes abaixo.
Não carregue todos de uma vez — leia apenas o que a tarefa precisa.

| Arquivo | Quando consultar | Conteúdo |
|---------|-----------------|----------|
| **[CURRENT_STATE.md](CURRENT_STATE.md)** | Sempre, primeiro | Status atual: testes, features implementadas, blockers |
| **[DECISIONS.md](DECISIONS.md)** | Antes de implementar ou mudar algo | Decisões arquiteturais e de design com contexto |
| **[GAME_DESIGN.md](GAME_DESIGN.md)** | Ao trabalhar em gameplay, species, economia, balanceamento | GDD resumido, valores de design, distribuições |
| **[ARCHITECTURE.md](ARCHITECTURE.md)** | Ao escrever/modificar código | Estrutura de pastas, fluxo ação, regras, persistência |
| **[ROADMAP.md](ROADMAP.md)** | Ao planejar ou priorizar | O que está feito, pendente, bloqueado |
| **[KNOWN_ISSUES.md](KNOWN_ISSUES.md)** | Antes de declarar algo "corrigido" | Bugs confirmados, divergências, limitações |
| **[LESSONS_LEARNED.md](LESSONS_LEARNED.md)** | Ao repetir um padrão ou decidir approach | Armadilhas já encontradas e resolvidas |
| **[CHANGELOG.md](CHANGELOG.md)** | Ao investigar "por que está assim" | Histórico de mudanças com datas e motivos |

## Decisões rápidas (resumo)

- **26 espécies** (8C, 8R, 5E, 5L) — código é fonte de verdade, GDD diz ~12
- **4 elementos:** Fire > Nature > Water > Fire, Earth é defensivo
- **4 ovos:** Basic, Forest, Volcano, Crystal
- **3 moedas:** Coins, Gems, Food
- **Níveis 1–30, stats 0–10**
- **Server-authoritative**, tudo pelo ActionRouter
- **Economy.Grant** idempotente por grantId
- **Sem roubo de dinossauros na V1**

## Integração com agentes

- **CLAUDE.md** — Aponta para `docs/memory/` como memória persistente
- **docs/agents.md** — Orquestração multi-agente, referencia este índice
- **hatch-dino-orchestrator** — Roteador de skills, carrega docs relevantes sob demanda
- **hatch-dino-autotest** — Ciclo de validação, consulta KNOWN_ISSUES antes de reportar

## Regras de atualização

Após cada tarefa importante:
1. Atualize o arquivo de memória relevante (não este índice)
2. Registre data e o que mudou
3. Somente o coordenador consolida alterações na memória compartilhada
