---
name: hatch-dino-scripting
description: Convenções de código Luau do Hatch Dino (servidor, cliente e shared). Use antes de escrever ou alterar qualquer script em src/, especialmente serviços, ações cliente-servidor, configs e módulos compartilhados.
---

# Hatch Dino: scripting Luau

Fonte de verdade da arquitetura: `docs/ARCHITECTURE.md` e `docs/agents.md`. Leia a seção relevante antes de mudar contratos.

## Mapa do projeto (Rojo, `default.project.json`)

| Pasta local | Destino no Studio | Conteúdo |
|---|---|---|
| `src/server` | `ServerScriptService.Server` | `init.server.luau`, `Bootstrap`, `Services/`, `Net/`, `Data/`, `Battle/`, `World/` |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | `init.client.luau`, `Core/`, `Controllers/`, `UI/` |
| `src/shared` | `ReplicatedStorage.Shared` | `Config/`, `Constants/`, `Modules/`, `Types.luau`, `Visual/` |

## Regras gerais

- Todo arquivo começa com `--!strict` (`.luaurc` usa `languageMode: strict`).
- `export type` para tipos públicos; `type` para internos.
- Configs e saídas imutáveis com `table.freeze()`; `table.clone()` antes de alterar estado compartilhado.
- Comentários em português; identificadores em inglês; indentação com tabs (StyLua).
- Nada de `math.random()`: use `Random.new(seed)` ou `server/Battle/Rng`.
- Sintaxe que **não existe** em Luau e quebra o módulo inteiro: `cond ? a : b`. Use `if cond then a else b`.

## Ordem de declaração (bug real do projeto)

`local function f` só é visível para o código escrito **depois** dela. Se `onLoaded` chama `finishLoad` e
`finishLoad` está declarada abaixo, a chamada procura uma global `nil` e falha em execução
(`attempt to call a nil value`). Foi a causa do bug do `IslandService` (commit `b2afc78`).
Ao mover ou criar funções locais, confira que toda chamada vem depois da declaração, ou use
`local f` antecipado + `f = function ... end`.

Pela mesma razão, constantes de módulo (`local PAGE_SIZE = ...`) devem ser declaradas no topo, antes do
primeiro uso. Referência a nome não declarado vira global `nil` em execução.

## Serviços do servidor

- Cada arquivo em `src/server/Services/` é um ModuleScript que devolve uma tabela com `Init` e/ou `Start` opcionais.
- `Bootstrap.Collect` carrega os serviços em **ordem alfabética**; `Bootstrap.Run` roda todos os `Init`
  (em `pcall`, um erro aborta o servidor) e depois todos os `Start` em `task.spawn`.
- `Init` registra ações e sinais e não pode depender de outro serviço já iniciado.
- Diagnóstico: o Output deve mostrar `Hatch Dino: server ready (N services)`. Se a linha não aparece, algum `Init` falhou.
- Sinais (`shared/Modules/Signal`) capturam erros dos handlers: um handler quebrado não derruba o jogo, só registra
  `Signal handler failed` no Output. Procure essa mensagem ao validar.

## Fluxo de ação (cliente → servidor)

1. O cliente chama `Net:Request(Actions.X, payload)` (`src/client/Core/Net.luau`). Nunca dispare RemoteEvents à mão.
2. O `ActionRequest` leva `(action, requestId, payload)`.
3. `server/Net/ActionRouter` valida: rate limit → `requestId` único → schema → handler, em fila sequencial por jogador.
4. O serviço valida, altera o estado e devolve um código de `shared/Constants/ErrorCodes`.
5. O `ActionResult` volta como `{ requestId, ok, code, data }`. Sem resposta no prazo: `CLIENT_TIMEOUT`.

Regra de ouro: o **cliente prevê, o servidor decide**. O cliente nunca assume sucesso; o estado novo chega
por `Store` (snapshot ou patch).

Ao criar uma ação nova: adicione em `shared/Constants/Actions`, registre o handler no `Init` do serviço,
defina o schema, adicione o texto de cada código novo em `Strings.Errors` (o teste `strings.spec` cobra isso)
e o limite em `Economy.RateLimits` se necessário.

## Economia e dados

- Toda alteração de Coins, Gems e Food passa pelo `EconomyService`. Concessões são idempotentes por `grantId` único.
- Dados do jogador: `DataService` + `server/Data/` (`PlayerData`, `Migrations`, `DataStoreAdapter`). Mudou o formato?
  Escreva uma migração; não edite dados salvos à força.
- Tipos compartilhados (`DinoRecord`, `IslandRecord`, `PlayerData`, `PublicState`) ficam em `shared/Types.luau`.

## Donos de arquivos

| Arquivo | Dono |
|---|---|
| `shared/Config/Strings.luau` | ui-ux (todo texto exibido) |
| `shared/Config/Eggs.luau`, `server/Services/`, `server/Battle/` | gameplay |
| `src/client/UI/` | ui-ux |

Mudanças fora da área pedida exigem justificativa explícita.

## Antes de entregar

Rode o portão de qualidade (skill `hatch-dino-testing`). Commits seguem `type(scope): mensagem`
(`feat`, `fix`, `refactor`, `chore`, `docs`, `test`, `perf`; escopos `services`, `battle`, `ui`, `config`, `net`, `shared`).
Não faça commit sem o usuário pedir.
