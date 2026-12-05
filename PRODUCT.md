# Product

<!-- impeccable:product-schema 1 -->

> Documento de contexto de produto do **Hatch Dino!**. Fonte de verdade do *produto* (o que é,
> para quem, por quê). A verdade *visual* está em `DESIGN.md`; a verdade *código* está em
> `src/` e `docs/ARCHITECTURE.md`. Quando este arquivo divergir do código, o código vence.

## Platform

roblox

## Users

- **Público principal:** jogadores de Roblox no celular, tablet e PC. A audiência de Roblox é
  majoritariamente mobile — a interface precisa funcionar bem com uma mão, em tela pequena, e o
  loop de progressão precisa ser legível em poucos segundos.
- **Jovens e casual**, mas com apego a coleção e a progressão: voltam daily para produzir
  moedas, chocar e evoluir.
- **Jogador de simulador/tycoon:** reconhece o loop "comprar → produzir → melhorar → expandir"
  e espera que a curva de progressão seja lenta o bastante para dar sensação de retorno, e
  rápida o bastante para dar gratificação a cada sessão.

## Product Purpose

O jogador chega a uma pequena ilha pré-histórica e constrói um império de dinossauros.

O loop central:

```
comprar ovos → incubar → chocar → atribuir ao ninho → produzir moedas → 
melhorar ilha/upgrades → alimentar e evoluir → batalhar contra NPCs → coletar mais
```

**Sucesso** significa: o jogador sempre tem um próximo objetivo visível a uma tela de
distância, e cada sessão devolve progresso perceptível. O jogo é sobre **coleção e
progressão**, não sobre combate competitivo.

## Positioning

O mecanismo diferenciador é a **coleção com identidade**: cada dinossauro tem espécie,
raridade e elemento, e a raridade é o eixo visual e de valor do jogo inteiro. A mesma
moeda, o mesmo ovo e o mesmo sistema servem a duas leituras — a leitura da coleção
(quantos, quais, raridades) e a leitura do império (produção, ilha, upgrades).

**O que um vizinho não poderia copiar honestamente:** o elenco original de 26 espécies com
nomes, silhuetas e paletas próprias, e a leitura de raridade aplicada de forma consistente
à UI e aos modelos 3D — a cor de raridade é o mesmo dado nos dois lugares.

**O que este jogo explicitamente não é:** um jogo de PVP. As batalhas são contra NPCs. Não
há roubo, trading, clãs nem batalha em tempo real na primeira versão — o valor está em
progredir sozinho, não em competir.

## Operating Context

- **Plataforma de publicação:** Roblox Studio, place Roblox.
- **Fluxo de trabalho:** código local (`src/`) → Rojo (`default.project.json`) → Studio.
  O código no disco é a fonte da verdade; o Rojo sincroniza.
- **Testes:** TestEZ em `tests/`, lint com `stylua` e `selene` (Aftman gerencia as versões).
  Toda mudança que afeta gameplay passa pelo ciclo de playtest da skill `hatch-dino-autotest`.
- **Persistência:** DataStore com versionamento de schema e migrações (`src/server/Data/`).
  Production DataStore não pode ser usado para teste destrutivo.
- **Documentos do projeto:** `docs/GDD.md` (briefing original, escopo do MVP), `docs/ARCHITECTURE.md`
  (contratos de sistema e modelo de dados), `docs/TEAM_BRIEF.md` (organização multi-agente),
  `docs/agents.md`.
- **Arte:** ainda não há arte final no repositório. As telas usam placeholders (ícones
  provisórios desenhados por componente; ovos desenhados por código). O usuário publica
  imagens — ids de asset ficam em `src/client/UI/Theme/Icons.luau`.

## Capabilities and Constraints

### Sistemas da primeira versão

| Sistema | Escopo confirmado |
|---|---|
| Ilhas e ninhos | Ilha do jogador, ninhos com slot, desbloquear ninho pagando Coins |
| Ovos e incubação | 4 tipos de ovo, incubação com tempo, abertura por toque |
| Dinossauros e inventário | 26 espécies, favoritar, raridade, elemento, filtro |
| Produção de moedas | Dino no ninho produz passivamente; coleta e acúmulo offline |
| Alimentação e evolução | Food vira XP; nível até 30; bônus de produção por nível |
| Upgrades | Upgrades de produção e de ilha, custo escalonado |
| Batalhas contra NPCs | Time até 3 dinos, turnos, skills com cooldown, recompensa de vitória |
| Ranking | Ranking de coleção/produção |
| Moedas | Coins, Gems, Food — três recursos, finalidades distintas |
| Interface | HUD + telas: Shop, Inventory, Hatch, Battle, Upgrades, DinoDex, Fusion |
| Tutorial | Tutorial inicial integrado |
| Salvamento | Load/save com migração de schema |

### Conteúdo atual

- **26 espécies** — 8 Common, 8 Rare, 5 Epic, 5 Legendary.
- **4 elementos** — Fire, Water, Nature, Earth.
- **31 habilidades** — 16 de ataque básico, 14 especiais, 1 de guarda.
- **4 tipos de ovo** — basic, forest, volcano, crystal.
- **Produção por raridade** — Common 1, Rare 4, Epic 15, Legendary 50 Coins/s no nível 1.

### Restrições técnicas

- **Server-authoritative.** O cliente é UI pura; todo resultado vem do servidor como
  `ActionResult`. Nenhuma decisão de gameplay no cliente.
- **Luau `--!strict`** em todos os arquivos. Tipos públicos via `export type`.
- **Configs congelados** (`table.freeze`), estado compartilhado clonado antes de mutar.
- **Persistência com migração** — qualquer mudança de schema em `PlayerData` exige
  migração em `src/server/Data/Migrations.luau`.
- **Limites de volume** — 500 dinos, 50 ovos guardados, 50 unidades por ovo, wallet até 1e12.
- **Offline** — produção offline a 50% da taxa, teto de 8 horas.
- **Autenticação KPA** — não tocar.

### Fatos de produto deliberadamente não decididos

- **Monetização.** O GDD descreve Gems como moeda premium e menciona Robux como possibilidade
  futura. Nenhum Game Pass ou Developer Product está implementado. Nada de monetização deve ser
  desenhado sem tarefa autorizada.
- **Robustez de dado contra exclusão de conta.** O padrão de DataStore + grant history está
  implementado, mas a política de recuperação não foi formalmente escrita.
- **Rankings globais.** A API de ordenação está prevista; a forma exata do ranking público
  não está decidida.

## Brand Commitments

- **Nome:** Hatch Dino! — derivado de "hatch" (chocar), não de marca existente.
- **Elenco original.** 26 espécies, nomes, elementos e habilidades próprios. Não copiar mapas,
  personagens, interfaces, nomes ou recursos protegidos de outros jogos.
- **Tom:** divertido, moderno, colorido, consistente — com acabamento profissional de simulador
  comercial, não de protótipo.
- **Vocabulário em português no código** (comentários), **nomes de variável em inglês**.
- **Identidade visual própria:** mundo pré-histórico vibrante — folhagem, âmbar de sol, lava e
  céu sobre superfícies cor de areia. Detalhes em `DESIGN.md`.
- **Sem símbolos carregados.** Nada de emblemas de militarismo, supremacia ou ódio como
  ornamento, em nenhuma camada.

## Evidence on Hand

| Fonte | O que sustenta |
|---|---|
| `docs/GDD.md` | Conceito, escopo do MVP, economia, elementos, batalhas, interface, tutorial, save, segurança, monetização, regras de desenvolvimento |
| `docs/ARCHITECTURE.md` | Arquitetura, modelo de dados, contratos de rede, economia inicial, riscos, ordem de implementação |
| `docs/TEAM_BRIEF.md` | Organização de agentes e regras de proteção do projeto |
| `src/` | O estado real e executável do jogo |
| `src/client/UI/Theme/` | A paleta, tipografia, espaçamento e raridade em uso |
| `src/shared/Config/` | Espécies, ovos, habilidades, economia — os números do jogo |

**Ausências que trabalho futuro não deve fabricar:** não há dado de jogador real, não há
métrica de retenção, não há testimonial, não há recibo, não há benchmark de performance
medido em dispositivo real, não há arte final publicada. Qualquer afirmação sobre esses
pontos precisa de evidência nova.

## Product Principles

1. **Um próximo objetivo por tela.** O jogador nunca precisa adivinhar o que fazer agora.
2. **Progresso visível em cada sessão.** Produzir, chocar, evoluir ou melhorar — sempre
   alguma coisa muda.
3. **Raridade é a linguagem visual.** Cor e escala do modelo comunicam valor; a UI e o 3D
   contam a mesma história.
4. **Mobile é o caso principal.** PC é a exceção, não o contrário.
5. **O servidor decide.** Confiança no cliente é um bug esperando acontecer; a interface é
   rebaixada para leitura, nunca para arbitragem.

## Accessibility & Inclusion

- **Alvo de toque mínimo de 60 px de design** (≈45 px reais na escala mobile) — acima do
  mínimo de 44 px recomendado.
- **Escala tipográfica mínima legível:** `Caption` de 18 px de design vira ~13 px reais no
  celular; é o piso, e o corpo do texto é o padrão para o que precisa ser lido.
- **Contraste:** texto principal escuro sobre painel claro; `TextMuted` é reservado a
  metadado secundário, nunca a preço, rótulo de botão ou mensagem de erro.
- **Texto claro sobre fundo escuro:** raridades Epic e Legendary usam texto branco
  automaticamente (`Rarity.Text()`).
- **Foco de gamepad:** a barra de navegação do HUD suporta seleção por controle.
- **Reduzir movimento:** animações têm durações curtas (≤0.35s) e são decorativas; nenhuma
  informação depende só de movimento.
- **Sem bloqueio por animação:** nenhum fluxo depende de animação para ser compreendido.
