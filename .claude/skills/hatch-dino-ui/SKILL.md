---
name: hatch-dino-ui
description: Como a interface do Hatch Dino é montada (Mount, telas, Store, Navigation, tema e Strings) e como evitar que um erro em uma tela derrube o HUD inteiro. Use antes de criar, corrigir ou reestilizar qualquer tela em src/client/UI.
---

# Hatch Dino: interface do cliente

## Cadeia de inicialização

1. `src/client/init.client.luau` cria `PlayerGui.HatchDinoUI` (ScreenGui) > `Root` (Frame + UIScale), além de `Net`,
   `Store`, `NavigationController`, `Toast` e `ConnectionNotice`, e chama `Mount.start(deps)`.
2. `src/client/UI/Mount.luau` faz `require` de **todas** as telas no topo e, em `Mount.new`, cria nesta ordem:
   `Hud` → `OfflineReward` → `GameEventController` → `Inventory` → `DinoDetails` → `Fusion` → `NestPanel` →
   `OddsPopup` → `HatchReveal` → `Hatch` → `Shop` → `Upgrades`, e registra as telas na navegação.
3. `Mount.start` pede `RequestSnapshot` até o `Store` ficar pronto.

**Consequência crítica:** um erro de sintaxe ou de execução em *qualquer* tela (no `require` ou no `.new`)
interrompe o `Mount` inteiro, e o jogador fica sem HUD, loja e inventário. Ao investigar "UI sumiu":
- Procure o **primeiro** erro do cliente no Output, corrija e procure o **próximo**. As falhas costumam vir em cadeia.
- Verifique todas as telas do `Mount`, não só a que parece quebrada.

## Erros que já derrubaram o Mount

| Padrão | Por que quebra | Como evitar |
|---|---|---|
| `a ? b : c` | Não é Luau: erro de sintaxe no `require` | `if a then b else c` |
| Constante usada e não declarada (`PAGE_SIZE`, `CELL`...) | Global `nil` em aritmética ou iteração | Declarar no topo do módulo |
| `Colors.X` inexistente | `Colors` é congelado; `TextColor3 = nil` falha | Use só chaves de `UI/Theme/Colors.luau` (raridade: `UI/Theme/Rarity.luau`) |
| `Strings.Grupo.Chave` inexistente | Texto `nil` em `Text` falha | Confira em `shared/Config/Strings.luau` |
| Iterar uma função como tabela (ex.: `for _ in Upgrades.List`) | `List` é função | Chame `Upgrades.List()` |
| Acessar `.Instance` em algo que já é Instance | Propriedade inexistente | Saiba o que cada componente devolve |
| BOM (`EF BB BF`) no início do arquivo | Lune e luau-lsp rejeitam | Salvar em UTF-8 sem BOM |
| Função local chamada antes de ser declarada | `nil` em execução | Declare antes do uso |

Varredura rápida das referências ao tema e aos textos:
`rg -o "Colors\.[A-Za-z]+" src/client | sort -u` e compare com as chaves de `Colors.luau`; faça o mesmo com
`Strings\.[A-Za-z]+\.[A-Za-z]+`.

## Regras das telas

- A tela só exibe estado e envia intenções: lê do `Store` (somente leitura) e age via `Net:Request(Actions.X, ...)`.
  Nunca altere o estado local para "fingir" sucesso.
- Toda tela registrada implementa `Show(args)` e `Hide()`. `NavigationController` mantém uma tela aberta por vez,
  com pilha curta para Voltar. Os IDs ficam em `NavigationController.ScreenIds`. `Open` de tela não registrada devolve `false`.
- Crie Instances com `UI/Components/Create` (`Create.new`, `Create.checkProps`) e reutilize os componentes de
  `UI/Components/` (`Button`, `Window`, `Panel`, `Card`, `CurrencyPill`, `ScrollList`, `Tabs`, `Modal`, `EggOfferList`,
  `OddsList`, `ProgressBar`...). Não crie botões e janelas à mão.
- Cores de `UI/Theme/Colors`, espaçamentos de `Spacing`, fontes de `Typography`, ícones de `Icons`, estilos de ovo de
  `EggStyles`. Nenhuma cor ou texto fixo no código da tela.
- Todo texto vem de `shared/Config/Strings.luau` (interface em inglês). Títulos de tela usam `Strings.Screens.<ScreenId>`.
- Tempo e números: `Core/Format`, `Core/Ticker` (timers), `Core/Tween`. Seleções derivadas: `Core/Selectors`, `Core/DinoList`.
- Responsividade: `Core/Responsive` ajusta o `UIScale`. Valide em PC e celular (emulador de dispositivo do Studio).
- Dependências são injetadas: cada `.new` recebe `{ Parent, Store, Net, Navigation, Toast, ... }` e valida as props.
  Ao adicionar uma dependência, atualize a lista de props válidas e `tests/client/props.spec.luau`.

## Preservar o design

Ao restaurar ou corrigir, mantenha layout, cores e componentes existentes. Use `git log -p` / `git show <commit>:<arquivo>`
para ver a última versão funcional antes de reescrever. Não troque telas reais por dados estáticos.

## Testes da UI

- Fora do Studio: `lune run tests/run client` (as specs em `tests/client/` montam a UI com o `Harness`, que usa uma árvore
  virtual gerada a partir de `default.project.json`). `mount.spec` garante que o `Mount` inicializa.
- No Studio (manual): Play, Output sem erro do cliente, HUD com Coins, Gems e Food reais, todos os botões abrindo as
  telas, compra de ovo debitando Coins uma vez, timer de incubação, revelação e o dino no inventário. Repita com o
  emulador de celular.
