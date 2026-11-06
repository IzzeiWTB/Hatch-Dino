# PROJETO: HATCH DINO — DESENVOLVIMENTO COMPLETO NO ROBLOX STUDIO

Quero que você atue como um desenvolvedor sênior especializado em Roblox Studio, Luau, arquitetura de jogos multiplayer, sistemas de economia, simuladores, jogos de coleção e progressão.

Sua missão é desenvolver um jogo completo chamado **Hatch Dino!**, utilizando Roblox Studio e Luau.

Não quero apenas uma demonstração visual, um conjunto de scripts independentes ou um protótipo que parece funcionar. Quero um jogo funcional, organizado, seguro, escalável e preparado para receber futuras atualizações.

Você deve pensar como um desenvolvedor responsável por um jogo comercial publicado no Roblox.

---

# 1. CONCEITO DO JOGO

**Nome:** Hatch Dino!

**Gênero:** Dinosaur Simulator / Tycoon / Collection / Battle.

**Conceito:**

O jogador começa com uma pequena ilha pré-histórica e precisa construir seu próprio império de dinossauros.

Ele poderá comprar ovos, chocar dinossauros de diferentes raridades, colocá-los em ninhos para produzir moedas, alimentar suas criaturas para aumentar seus níveis, melhorar sua ilha e participar de batalhas contra outros dinossauros.

O objetivo é criar uma experiência viciante de coleção, evolução, construção, estratégia e competição.

O jogo deve possuir uma identidade visual própria, colorida, divertida, amigável e com aparência profissional.

Podemos utilizar como referências de gênero jogos como Dragon City, simuladores de coleção e jogos de construção de bases do Roblox, mas NÃO devemos copiar mapas, personagens, interfaces, nomes ou recursos protegidos de outros jogos.

---

# 2. ESCOPO DA PRIMEIRA VERSÃO — MVP

A primeira versão deve priorizar os seguintes sistemas:

1. Sistema de ilhas e bases.
2. Sistema de ovos e incubação.
3. Sistema de dinossauros e inventário.
4. Sistema de produção de moedas.
5. Sistema de alimentação e evolução.
6. Sistema de upgrades.
7. Sistema de batalhas contra NPCs.
8. Sistema básico de ranking.
9. Sistema de moedas e gemas.
10. Interface de usuário.
11. Tutorial inicial.
12. Salvamento e carregamento de progresso.

IMPORTANTE:

Não implementar o sistema de roubo entre jogadores nesta primeira versão.

Não implementar o sistema de cruzamento entre dinossauros nesta primeira versão.

Não implementar trading, clãs ou batalhas em tempo real inicialmente.

A arquitetura deve permitir que esses sistemas sejam adicionados futuramente sem precisar reconstruir todo o projeto.

---

# 3. SISTEMA DE ECONOMIA

O jogo deverá possuir três recursos principais.

## COINS — Moedas

Moeda principal e gratuita.

Utilização:
- Comprar ovos.
- Comprar alimentos.
- Construir ninhos.
- Melhorar estruturas.
- Expandir a ilha.
- Desbloquear melhorias.
- Comprar itens comuns.

Principal fonte de obtenção:
- Produção automática dos dinossauros.
- Missões.
- Batalhas.
- Recompensas.

## GEMS — Gemas

Moeda premium.

Utilização inicial:
- Comprar cosméticos exclusivos.
- Comprar efeitos visuais.
- Desbloquear opções de personalização.
- Comprar conveniências que não desequilibrem o jogo.

As gemas poderão ser adquiridas por recompensas ou futuramente por Robux.

Não criar mecânicas que permitam comprar resultados aleatórios pagos sem seguir integralmente as regras do Roblox.

Não tornar as gemas obrigatórias para evoluir os dinossauros.

## FOOD — Alimentos

Recurso utilizado para alimentar dinossauros e gerar experiência.

Utilização:
- Alimentação.
- Ganho de XP.
- Evolução de nível.

Obtenção:
- Missões.
- Recompensas.
- Batalhas.
- Compra com Coins.

Cada moeda deve ter uma finalidade clara.

Não criar moedas adicionais sem necessidade.

---

# 4. SISTEMA DE OVOS E INCUBAÇÃO

Criar inicialmente três categorias de ovos.

Exemplo:
- Basic Egg.
- Forest Egg.
- Volcano Egg.

Cada ovo deverá possuir:
- Preço.
- Lista de dinossauros possíveis.
- Probabilidades de obtenção.
- Tempo de incubação, quando aplicável.
- Identidade visual própria.

Criar inicialmente aproximadamente 12 espécies de dinossauros, distribuídas em quatro raridades:

- Common.
- Rare.
- Epic.
- Legendary.

As probabilidades precisam ser configuráveis em módulos centralizados.

Exibir as chances de obtenção ao jogador antes de abrir o ovo.

A lógica de sorteio deverá acontecer exclusivamente no servidor.

A obtenção de ovos aleatórios deverá utilizar Coins conquistadas dentro do jogo na primeira versão, sem venda direta ou indireta de tentativas aleatórias pagas com Robux.

Criar uma animação de abertura de ovos com:
- Ovo aparecendo na tela.
- Efeito de iluminação.
- Animação de rachadura.
- Revelação do dinossauro.
- Identificação da raridade.

A animação deve ser bonita, mas possuir opção de pular ou acelerar a apresentação.

---

# 5. SISTEMA DE DINOSSAUROS E INVENTÁRIO

Cada dinossauro deverá possuir um identificador único.

Não identificar dinossauros apenas pelo nome da espécie, pois um jogador poderá possuir vários exemplares da mesma espécie.

Cada criatura deverá possuir:

- ID único.
- Nome.
- Espécie.
- Raridade.
- Elemento.
- Nível.
- XP atual.
- HP.
- Ataque.
- Defesa.
- Velocidade.
- Produção de Coins por segundo.
- Mutação, caso exista.
- Experiência e atributos individuais.

Criar uma interface de inventário onde o jogador consiga:

- Visualizar seus dinossauros.
- Filtrar por raridade.
- Filtrar por elemento.
- Ordenar por nível.
- Consultar atributos.
- Selecionar um dinossauro.
- Alimentar.
- Visualizar seu nível.
- Consultar sua produção.
- Colocar e retirar dinossauros dos ninhos.

O sistema precisa impedir que o mesmo dinossauro seja colocado em vários ninhos ou em várias equipes simultaneamente, salvo regras explícitas que permitam isso.

---

# 6. SISTEMA DE ILHAS E BASE

Cada jogador terá sua própria ilha.

Ao entrar pela primeira vez, deverá receber uma ilha inicial com:

- Terreno.
- Área de construção.
- Alguns ninhos disponíveis.
- Área de incubação.
- Estrutura principal.
- Local para futuros upgrades.

Os dinossauros poderão ser colocados nos ninhos.

Cada ninho deverá:
- Possuir um espaço limitado.
- Mostrar o dinossauro colocado.
- Exibir a produção de moedas.
- Mostrar as moedas acumuladas ou a produção atual.
- Permitir retirar o dinossauro.

O jogador poderá melhorar sua ilha utilizando Coins.

Criar inicialmente:
- 6 espaços de ninhos.
- Melhorias de produção.
- Expansão de terreno.
- Melhorias visuais.
- Novos espaços de construção.

Toda compra deverá ser validada no servidor.

O sistema de ilhas precisa funcionar corretamente em servidores com vários jogadores, sem misturar os objetos e dados das bases.

---

# 7. PRODUÇÃO DE MOEDAS

Cada dinossauro colocado em um ninho produzirá uma quantidade específica de Coins por segundo.

A produção dependerá de:
- Espécie.
- Raridade.
- Nível.
- Melhorias aplicáveis.

Exemplo de balanceamento inicial:

- Common: produção baixa.
- Rare: produção intermediária.
- Epic: produção elevada.
- Legendary: produção muito elevada.

Os valores exatos deverão ser definidos em uma tabela de configuração.

A produção deve ser calculada pelo servidor.

Implementar também a possibilidade de acumular uma quantidade limitada de moedas enquanto o jogador estiver offline.

O cálculo offline deverá considerar:
- Último horário salvo.
- Tempo transcorrido.
- Produção por segundo.
- Limite máximo de horas offline.

Criar uma tela de recompensa ao retornar ao jogo, mostrando quanto o jogador acumulou.

Evitar que o jogador receba moedas duplicadas por falhas de conexão ou manipulação do cliente.

---

# 8. SISTEMA DE ALIMENTAÇÃO E EVOLUÇÃO

Criar um sistema em que o jogador possa alimentar seus dinossauros utilizando Food.

Na primeira versão, começar com um alimento básico.

Cada alimento deverá fornecer uma quantidade de XP.

O dinossauro deverá receber XP e subir de nível quando atingir a quantidade necessária.

O nível deverá aumentar atributos de batalha e proporcionar um bônus controlado de produção de Coins.

Criar uma curva de experiência progressiva.

Exemplo inicial:
- Nível 1 para 2: 20 XP.
- Nível 2 para 3: 35 XP.
- Nível 3 para 4: 55 XP.
- Nível 4 para 5: 80 XP.

Esses valores serão ajustáveis.

Criar uma interface de alimentação com:
- Modelo do dinossauro.
- Barra de XP.
- Nível atual.
- Próximo nível.
- Quantidade de Food.
- Botão para alimentar.

Criar animação visual quando o dinossauro subir de nível.

Não permitir evolução acima do nível máximo configurado.

O sistema deverá estar preparado para receber outros tipos de alimentos futuramente.

---

# 9. SISTEMA DE ELEMENTOS

Na primeira versão, utilizar quatro elementos:

- Fire.
- Water.
- Nature.
- Earth.

Cada elemento deverá possuir uma identidade visual e características próprias.

Criar relações de vantagem e desvantagem entre elementos.

Exemplo:
- Water é forte contra Fire.
- Fire é forte contra Nature.
- Nature é forte contra Water.
- Earth deverá possuir características defensivas.

Os multiplicadores de dano deverão ser configuráveis.

A estrutura deve permitir adicionar futuramente Electric, Shadow e outros elementos.

---

# 10. SISTEMA DE BATALHAS

A primeira versão deverá possuir batalhas contra NPCs.

O estilo de batalha será por turnos, inspirado no gênero de combate estratégico de Dragon City, mas com mecânicas e identidade próprias.

Cada jogador poderá montar uma equipe com três dinossauros.

Cada criatura possuirá:
- HP.
- Ataque.
- Defesa.
- Velocidade.
- Elemento.
- Habilidades.

O sistema de batalha deverá possuir:

1. Seleção da equipe.
2. Entrada na arena.
3. Apresentação dos adversários.
4. Definição da ordem dos turnos.
5. Seleção de ataques.
6. Cálculo de dano.
7. Animações de combate.
8. Atualização de HP.
9. Vitória ou derrota.
10. Distribuição de recompensas.

Cada dinossauro deverá ter pelo menos dois ataques:
- Ataque básico.
- Habilidade especial.

Também deverão existir ações defensivas.

O sistema deverá validar todos os ataques no servidor.

Criar uma inteligência artificial simples para os NPCs, escolhendo ações de acordo com os atributos e a situação da batalha.

As recompensas deverão incluir XP, Food e Coins, conforme o tipo de batalha.

Não permitir que o jogador altere seus atributos durante uma batalha.

Não permitir que clientes informem diretamente o resultado de uma batalha.

A arquitetura deverá permitir adicionar PvP futuramente.

---

# 11. SISTEMA DE RANKING

Criar inicialmente rankings independentes:

1. Battle Ranking: desempenho em batalhas.
2. Richest Players: quantidade de Coins acumuladas ou riqueza calculada.
3. Dino Collection: valor ou pontuação da coleção.
4. Battle Champions: melhores resultados de temporadas.

O ranking deverá possuir:
- Nome do jogador.
- Avatar.
- Posição.
- Pontuação.
- Atualização periódica.

Utilizar OrderedDataStore quando apropriado para rankings globais persistentes.

Não consultar o ranking global constantemente a cada atualização da interface.

Criar mecanismos de cache e atualizações periódicas para preservar o desempenho.

A pontuação deverá ser validada pelo servidor.

Deixar o sistema preparado para futuras temporadas competitivas.

---

# 12. INTERFACE E EXPERIÊNCIA DO JOGADOR

Criar uma interface profissional, bonita e intuitiva.

Referência estética:
- Mundo pré-histórico colorido.
- Cores vibrantes.
- Dinossauros fofos e carismáticos.
- Botões com ícones.
- Animações suaves.
- Cartões de raridade.
- Efeitos visuais para recompensas.

A interface deverá funcionar em PC e celular.

Criar os seguintes menus:

- Main Menu.
- My Island.
- Hatch.
- Inventory.
- Dino Details.
- Food.
- Upgrades.
- Battle Arena.
- Rankings.
- Shop.
- Settings.

No HUD principal, exibir:
- Coins.
- Gems.
- Food.
- Acesso ao inventário.
- Acesso aos ovos.
- Acesso às batalhas.
- Acesso à loja.

Não deixar a interface excessivamente poluída.

Utilizar componentes reutilizáveis e escaláveis.

Garantir que botões e textos tenham tamanhos adequados em telas menores.

---

# 13. TUTORIAL INICIAL

Criar um tutorial integrado à jogabilidade.

O jogador deverá aprender:

1. Como conseguir seu primeiro ovo.
2. Como abrir um ovo.
3. Como visualizar seu dinossauro.
4. Como colocar o dinossauro em um ninho.
5. Como receber Coins.
6. Como comprar melhorias.
7. Como alimentar seu dinossauro.
8. Como participar de uma batalha.

O tutorial deve ser curto e recompensar o jogador pela conclusão das etapas.

Não apresentar todas as informações de uma só vez.

---

# 14. SALVAMENTO E BANCO DE DADOS

Utilizar DataStoreService.

Criar um sistema centralizado de salvamento.

Salvar:
- Coins.
- Gems.
- Food.
- Dinossauros.
- Níveis.
- XP.
- Atributos.
- Ninhos ocupados.
- Melhorias.
- Expansões da ilha.
- Equipes de batalha.
- Progresso do tutorial.
- Estatísticas.
- Configurações do jogador.

Utilizar um identificador único por jogador e por dinossauro.

Implementar:
- Carregamento de dados ao entrar.
- Salvamento periódico.
- Salvamento ao sair.
- Tratamento de erros.
- Tentativas controladas em caso de falha.
- Proteção contra operações simultâneas indevidas.
- Versionamento do formato dos dados.

Não depender apenas do evento PlayerRemoving para salvar o progresso.

Não armazenar informações importantes exclusivamente no cliente.

---

# 15. ARQUITETURA DO PROJETO

Organizar o projeto de maneira profissional.

Antes de criar os scripts, analisar a estrutura atual do Roblox Studio.

Não sobrescrever arquivos ou sistemas existentes sem verificar sua finalidade.

Propor uma estrutura semelhante a:

ReplicatedStorage
- Shared
  - Config
  - Modules
  - Constants
- Remotes
- Assets

ServerScriptService
- Server
- Services
  - DataService
  - EconomyService
  - DinoService
  - EggService
  - IslandService
  - ProductionService
  - FoodService
  - BattleService
  - RankingService

StarterPlayer
- StarterPlayerScripts
  - Controllers

StarterGui
- MainUI
- InventoryUI
- HatchUI
- BattleUI
- ShopUI

Workspace
- Map
- Islands
- EggAreas
- BattleArena
- NPCs

Essa é uma estrutura inicial e poderá ser ajustada conforme a necessidade real do projeto.

Utilizar ModuleScripts para separar responsabilidades.

Evitar scripts gigantes que controlem todos os sistemas.

Centralizar configurações de preços, raridades, produção, XP e atributos.

Não duplicar lógicas entre diferentes sistemas.

---

# 16. SEGURANÇA E ANTI-EXPLOIT

Este projeto será multiplayer.

Portanto, toda mecânica importante deverá possuir validação no servidor.

Implementar:
- Validação de compras.
- Validação de moedas.
- Validação de gemas.
- Validação de inventário.
- Validação de alimentação.
- Validação de incubação.
- Validação de batalhas.
- Proteção contra duplicação de dinossauros.
- Proteção contra RemoteEvents abusivos.
- Limitação de frequência de chamadas.
- Validação de propriedade dos objetos.

Nunca confiar em valores enviados pelo cliente.

O cliente deve cuidar principalmente das interfaces, animações e apresentação.

O servidor deve controlar economia, recompensas, resultados aleatórios, produção e progresso.

---

# 17. MONETIZAÇÃO

Preparar o projeto para monetização futura utilizando MarketplaceService.

Formas planejadas:
- Game Passes.
- Developer Products.
- Cosméticos.
- Pacotes de conveniência.
- Benefícios VIP.

A primeira versão deverá priorizar monetização não aleatória.

Não criar vantagens exageradas que destruam o equilíbrio das batalhas.

Não implementar venda de ovos aleatórios pagos sem as verificações de política, divulgação de probabilidades e restrições exigidas pelo Roblox.

Toda compra deverá ser processada no servidor.

Para Developer Products, utilizar corretamente ProcessReceipt e garantir que as recompensas não sejam entregues duas vezes.

---

# 18. REGRAS DE DESENVOLVIMENTO

Estas são instruções obrigatórias:

1. Antes de desenvolver, analise o projeto atual e identifique o que já existe.

2. Não crie códigos sem explicar onde devem ser colocados.

3. Não assuma que um sistema está funcionando apenas porque o script foi criado.

4. Desenvolva os sistemas em etapas.

5. Antes de começar um novo sistema, verifique se ele depende de outro sistema já implementado.

6. Teste as funcionalidades após cada etapa.

7. Corrija erros encontrados antes de avançar.

8. Utilize a documentação atual do Roblox para verificar APIs e práticas recomendadas.

9. Não invente APIs, propriedades, eventos ou serviços do Roblox.

10. Não deixe funções importantes com comentários como "implementar depois" quando elas fazem parte do escopo atual.

11. Não utilize valores importantes espalhados aleatoriamente pelos scripts.

12. Não substitua funcionalidades existentes sem verificar seu funcionamento.

13. Prefira soluções simples, organizadas e fáceis de manter.

14. Considere desde o início o desempenho em servidores multiplayer.

15. Considere jogadores de PC e celular.

16. Sempre explique quais testes foram realizados e quais ainda precisam ser feitos.

17. Não declare uma etapa concluída se ela não tiver sido testada.

18. Quando encontrar um problema, investigue sua causa antes de adicionar soluções improvisadas.

---

# 19. ETAPAS DE EXECUÇÃO

Desenvolva seguindo esta ordem:

FASE 1 — Análise do projeto e planejamento técnico.

FASE 2 — Configuração da estrutura e arquitetura.

FASE 3 — Ilha inicial e sistema de construção.

FASE 4 — Sistema de moedas e economia.

FASE 5 — Ovos, incubação e sorteio.

FASE 6 — Dinossauros e inventário.

FASE 7 — Ninhos e produção automática.

FASE 8 — Alimentação e evolução.

FASE 9 — Salvamento e persistência.

FASE 10 — Batalhas contra NPCs.

FASE 11 — Rankings.

FASE 12 — Interfaces e tutorial.

FASE 13 — Testes de multiplayer, segurança e desempenho.

FASE 14 — Preparação para publicação.

Em cada fase, apresentar:
- Objetivo.
- Sistemas envolvidos.
- Arquivos e scripts criados ou alterados.
- Dependências.
- Testes executados.
- Problemas encontrados.
- Resultado obtido.

Não tentar construir tudo de uma só vez.

---

# 20. PRIMEIRA TAREFA

Não comece criando dezenas de scripts.

Primeiro, faça uma análise completa do projeto e apresente:

1. Arquitetura recomendada.
2. Estrutura de pastas.
3. Lista de sistemas.
4. Dependências entre sistemas.
5. Modelo de dados dos jogadores.
6. Modelo de dados dos dinossauros.
7. Planejamento da economia inicial.
8. Ordem de implementação.
9. Possíveis riscos técnicos.

Depois dessa análise, comece a implementação pela estrutura central do jogo e pela primeira experiência jogável.

O resultado final deverá ser um jogo chamado **Hatch Dino!**, funcional, organizado, divertido, escalável e pronto para evoluir com novas atualizações.

Lembre-se: o objetivo não é apenas criar scripts que funcionem isoladamente. Todos os sistemas precisam conversar entre si e formar uma experiência de jogo consistente.