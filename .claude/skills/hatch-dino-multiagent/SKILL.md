---
name: hatch-dino-multiagent
description: >
  Coordenação multi-agente do Hatch Dino: distribui trabalho entre agentes paralelos
  (Claude Code, Codex, agentes internos), consolida resultados e atualiza a memória
  compartilhada. Use quando uma tarefa exigir mais de um agente ou quando for necessário
  consolidar o trabalho de agentes paralelos.
---

# Hatch Dino — Multi-Agent Coordination

Coordenação de múltiplos agentes trabalhando em paralelo no Hatch Dino.
Garante que o trabalho distribuído seja consolidado de forma consistente.

## Regra permanente: Sincronizar CHATGPT_CONTEXT.md

**Ao finalizar cada etapa importante de desenvolvimento**, atualize `reports/CHATGPT_CONTEXT.md`.
Este arquivo é o ponto de entrada para sessões de ChatGPT e Codex que precisam entender
o projeto rapidamente — ele deve estar sempre atualizado.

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
- **Somente o coordenador consolida** — quando múltiplos agentes trabalham em paralelo,
  apenas o agente coordenador atualiza `CHATGPT_CONTEXT.md` para evitar conflitos.
- Claude e Codex devem consultar este arquivo antes de iniciar novas tarefas.

## Antes de distribuir trabalho

1. **Consulte a memória:**
   - `docs/memory/PROJECT_MEMORY.md` — índice
   - `docs/memory/CURRENT_STATE.md` — status, testes, blockers
   - `docs/memory/KNOWN_ISSUES.md` — bugs que podem afetar o trabalho
   - Outros arquivos sob demanda (DECISIONS, GAME_DESIGN, ARCHITECTURE, ROADMAP)

2. **Classifique a tarefa** para determinar quantos agentes são necessários:
   - **Simples** (um domínio, sem conflitos) → 1 agente
   - **Média** (dois domínios, ex: backend + teste) → 2 agentes em paralelo
   - **Complexa** (múltiplos domínios, ex: feature nova + testes + UI) → até 3 agentes

3. **Defina contratos de comunicação:**
   - Interfaces entre módulos (nomes de funções, tipos, eventos)
   - Ordem de execução (agente A termina antes de B começar?)
   - Quem é o coordenador responsável pela consolidação

## Distribuição de agentes

### Tipos de tarefa e agentes recomendados

| Tipo | Agente sugerido | Modelo | Quando |
|------|----------------|--------|--------|
| Gameplay/backend | Sonnet | Sonnet | Serviços, batalha, economia, persistência |
| UI/frontend | Sonnet | Sonnet | Telas, componentes, theming |
| Testes | Sonnet | Sonnet | Novos specs, fix de testes existentes |
| Auditoria | Opus (ou Sonnet) | Opus | Security, performance, arquitetura |
| Documentação | Sonnet | Sonnet | GDD, CHANGELOG, memória |

### Atribuição

- Cada agente recebe: objetivo, escopo (arquivos/pastas), critérios de conclusão,
  dependências de outros agentes e a memória relevante.
- **Não carregue a memória completa** — apenas os arquivos relevantes à tarefa do agente.
- Cada agente reporta: o que fez, o que mudou, blockers encontrados.

## Consolidação

### O coordenador faz:

1. **Revisa os resultados** de todos os agentes paralelos.
2. **Resolve conflitos** — quando dois agentes modificam o mesmo arquivo:
   - A arquitetura e os contratos definidos vencem.
   - Se não houver contrato claro, priorize a solução mais simples e consistente.
3. **Atualiza a memória compartilhada:**
   - `docs/memory/CURRENT_STATE.md` — estado atualizado
   - `docs/memory/DECISIONS.md` — novas decisões
   - `docs/memory/KNOWN_ISSUES.md` — bugs encontrados
   - `docs/memory/CHANGELOG.md` — o que mudou, por quê, por quem
4. **Atualiza `reports/CHATGPT_CONTEXT.md`** — o documento de contexto para sessões
   futuras de Claude e Codex.
5. **Executa o ciclo de validação** se a mudança afetou gameplay:
   - Lint (`stylua --check`, `selene`)
   - Testes (`lune`)
   - Playtest (Rojo → Studio MCP)

### O coordenador NÃO faz:

- Fazer o trabalho dos agentes (delega, não executa)
- Atualizar `src/` durante a consolidação (os agentes já fizeram)
- Publicar ou fazer commit sem aprovação

## Regras que valem sempre

- **Fonte de verdade é o disco.** `src/` no disco → Rojo → Studio.
- **Cliente é UI pura.** Servidor é autoridade de todo resultado de gameplay.
- **Não publique.** Não commit/push sem aprovação.
- **Não use DataStore de produção** para teste destrutivo.
- **Não altere autenticação KPA.**
- **Mudança com efeito jogável exige autotest** antes de ser declarada pronta.
- **Nunca inclua credenciais, tokens ou dados pessoais** em qualquer documento.

## Quando nenhuma skill serve

Se a tarefa não cabe em nenhuma categoria, leia `docs/ARCHITECTURE.md` e `docs/GDD.md`
para o contrato real do código, e informe ao usuário que a tarefa está fora do roteamento.
