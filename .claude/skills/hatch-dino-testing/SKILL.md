---
name: hatch-dino-testing
description: Portão de qualidade e testes do Hatch Dino (StyLua, Selene, luau-lsp, Lune, build Rojo) e roteiro de playtest manual no Roblox Studio. Use depois de qualquer mudança de código e antes de declarar algo corrigido.
---

# Hatch Dino: testes e validação

## Ferramentas (versões fixadas em `aftman.toml`)

`rojo 7.7.1`, `lune 0.11.1`, `stylua 2.6.0`, `luau-lsp 1.70.1`, `selene 0.32.0`.
Instale com `aftman install`; os binários ficam em `~/.aftman/bin`.

## Portão único

```bash
./scripts/check.sh            # tudo
./scripts/check.sh client     # filtra os testes por caminho
```

Etapas: `stylua --check src tests` → `selene --no-summary src` → `rojo sourcemap` → `luau-lsp analyze` (tipos Roblox,
baixa as definições para `.tools/` na primeira vez, então precisa de rede) → `lune run tests/run` → `rojo build`.
Termina com `RESULTADO: OK` ou `RESULTADO: FALHOU`.

No Windows, rode no Git Bash. Etapas isoladas:

```bash
lune run tests/run                  # todos os *.spec.luau de tests/ (exceto tests/lib)
lune run tests/run tests/client     # só uma pasta ou arquivo (filtro por substring do caminho)
selene src/client/UI/Screens/Inventory.luau
stylua --check src tests
```

## Suítes

| Pasta | Cobre |
|---|---|
| `tests/core` | dados, economia, schema, serviços |
| `tests/gameplay` | ilha, ninhos, produção, ovos, fusão |
| `tests/battle` | motor de batalha, IA, recompensas |
| `tests/client` | Net, Store, navegação, telas, `Mount`, props, strings, tema |
| `tests/integration` | primeira sessão completa (servidor + cliente) |
| `tests/visual` | fábrica de modelos de dino |

`tests/lib/Harness.luau` monta uma árvore virtual a partir de `default.project.json` e faz `require` por instância, como
no Studio. Erros dentro de handlers de sinal **não** falham o teste sozinhos: use `Harness.takeHandlerErrors()`.

## Como relatar

- Compare com a base: rode a mesma suíte no estado anterior (ex.: `git stash` ou uma cópia em `git worktree`) e informe
  quantos testes falhavam antes e depois. Uma correção não pode introduzir falhas novas.
- Separe sempre **testes automatizados (fora do Studio)** de **testes realizados no Roblox Studio**. Nunca diga que algo
  funciona no jogo só com base em teste automatizado ou leitura de código.
- Testes que divergem do código: aponte e pergunte qual lado está certo; não ajuste o teste só para passar.

## Roteiro manual no Studio

Preparação: `rojo serve default.project.json` conectado ao plugin, janela Output aberta.

**Servidor e ilha**
1. Play → `Hatch Dino: server ready (N services)` sem `Signal handler failed` nem erros de serviço.
2. `Workspace.Islands.Island_1` com `OwnerUserId` correto, ninhos e `Spawn`; o personagem nasce sobre a ilha.
3. Resetar o personagem 3 vezes: sempre renasce na própria ilha.
4. Server & Clients com 2 jogadores: ilhas e donos distintos; fechar um cliente remove só a ilha dele.

**Interface**
5. Nenhum erro de `StarterPlayerScripts.Client` no Output; o HUD aparece com Coins, Gems e Food reais.
6. Cada botão do HUD abre a tela certa; Voltar e Fechar funcionam; só uma tela aberta por vez.
7. Hatch: 4 ovos com preço e chances; a compra debita Coins uma vez; timer de incubação; revelação; o dino aparece no Inventory.
8. Inventory: paginação, filtros, detalhes do dino, favoritos.
9. Repetir 5 a 8 no emulador de celular (Test > Device) e em uma resolução pequena de PC.

**Persistência** (exige "Enable Studio Access to API Services")
10. Sair e voltar: saldo, dinos e ninhos preservados; recompensa offline concedida uma vez.

Aprovação: portão `RESULTADO: OK` + passos do Studio sem erro. Liste cada passo como PASS, FAIL ou PENDENTE.

## Testes multiplayer

### O que o harness cobre

`tests/integration/first_session.spec.luau` simula múltiplos jogadores no **mesmo sandbox** Lune. Ele:

1. Cria um servidor real (`Harness.newServer()`) com backend de DataStore falso.
2. Conecta clientes reais via `RemoteEvent` emulado (`ctx.remote()`, `FireServer`/`FireClient` interceptados).
3. Usa `serde.encode/decode("json", ...)` para simular a serialização de RemoteEvents (cliente e servidor nunca compartilham a mesma tabela).
4. Avança o tempo com `sandbox:advance(seconds)` e dispara `RunService.Heartbeat` manualmente.
5. Limita frequência real (`limited = true` nos overrides do servidor).

### Limites do harness multiplayer

- Tudo roda em uma única thread Lune — não testa condições de corrida reais do Roblox.
- `TweenService` aplica o destino imediatamente (sem esperar o tempo real).
- Não testa replicação real (os clientes compartilham o mesmo sandbox).
- Não testa `BindToClose` ou desligamento real do servidor.

### Como escrever specs multiplayer

```lua
local ctx = newServer(Harness.newDataStoreBackend(), "A")
local playerA = ctx.join(101)
local clientA = connect(ctx, playerA)

local stranger = ctx.join(102)
-- clientB não precisa existir: o que importa é que a ação de stranger é rejeitada
named(ctx.svc.IslandService.GetIsland(owner), "nest_1").Prompt.Triggered:Fire(stranger)
-- assert: clientA.navigation não abriu NestPanel
```

Padrões:

- **Isolamento entre jogadores:** ações de um jogador nunca alteram o estado de outro.
- **Liberação de slot:** `ctx.leave(player)` → `IslandService.GetSlot(player)` deve ser `nil`.
- **Dois servidores:** crie `ctx2 = newServer(backend, "B")` para testar persistência entre sessões.

## Rojo + testes automatizados simultâneos

### Por que não precisa de `rojo serve` durante testes

O Harness (`tests/lib/Harness.luau`) monta uma **árvore virtual** a partir de `default.project.json`. Ele faz `require` por caminho (`sandbox.require("ServerScriptService/Server/Services/DataService")`), sem depender do Studio ou do Rojo.

### Quando usar `rojo serve`

- **Playtest manual no Studio:** `rojo serve default.project.json` + plugin conectado.
- **Depuração de UI:** o Harness monta a árvore virtual, que é funcional mas não renderiza. Para ver layout real, use o Studio.
- **Testes de ViewportFrame e modelos 3D:** o Harness emula `@lune/roblox`, mas a renderização real só existe no Studio.

### Se o Rojo conflitar

Se outro processo escuta na porta do Rojo (ex.: MCP server, outro `rojo serve`):

1. Mate o processo: `tasklist | findstr rojo` → `taskkill /F /PID <pid>`
2. Reconecte o plugin no Studio.
3. Verifique que `default.project.json` não foi alterado (o Harness depende dele).

## Roteiro de integração no Studio

Além dos 10 passos de smoke test, execute ao menos um fluxo de integração completo:

### Fluxo A — Primeira sessão (jogador novo)

1. Play no Studio (Output limpo, `Hatch Dino: server ready`).
2. HUD aparece com 150 Coins, 0 Gems, 0 Food.
3. Abre Hatch → vê o Basic Egg inicial → incuba → espera timer → choca.
4. Animação de revelação → dino aparece no Inventory.
5. Abre DinoDetails → atribui a `nest_1` → modelo aparece no mundo.
6. Espera 60s → abre NestPanel → coleta → Coins sobem no HUD.
7. Sai do jogo (Stop) → volta → ilha, dinos, ninhos e saldo preservados.

### Fluxo B — Sessão seguinte (persistência)

1. Play novamente → `OfflineReward` aparece automaticamente.
2. Coleta recompensa → coins corretos (produção até saída + 50% offline, teto 8h).
3. Compra ovo na loja → debita uma vez → ovo no Hatch.
4. Atribui dino a `nest_2` (requer comprar ninho primeiro) → valida ordem de desbloqueio.

### Fluxo C — Multiplayer (2 clientes)

1. Abra 2 janelas do Studio (ou use `Test > Start Server` + `Test > Start Player`).
2. Jogador A: ilha em `Island_1`, modelo no ninho.
3. Jogador B: ilha em `Island_2`, ilhas separadas.
4. Prompt do ninho de A: B não consegue abrir.
5. Fechar cliente de B: ilha de B é destruída, ilha de A permanece.

## CI/CD — Requisitos

### Portão obrigatório antes de merge

| Etapa | Comando | Critério de aprovação |
|---|---|---|
| Formatação | `stylua --check src tests` | Zero erros |
| Linter | `selene --no-summary src` | Zero avisos |
| Sourcemap | `rojo sourcemap` | Arquivo gerado sem erro |
| Tipos | `luau-lsp analyze` | Zero erros de tipo |
| Testes | `lune run tests/run` | Todos os specs passam |
| Build | `rojo build default.project.json` | Gera `.rbxlx` sem erro |

### O que NÃO é testado no CI

- Renderização real (layout, ViewportFrame, cores).
- Multiplayer real (replicação, DataStore, `BindToClose`).
- Performance com muitos jogadores/modelos.
- Playtest manual no Studio.

Esses itens são **obrigatórios** antes de declarar uma tarefa pronta, mas são executados pelo usuário no Studio, não pelo CI.

### Workflow sugerido

```bash
# Antes de commitar
./scripts/check.sh                          # portão completo
lune run tests/run tests/integration        # specs de integração

# Antes de merge (no PR)
./scripts/check.sh                          # portão completo novamente
# Usuário executa fluxos A, B, C no Studio
```

## Diferença: testes automatizados vs. testes no Studio

| Aspecto | Automatizado (Lune) | Studio (playtest) |
|---|---|---|
| O que testa | Lógica, schemas, fluxos, estado | Renderização, replicação, física, UX real |
| Velocidade | Segundos | Minutos (compilar + Play) |
| Confiabilidade | Alta para lógica | Necessária para UI e multiplayer |
| Quando rodar | Antes de cada commit | Antes de merge e ao final de cada etapa |

**Nunca declare uma correção como "pronta" com base apenas em testes automatizados.** O Harness prova lógica; o Studio prova que o jogo funciona para o jogador.
