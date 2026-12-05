---
name: Hatch Dino
description: Direcao visual do simulador de incubacao de dinossauros — mundo pre-historico colorido, cartunesco e legivel em tela pequena.
colors:
  panel: "#fff4da"
  panel-alt: "#f6e3be"
  panel-stroke: "#7a5232"
  track: "#5e402a"
  overlay: "#18100a"
  text: "#482d1c"
  text-muted: "#8c6c54"
  text-on-color: "#ffffff"
  text-shadow: "#28180e"
  primary: "#60c448"
  primary-dark: "#348e30"
  secondary: "#ffb028"
  secondary-dark: "#d6780a"
  danger: "#f0543c"
  danger-dark: "#aa2c1c"
  info: "#46acfc"
  info-dark: "#226cc0"
  disabled: "#c4baae"
  disabled-dark: "#968c80"
  coins: "#ffc828"
  coins-dark: "#c88c0a"
  gems: "#50e0e8"
  gems-dark: "#1e96b4"
  food: "#ff7052"
  food-dark: "#be402c"
  toast-info: "#3478c8"
  toast-success: "#389638"
  toast-error: "#c43828"
  rarity-common: "#9cb296"
  rarity-rare: "#46acfc"
  rarity-epic: "#c260ec"
  rarity-legendary: "#ffc82c"
  element-fire: "#f07040"
  element-water: "#4698e8"
  element-nature: "#64c050"
  element-earth: "#ac7e56"
typography:
  display:
    fontFamily: "FredokaOne"
    fontSize: "40px"
    fontWeight: 700
    lineHeight: 1.1
  title:
    fontFamily: "FredokaOne"
    fontSize: "32px"
    fontWeight: 700
    lineHeight: 1.15
  heading:
    fontFamily: "FredokaOne"
    fontSize: "26px"
    fontWeight: 700
    lineHeight: 1.2
  body:
    fontFamily: "GothamMedium"
    fontSize: "22px"
    fontWeight: 500
    lineHeight: 1.35
  caption:
    fontFamily: "GothamMedium"
    fontSize: "18px"
    fontWeight: 500
    lineHeight: 1.4
rounded:
  sm: "8px"
  md: "14px"
  lg: "22px"
  pill: "999px"
spacing:
  xs: "4px"
  sm: "8px"
  md: "12px"
  lg: "16px"
  xl: "24px"
components:
  button-primary:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.text-on-color}"
    rounded: "{rounded.md}"
    padding: "12px 24px"
    height: "60px"
  button-primary-active:
    backgroundColor: "{colors.primary-dark}"
  button-secondary:
    backgroundColor: "{colors.secondary}"
    textColor: "{colors.text-on-color}"
    rounded: "{rounded.md}"
    padding: "12px 24px"
    height: "60px"
  button-danger:
    backgroundColor: "{colors.danger}"
    textColor: "{colors.text-on-color}"
    rounded: "{rounded.md}"
    padding: "12px 24px"
    height: "60px"
  card:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.text}"
    rounded: "{rounded.lg}"
    padding: "16px"
  panel:
    backgroundColor: "{colors.panel-alt}"
    textColor: "{colors.text}"
    rounded: "{rounded.lg}"
    padding: "24px"
  modal:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.text}"
    rounded: "{rounded.lg}"
    padding: "24px"
  currency-pill:
    backgroundColor: "{colors.panel-alt}"
    textColor: "{colors.text}"
    rounded: "{rounded.pill}"
    padding: "4px 12px"
    height: "48px"
  toast:
    backgroundColor: "{colors.overlay}"
    textColor: "{colors.text-on-color}"
    rounded: "{rounded.md}"
    padding: "12px 24px"
  nav-button:
    backgroundColor: "{colors.panel}"
    textColor: "{colors.text}"
    rounded: "{rounded.md}"
    padding: "8px 16px"
    height: "60px"
---

# Design System: Hatch Dino

## Overview

**Hatch Dino** e um simulador de incubacao de dinossauros no Roblox. A identidade visual vem
do mundo que o jogador administra: uma ilha pre-historica — e o lugar onde a acao acontece.

- **Estilo cartoon 3D chibi.** Dinossauros fofos, grandes cabecas, olhos grandes, corpos
  arredondados. Nada de anatomia pre-historica crivel — aqui a leitura e de jogo, nao de museu.
- **Mundo pre-historico vibrante.** Folhagem, ambar de sol, lava e ceu sobre superficies cor de
  areia. A paleta e quente e viva, nunca realista.
- **Interface de papel e madeira.** Painel cor de areia com contorno marrom-escuro: os menus
  parecem placas de madeira e pergaminho fincadas no mundo.
- **Cartas de raridade como linguagem de valor.** A cor da raridade e o dado mais importante
  que a tela mostra depois da quantidade — e o mesmo dado que escala o modelo 3D.
- **Divertido, moderno, colorido, consistente.** Um simulador comercial, nao um protótipo.

**Nao existe arte final no repositorio ainda.** Os ids de imagem em
`src/client/UI/Theme/Icons.luau` estao vazios, e os ovos sao desenhados por codigo
(`EggIcon`). Os placeholders sao provisarios por design: enquanto o id for vazio, o componente
desenha um icone provisorio (circulo com simbolo). Isso e intencional — a troca de arte
acontece editando so `Icons.luau`, sem tocar nos componentes.

## Colors

### Superficies

| Token | Hex | Uso |
|---|---|---|
| `panel` | `#fff4da` | Fundo de painel, cartao, modal. A superficie quente principal. |
| `panel-alt` | `#f6e3be` | Alternativa de painel, trilhos, campos, pills. |
| `panel-stroke` | `#7a5232` | Contorno de painel. A "moldura" de madeira. |
| `track` | `#5e402a` | Trilho de barra de progresso. |
| `overlay` | `#18100a` | Fundo de toast, scrim de modal. |

### Texto

| Token | Hex | Uso |
|---|---|---|
| `text` | `#482d1c` | Texto principal sobre superficie clara. |
| `text-muted` | `#8c6c54` | Metadado secundario. Nunca preco, rotulo de botao ou erro. |
| `text-on-color` | `#ffffff` | Texto sobre cor saturada. |
| `text-shadow` | `#28180e` | Sombra de texto em titulos grandes. |

### Acoes

`primary` `#60c448` (verde folha) e a acao afirmativa — comprar, confirmar, hatching.
`secondary` `#ffb028` (ambar de sol) e a acao de destaque e moeda. `danger` `#f0543c` e
destrutivo ou negativo. `info` `#46acfc` e informacional. Cada uma tem um `-dark` correspondente
para o estado pressionado.

### Moedas

`coins` `#ffc828`, `gems` `#50e0e8`, `food` `#ff7052`. Cada moeda tem cor propria e
permanece a mesma em HUD, loja, producao e recompensa — o jogador identifica o recurso pela
cor antes de ler o numero.

### Raridade (regra nomeada)

| Raridade | Hex | Escala do modelo 3D |
|---|---|---|
| Common | `#9cb296` | 1.00 |
| Rare | `#46acfc` | 1.10 |
| Epic | `#c260ec` | 1.25 |
| Legendary | `#ffc82c` | 1.40 |

**Regra:** a cor de raridade vem de `src/shared/Visual/Rarity.luau` e e a **mesma** para a
interface e para o modelo 3D. Nao existe segunda fonte. Epic e Legendary usam texto branco
automaticamente (`Rarity.Text()`) porque o fundo e escuro demais para texto escuro.

### Elementos (regra nomeada)

Fire `#f07040`, Water `#4698e8`, Nature `#64c050`, Earth `#ac7e56`. A paleta do elemento
define corpo, barriga e destaque do modelo 3D (`DinoModelFactory`).

### Regras nomeadas

1. **Superficie clara, nunca escura.** A interface e pergaminho. Cores escuras so em toast e
   scrim.
2. **Saturacao alta, valor medio.** Cor viva e legivel sobre areia.
3. **Um acento por tela.** A cor de acento vem da acao dominante da tela, nao de cada elemento.
4. **A cor nunca substitui texto.** Preco, estado e erro sao sempre comunicados por texto
   alem de cor.

## Typography

A Roblox so oferece `Enum.Font`. A escala e fixa e vive em `Typography.luau`; telas **nao**
devem escrever `Enum.Font` diretamente.

| Papel | Fonte | Tamanho (design px) | Uso |
|---|---|---|---|
| Display | `FredokaOne` | 40 | Numero gigante de currency, titulo de reveal |
| Title | `FredokaOne` | 32 | Titulo de tela, titulo de modal |
| Heading | `FredokaOne` | 26 | Titulo de secao, nome de especie |
| Body | `GothamMedium` | 22 | Texto padrao, rotulo, botao, valor |
| Caption | `GothamMedium` | 18 | Metadado, tempo de incubacao, contagem |

**Regras:**

1. **FredokaOne carrega a personalidade** — arredondada, cartunesca, combina com dinossauro.
   Gotham carrega a legibilidade.
2. **`TextScaled` e ultimo recurso.** Briga com `AutomaticSize` e produz type inconsistente em
   grade. Use tamanho fixo vindo da escala.
3. **Piso de leitura:** `Caption` (18 design px) vira ~13 px reais no celular. E o piso, nao o
   padrao. O que precisa ser lido e `Body`.
4. **`TextWrapped` + `AutomaticSize = Y`** para paragrafo.

## Layout

Todos os tamanhos sao em **pixels de design**. A escala real vem de `Core/Responsive`.

### Escala e formas

`Responsive.compute` escolhe a forma pelo menor lado da tela e se ha toque:

| Forma | Menor lado | Escala | Virtual |
|---|---|---|---|
| phone (toque) | < 600 px | `shortSide / 480`, clamp 0.6–1.6 | ~480 px de largura |
| tablet (toque) | >= 600 px | `shortSide / 720`, clamp 0.6–1.6 | ~720 px de largura |
| desktop | sempre | `shortSide / 720`, clamp 0.6–1.6 | >= 720 px de largura |

- `compact` = `virtualWidth < 600`: empilhar em vez de lado a lado.
- A implementacao aplica um `UIScale` na raiz e compensa o `Size` do Frame raiz por `1/escala`
  para ele continuar cobrindo a tela inteira. **Toda tela nova herda esse modelo** — nao
  recalcule escala a mao.
- `portrait` (altura > largura) troca layouts de linha unica por coluna.

### Anatomia do HUD

- **Barra superior:** tres `CurrencyPill` (Coins, Gems, Food) a esquerda.
- **Barra de navegacao inferior:** seis botoes — Inventory, Hatch, Battle, Shop, Upgrades, Dex.
- **Toast:** canto superior, nunca bloqueia a barra de currency.
- **Camadas (`Spacing.Layer`):** Hud 10, Screen 20, Modal 40, Toast 60. Respeite a ordem —
  e o que impede um toast de sumir atras de um modal.

### Regras

1. **Anchors e escala, nunca offset fixo.** `UDim2.fromOffset` so para chrome de tamanho
   fixo (badge, contorno).
2. **`UIScale` e a alavanca responsiva.** Nao reposicione elemento por elemento.
3. **Alvo de toque minimo 60 px de design** (`Spacing.TouchMin`), ~45 px reais no celular —
   acima do minimo de 44 px recomendado.
4. **Lista sempre com `ScrollingFrame`** com `CanvasSize` em Y, `AutomaticCanvasSize = Y` e
   `ScrollBarThickness` definido.
5. **`UIListLayout` / `UIGridLayout`** com `SortOrder = LayoutOrder` e `FillDirection` explicito.
6. **Cartao quadrado usa `UIAspectRatioConstraint`** (retrato de dino, tile de raridade).

## Elevation & Depth

Roblox nao tem sombra de verdade. A profundidade e feita com contorno e camadas.

| Nivel | Recurso |
|---|---|
| Base | `panel` + `UICorner` + `UIStroke` em `panel-stroke` |
| Elevado | Modal: `panel` + scrim `overlay` com `CanvasGroup` (alpha) |
| Flutuante | Toast: `overlay` + `text-on-color` |
| Sobreposto | `Spacing.Layer` — Hud < Screen < Modal < Toast |

**Regras:**

1. **Contorno em vez de sombra.** `UIStroke` com `panel-stroke` e a sombra do jogo.
2. **Camada e ordem de render, nao brilho.** Uma tela nao brilha mais que outra — ela fica
   *acima*.
3. **Scrim usa `CanvasGroup`** para fade, com `GroupTransparency` animado.

## Shapes

- **Raios:** `Spacing.Radius` — `SM` 8, `MD` 14, `LG` 22, `Pill` 999.
- **Cartas e paineis:** raio `LG` (22) — cantos generosos, cartunescos.
- **Botoes:** raio `MD` (14).
- **Pills e badges:** raio `Pill`.
- **Contornos:** `Spacing.Stroke` — Thin 2, Normal 3, Thick 4. Contorno fino em elemento
  pequeno, normal em card, grosso em elemento selecionado ou destaque.
- **`UIGradient` sparingly** — um gradiente sutil em hero (reveal de hatching, titulo de
  raridade), nunca em texto pequeno.

## Components

Componentes prontos em `src/client/UI/Components/`. **Reutilize; nao reescreva.**

| Componente | O que e | Notas |
|---|---|---|
| `Button` | Botao com variantes | Altura minima `TouchMin`; `AutoButtonColor` tratado |
| `Card` | Cartao de conteudo | Painel + contorno + raio LG |
| `Panel` | Superficie base | `panel` / `panel-alt` |
| `Modal` | Dialogo sobreposto | Trapa input; scrim com `CanvasGroup` |
| `Window` | Painel de tela | Titulo + fechar + scroll |
| `Toast` | Aviso transitorio | Nao bloqueia, nunca rouba foco |
| `CurrencyPill` | Pill de moeda | Cor por moeda; valor numerico |
| `ProgressBar` | Barra | Trilho `track`; usada em incubacao e producao |
| `Tabs` | Abas | `FillDirection` explicito |
| `ChipRow` | Filtros/chips | Rarity, Element, favoritos |
| `ScrollList` | Lista rolavel | ScrollingFrame com `AutomaticCanvasSize` |
| `ListRow` | Linha de lista | Icone + nome + valor |
| `ModelView` | Preview 3D | ViewportFrame + `CurrentCamera` |
| `EggIcon` | Ovo desenhado por codigo | Usa `EggStyles` |
| `EggOfferList` / `OddsList` | Ofertas e chances | Chance em pontos-base |

### Cartas de dinossauro

Ordem de leitura: **retrato → nome → raridade → nivel → valor de producao**. O fundo do
retrato usa a cor da raridade; o nome usa `text` ou `text-on-color` conforme o contraste da
raridade. A cor de raridade **nunca** substitui o texto do nome da raridade.

### Elementos da especie

Silhueta vem da especie, cor vem do elemento, escala vem da raridade, e `modelTint` (hue
shift 0–100) da variacao visual dentro do mesmo elemento. O olho e sempre escuro
(`#1c1418`), nunca parte da paleta do elemento — e o que da vida ao modelo.

### Estados

Todo componente interativo precisa dos quatro estados: **normal**, **hover/foco** (PC),
**pressionado** (`-dark`), **desabilitado** (`disabled` + `disabled-dark`, sem `AutoButtonColor`).

## Do's and Don'ts

### Do:

- Ler a paleta de `src/client/UI/Theme/Colors.luau` e a escala de `Typography.luau` /
  `Spacing.luau` antes de criar componente.
- Reutilizar `UI/Components/` e `Core/Responsive`.
- Manter a raridade com uma unica fonte (`Shared/Visual/Rarity`).
- Verificar em escala de celular antes de dar por pronto — o Studio abre em viewport largo.
- Interagir com a UI no playtest, nao so olhar a captura.

### Don't:

- Nao escrever `Enum.Font` ou `Color3.fromRGB` espalhado por uma tela — use o Theme.
- Nao usar `TextScaled` como padrao.
- Nao usar `TextMuted` para preco, rotulo de botao ou mensagem de erro.
- Nao colocar `TextOnColor` escuro sobre Epic ou Legendary.
- Nao recriar componentes que ja existem em `UI/Components/`.
- Nao introduzir vidro, blur, gradiente heavy ou sombra CSS.
- Nao copiar a identidade visual de outro jogo.

---

# Extensoes Roblox

As secoes acima seguem o formato DESIGN.md. As secoes seguintes sao especificas de Roblox e
de Hatch Dino.

## Dino Models & Elements

Modelos sao feitos **so com Parts**, sem asset externo (`src/shared/Visual/DinoModelFactory.luau`).

- **Maximo 12 partes** por modelo, todas ancoradas e sem colisao.
- Corpo (`PrimaryPart`) na origem, virado para **-Z**, com atributo `GroundOffset` para o
  chamador apoiar o modelo no chao.
- **Corpo = elemento, detalhe = raridade, proporcao = especie.** `modelTint` (0–100) varia o
  hue dentro do elemento.
- O modelo roda **no servidor e no cliente**: o servidor coloca o dino no ninho; as telas
  reutilizam o mesmo modelo em `ViewportFrame`.

**Ao criar um dinossauro novo:** a silhueta vem da especie (proporcoes de `baseStats`), a cor
vem do elemento, a escala vem da raridade. Nao desenhe cor especifica de especie — a paleta
por elemento e a regra.

## Motion & Feedback

Duracoes vem de `Spacing.Duration`: Fast 0.12, Normal 0.2, Slow 0.35. **Acima de 0.35 s le
como lag** em contexto de jogo.

| Momento | Movimento |
|---|---|
| Botao pressionado | `UIColor`/`UIScale` em 0.1–0.12 s, escala 0.96 |
| Abrir tela | Fade + deslize curto, 0.2 s, `Quart` |
| Reveal de hatching | Pop de `UIScale` 0.9 → 1.05 → 1.0, 0.35 s, `Back` |
| Recompensa de currency | Contador subindo + pop no pill |
| Toast | Entra deslizando de cima, 0.2 s; sai em 0.12 s |
| Progresso de incubacao | Barra interpolando, sem salto |

- **Uma coisa animada por acao.** Tela em que tudo se move e ruido.
- **`Core/Tween`** concentra os tweens compartilhados (shake, pop, flash) para o comportamento
  ser identico em todas as telas.
- **Nenhuma informacao depende so de movimento** — todo estado tem texto.

## Audio Feedback

O repositorio ainda nao tem audio. Quando houver, o guia e:

- **Confirmacao:** pop curto e agudo (compra, hatching, coleta).
- **Recompensa:** acorde ascendente — a unica vez que o som e festivo.
- **Erro:** tom grave e curto, seco, nunca susto — jogador erra muito durante o aprendizado.
- **Incubacao:** tick suave e ritmado como lembrete, nao loop constante.
- **Raridade:** o som de reveal muda por raridade — Legendary tem o timbre mais rico.
- **Volume:** efeito sobre a acao, nunca acima da musica. Ducking de musica sob voz/recompensa.

## Loading & Error States

Toda tela que carrega dado remoto precisa dos quatro estados:

| Estado | Tratamento |
|---|---|
| **Vazio** | Ilustracao + texto curto + acao ("compre um ovo para comecar"). Nunca tela em branco. |
| **Carregando** | Skeleton ou spinner; nunca texto "Carregando..." sozinho sem forma visual. |
| **Erro** | Mensagem em `toast-error` + o que o jogador pode fazer ("sem coins — va ate a loja"). `ErrorCodes` do projeto tem os codigos; a tela traduz para linguagem de jogador. |
| **Offline/sem conexao** | `ConnectionNotice` ja cobre isso; nao repetir o aviso em cada tela. |

Regra: **erro sempre diz o que fazer**, nunca so o que aconteceu.

## Responsive

| Contexto | Alvo |
|---|---|
| **Celular** (forma `phone`, escala ~0.6–1.0) | Caso principal. Uma coluna, alvos grandes, sem dependencia de hover. |
| **Tablet** (forma `tablet`) | Duas colunas quando couber; largura virtual ~720. |
| **PC** (forma `desktop`) | Layout largo aproveitado; hover aparece. |

Regras transversais:

1. `compact` (< 600 virtual) **empilha**; nao comprime.
2. Telas com `ScrollingFrame` porem o conteudo role em vez de encolher.
3. Telas que mostram modelo 3D reduzem o `ViewportFrame` antes de cortar texto.
4. Console fica fora de escopo por enquanto (comentario em `Core/Responsive`).

## Accessibility

- **Contraste:** `text` sobre `panel` e forte. `text-muted` sobre `panel` **nao** passa — e
  reservado a metadado. Verifique com a cunha de cor real, nao com a aparencia.
- **Cor nunca e o unico sinal:** raridade, elemento e estado de botao tem texto junto.
- **Alvos de toque** >= 60 px de design.
- **Texto escalavel:** tamanho vem da escala, nao de `TextScaled`; nada depende de pixel fixo.
- **Foco de gamepad:** a barra de navegacao do HUD suporta selecao por controle.
- **Reduzir movimento:** animacoes decorativas e curtas; nenhuma informacao so por animacao.
- **Leitor de tela:** o Roblox expoe `Text` de `TextLabel` e `ImageButton` aceita
  `Image`/texto alternativo; rótulos de botao de icone precisam de texto visivel ao lado.

## Iconography & Assets

- **Estado atual:** `Icons.luau` com ids vazios; os componentes desenham um placeholder
  (circulo com simbolo) — `coins` `$`, `gems` `*`, `food` `F`, `inventory` `I`, `hatch` `E`,
  `battle` `B`, `shop` `S`.
- **Como trocar:** cole o id `rbxassetid://...` em `Icons.luau` e adicione o placeholder
  correspondente em `Placeholders`. **Nao edite os componentes.**
- **Ovos:** `EggStyles.luau` define corpo, mancha e brilho por tipo de ovo
  (`basic_egg`, `forest_egg`, `volcano_egg`; `crystal_egg` cai no fallback neutro). Sao
  desenhados por codigo, sem asset.
- **Regra:** toda imagem nova entra no Theme com id e placeholder, nunca inline numa tela.
