# HATCH DINO — ORQUESTRAÇÃO MULTI-AGENTE

Quero que você atue como líder de uma equipe de desenvolvimento de jogos Roblox.

Utilize o recurso Agent Teams do Claude Code para distribuir o desenvolvimento do Hatch Dino entre agentes especializados.

Não quero apenas que você simule diferentes profissionais na mesma conversa. Quero que crie agentes independentes, com responsabilidades separadas, modelos adequados e tarefas coordenadas.

## 1. LIDERANÇA

Você será o Team Lead e deverá utilizar Opus, caso esteja disponível.

Suas responsabilidades:
- Definir a arquitetura geral.
- Planejar os sistemas.
- Criar as tarefas.
- Delegar atividades.
- Definir contratos de comunicação entre módulos.
- Acompanhar o trabalho dos agentes.
- Resolver conflitos técnicos.
- Integrar os sistemas.
- Fazer a revisão final.

Não delegue todas as decisões arquiteturais aos agentes.

## 2. CRIAR OS AGENTES

Crie quatro agentes especializados:

### AGENTE 1 — GAMEPLAY & BACKEND
Modelo: Sonnet.

Responsável por:
- Economia.
- Coins, Gems e Food.
- Sistema de ovos.
- Incubação e probabilidades.
- Inventário.
- Dinossauros.
- Alimentação e XP.
- Produção de moedas.
- DataStoreService.
- Salvamento e carregamento.

Deve trabalhar nos módulos de servidor e configurações compartilhadas que forem definidos na arquitetura.

### AGENTE 2 — UI/UX & FRONTEND
Modelo: Sonnet.

Responsável por:
- HUD.
- Menu principal.
- Inventário.
- Interface de incubação.
- Interface de alimentação.
- Loja.
- Interface de upgrades.
- Interface de batalha.
- Ranking.
- Animações.
- Responsividade para PC e celular.

Sua responsabilidade é entregar interfaces visualmente profissionais, funcionais e conectadas aos sistemas reais.

Não deve criar sistemas de economia ou modificar diretamente a lógica do servidor.

### AGENTE 3 — BATTLE SYSTEM
Modelo: Sonnet.

Responsável por:
- Atributos dos dinossauros em batalha.
- Elementos.
- Vantagens e desvantagens.
- Habilidades.
- Sistema de turnos.
- Inteligência artificial de NPCs.
- Arena.
- Vitória e derrota.
- Recompensas.
- Preparação para futuras batalhas PvP.

Deve respeitar o modelo de dados dos dinossauros definido pelo líder.

### AGENTE 4 — QA & SECURITY
Modelo: Haiku, quando adequado, ou Sonnet para análises complexas.

Responsável por:
- Encontrar bugs.
- Verificar erros de integração.
- Revisar segurança.
- Identificar falhas de DataStore.
- Verificar duplicações de recompensas.
- Auditar RemoteEvents.
- Verificar validações no servidor.
- Testar interfaces.
- Revisar possíveis exploits.
- Criar relatórios de problemas.

Este agente deve inicialmente trabalhar em modo somente leitura. Não poderá modificar os arquivos de outros agentes sem autorização do líder.

## 3. REGRAS DE COLABORAÇÃO

Os agentes precisam trabalhar de maneira coordenada.

Obrigatório:

- Cada agente deve possuir responsabilidades bem definidas.
- Não permitir que dois agentes editem o mesmo arquivo simultaneamente.
- Definir as interfaces entre os módulos antes da implementação.
- Compartilhar informações técnicas relevantes.
- Respeitar as decisões arquiteturais do líder.
- Avisar o líder quando houver dependências ou bloqueios.
- Não duplicar funcionalidades.
- Não criar sistemas incompatíveis entre si.

Antes de implementar, o líder deve criar um documento central de arquitetura com os contratos entre os sistemas.

## 4. ORDEM DO TRABALHO

FASE A — PLANEJAMENTO

Todos os agentes devem analisar o projeto e apresentar suas propostas.

Nenhum agente deve iniciar grandes modificações antes da aprovação da arquitetura.

FASE B — DEFINIÇÃO DAS RESPONSABILIDADES

O líder deverá definir:
- Estrutura de arquivos.
- Proprietário de cada módulo.
- Dependências.
- Interfaces de comunicação.
- Configurações compartilhadas.
- Critérios de conclusão.

FASE C — IMPLEMENTAÇÃO PARALELA

Os agentes poderão trabalhar simultaneamente nas áreas independentes.

O líder deverá acompanhar a evolução e resolver incompatibilidades.

FASE D — INTEGRAÇÃO

O líder deverá verificar se:
- O inventário conversa com a economia.
- Os ovos entregam dinossauros corretamente.
- Os ninhos utilizam os dinossauros reais do inventário.
- A produção alimenta a economia.
- A alimentação aumenta o XP.
- Os níveis alteram os atributos.
- As batalhas utilizam os atributos corretos.
- A interface exibe os dados reais.
- O salvamento preserva todo o progresso.

FASE E — AUDITORIA

O agente de QA deverá analisar os sistemas integrados e entregar um relatório.

O líder deverá resolver os problemas identificados e executar os testes finais.

## 5. CONTROLE DE QUALIDADE

Não considerar uma tarefa concluída apenas porque o código foi escrito.

Cada agente deverá apresentar:
- Arquivos criados.
- Arquivos modificados.
- Funcionalidades implementadas.
- Dependências.
- Testes realizados.
- Testes pendentes.
- Problemas encontrados.

O líder deverá conferir as entregas.

## 6. REGRAS DE PROTEÇÃO DO PROJETO

Antes de qualquer alteração:
- Verificar o estado do Git.
- Preservar alterações existentes.
- Não sobrescrever arquivos sem análise.
- Não editar arquivos pertencentes a outro agente.
- Não criar implementações duplicadas.
- Não fazer grandes alterações sem revisar as dependências.

Utilizar Git para controle de versões e, quando apropriado, worktrees para isolar atividades.

## 7. PRIMEIRA EXECUÇÃO

Neste primeiro momento, NÃO comece a programar todos os sistemas.

Crie os quatro agentes, distribua a análise inicial e peça que cada um apresente seu planejamento.

Depois, reúna os resultados e apresente:

1. Arquitetura geral.
2. Responsabilidades de cada agente.
3. Estrutura de pastas.
4. Dependências.
5. Ordem de desenvolvimento.
6. Estratégia de integração.
7. Riscos técnicos.

Depois da aprovação do planejamento, inicie a implementação por etapas.

O objetivo é que todos os agentes trabalhem como uma verdadeira equipe de desenvolvimento, enquanto você mantém o controle técnico e garante que o Hatch Dino seja um único jogo funcional, e não vários sistemas independentes.