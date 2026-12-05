---
name: hatch-dino-autotest
description: Ciclo obrigatório de validação e playtest do Hatch Dino — lint, testes, sincronização Rojo, Play real via Roblox Studio MCP, inspeção do console, screenshots e interação com a UI. Use depois de qualquer alteração que afete funcionalidades jogáveis.
---

# Hatch Dino — Autotest e Playtest

Skill de ciclo de validação obrigatório para mudanças que afetam funcionalidades jogáveis.

## Memória persistente

Antes de iniciar o ciclo, consulte `docs/memory/KNOWN_ISSUES.md` para issues conhecidas
que podem afetar o playtest. Após concluir, atualize `docs/memory/CURRENT_STATE.md` com
o resultado (tests pass/fail, blockers encontrados, bugs descobertos).

## Quando usar

Sempre que houver alterações em:
- Serviços do servidor (`src/server/Services/`)
- Motor de batalha (`src/server/Battle/`)
- Sistema de produção (`ProductionService`, `IslandService`)
- Net/ActionRouter (`src/server/Net/`)
- Telas do cliente (`src/client/UI/`)
- Core do cliente (Store, Net, Selectors, Navigation)
- Configs de gameplay (`src/shared/Config/`)
- Tipos e schemas (`src/shared/Types.luau`, `src/shared/Modules/Schema.luau`)

NÃO precisa usar para:
- Ajustes de estilo visual puro (cores, espaçamento)
- Comentários e documentação
- Fixes de lint/typo que não alteram comportamento

## Ciclo obrigatório

```
Implementar → Testar (lint + unit) → Sincronizar (Rojo) → Play real
→ Inspecionar (console + screenshots + interação) → Diagnosticar → Corrigir → Repetir
```

**Regra de ouro deste projeto:** testes unitários passando **não** significam funcionalidade
pronta. Só o playtest real, com o console limpo e a interface interagida, fecha o ciclo.

**Nunca invente resultados de teste.** Se o Play não rodou, diga que não rodou. Se a captura de
tela não foi tirada, diga que não foi. "Deve funcionar" não é "funciona".

NÃO declare algo como "corrigido" até que o playtest confirme.

## Passo 1 — Lint e testes automatizados

Antes de qualquer teste de jogo, valide o código:

```powershell
# Formatacao e lint (Aftman gerencia as versoes)
stylua --check src/
selene src/
```

Se houver erro de lint, corrija antes de prosseguir. Rode também os testes automatizados
existentes (`tests/`) — são o piso, não o teto. Um teste unitário que falha bloqueia o
ciclo; um que passa não o encerra.

## Passo 2 — Sincronizar com o Studio

O código em `src/` no disco é a fonte da verdade. O Rojo (`default.project.json`) leva ao
Studio. Depois de criar um módulo novo, reconecte o plugin Rojo (Disconnect → Connect) —
módulos novos podem duplicar no place.

**Não edite `src/` pelo Studio MCP.** A edição pelo Studio é sobrescrita no próximo sync.

## Passo 3 — Playtest

O Roblox Studio MCP oficial está instalado (41 ferramentas). Use-o:

```powershell
# 1. Descobrir o Studio e o studio_id
list_roblox_studios

# 2. Confirmar o modo
get_studio_state(studio_id = "...")

# 3. Iniciar o Play
start_stop_play(is_start = true, studio_id = "...")

# 4. Ler o console (servidor E cliente) depois do Play
get_console_output(studio_id = "...")
```

O usuário também pode executar o Play manualmente no Studio. Se ele fizer isso, leia os
logs em `%LOCALAPPDATA%\Roblox\logs\*_Studio_*_last.log` e filtre por `FLog::CreatorError`,
`FLog::CreatorWarning`, `FLog::CreatorOutput` e `Joining game`. O servidor imprime
`Hatch Dino: server ready (N services)`.

## Passo 4 — Checklist de inspeção (Runtime)

Para cada item, **interaja** — não apenas verifique existência do botão. Use as ferramentas de
interação do MCP em vez de describir o que o usuário deveria clicar:

```powershell
# Clicar em um botão real
user_mouse_input(datamodel_type = "Client", studio_id = "...", actions = [
    { action = "moveTo", instance_path = "LocalPlayer.PlayerGui.HatchDinoUI.HUD.Shop" },
    { action = "mouseButtonClick", mouse_button = "left" },
    { action = "wait", wait_time_ms = 400 },
])

# Digitar em um campo
user_keyboard_input(datamodel_type = "Client", studio_id = "...", actions = [
    { action = "textInput", text_inputs = "abc" },
    { action = "keyPress", key_code = "Return" },
])
```

Depois de cada interação, `screen_capture` para confirmar o estado e `get_console_output`
para confirmar que nada quebrou.

### Verificação técnica obrigatória (antes do checklist)

- [ ] `get_console_output` limpo — sem `CreatorError` nem `CreatorWarning`
- [ ] Servidor subiu: `Hatch Dino: server ready (N services)` no log
- [ ] `ActionRouter connected` presente no log
- [ ] `screen_capture` do HUD real (não só do Editor)
- [ ] Zero erros no cliente (o console mostra os dois lados)

## Passo 3 — Checklist de inspeção (Runtime)

Para cada item, **interaja** — não apenas verifique existência do botão:

### HUD e conexão
- [ ] ConnectionNotice some dentro de 15s (ou menos)
- [ ] HUD aparece no topo da tela
- [ ] 3 CurrencyPills visíveis (Coins, Gems, Food) com valores numéricos
- [ ] Barra de navegação com 6 botões: Inventory, Hatch, Battle, Shop, Upgrades, Dex
- [ ] Toast visível (canto superior, vazio inicialmente)

### Loja e economia
- [ ] Abrir Shop (botão "Shop" no HUD)
- [ ] Aba "Eggs" mostra os 4 tipos de ovo com nome, preço e ícone
- [ ] Aba "Food" mostra Basic Food com preço e quantidade
- [ ] Comprar Basic Egg → Coins diminui, toast "Purchased!" aparece
- [ ] Se Gems insuficientes → erro apropriado

### Incubação e abertura de ovos
- [ ] Abrir Hatch (botão "Hatch" no HUD)
- [ ] Aba "Buy Eggs" mostra os mesmos 4 ovos
- [ ] Aba "Incubator" mostra slots (vazios inicialmente)
- [ ] Comprar ovo → aparece na seção "Stored"
- [ ] Colocar ovo no incubator → slot mostra "Hatches in Xs"
- [ ] Esperar incubação (ou usar Fast Hatch) → "Tap to open!"
- [ ] Abrir ovo → "You hatched a [species]!" → dino aparece no inventário

### Inventário
- [ ] Abrir Inventory
- [ ] Lista de dinos aparece com ícone, nome, nível, raridade
- [ ] Filtros funcionam: All / Favorites / Rarity / Element
- [ ] Clicar em dino → DinoDetails abre com stats (HP, ATK, DEF, SPD)
- [ ] Botões "Star"/"Unstar" funcionam
- [ ] Place in nest / Remove from nest

### Ilha e ninhos
- [ ] Abrir My Island (ou interagir com ProximityPrompt)
- [ ] Ninhos aparecem (inicialmente locked/empty)
- [ ] Unlock nest funciona (paga Coins)
- [ ] Assign dino a nest funciona
- [ ] Produção começa (Coins/s exibido)
- [ ] Collect coins funciona (Coins aumenta)
- [ ] Remove dino do nest funciona

### Upgrades
- [ ] Abrir Upgrades
- [ ] Upgrades de Production visíveis com custo e nível atual
- [ ] Comprar upgrade → custo aumenta, efeito aplicado

### DinoDex
- [ ] Abrir DinoDex
- [ ] Filtros por Element e Rarity funcionam
- [ ] Espécies descobertas aparecem, desconhecidas como "???"
- [ ] Clicar em espécie → SpeciesDetails com base stats e skills
- [ ] Rewards com Claim/Claimed/Locked status

### Fusão
- [ ] Abrir Inventory → selecionar 2 dinos da mesma espécie
- [ ] Abrir Fusion
- [ ] Preview da fusão mostra resultado esperado
- [ ] Fuse funciona → 2 dinos substituídos por 1 fusionado

### Batalha
- [ ] Abrir Battle Arena
- [ ] Selecionar time (até 3 dinos)
- [ ] Iniciar batalha → turnos alternam
- [ ] Skills causam dano, cooldowns funcionam
- [ ] Vitória → XP, Coins, Food recompensados
- [ ] Derrota → tela de resultado

### Persistência
- [ ] Comprar/hatch/collect várias coisas
- [ ] Sair do Play (`Ctrl+Shift+P` ou Stop)
- [ ] Entrar novamente → dados persistem

## Passo 5 — Diagnóstico (se algo falhar)

Ferramentas de diagnóstico do MCP, para quando o console apontar o problema:

```powershell
# Achar o script pelo NOME
script_search(keywords = "Hatch", studio_id = "...")

# Achar pelo CONTEÚDO (é o que acha a origem do bug)
script_grep(query = "RemoteEvent", studio_id = "...")

# Ler o código com faixa de linhas
script_read(target_file = "game.ServerScriptService.Server.Services.DexService",
            should_read_entire_file = false,
            start_line_one_indexed = 40,
            end_line_one_indexed = 90,
            studio_id = "...")

# Inspecionar uma instância do place
inspect_instance(path = "ServerScriptService.Server.Services.DexService", studio_id = "...")
```

### Output vazio ou LocalScript não executa
```lua
-- Adicionar no início de init.client.luau:
print(">>> init.client STARTED")
```
Verificar se o `init.client.luau` está em `StarterPlayer.StarterPlayerScripts.Client` na árvore do Studio.

### HUD não aparece
1. Verificar `PlayerGui.HatchDinoUI` existe
2. Verificar `HUD` Frame existe e tem `Visible = true`
3. Verificar `Size > 0` e `AnchorPoint` correto
4. Verificar se ConnectionNotice está bloqueando (Visible = true)

### Store não recebe snapshot
1. Verificar se `RemoteEvent "StateSnapshot"` existe em `ReplicatedStorage.Remotes`
2. Verificar Output do servidor para erros no `DataService`
3. Verificar se `ActionRouter` está conectado (procure por `ActionRouter connected` no log)
4. Verificar se `DataService.PlayerLoaded` foi disparado para o player

### Tela abre mas está vazia
1. Verificar se `Store:IsReady()` retorna true
2. Verificar se o seletor de dados (ex: `Selectors.wallet`) retorna valor
3. Verificar se `Store.Subscribe` está conectado

### Ação não executa
1. Verificar Output para `CLIENT_TIMEOUT` ou `NOT_LOADED`
2. Verificar se Net.Request foi chamado
3. Verificar se callback recebeu resposta

### Divergência entre disco e Studio
1. O Rojo responde em `127.0.0.1:34872` — `Get-NetTCPConnection` mostra se o Studio está conectado.
2. Se um módulo novo não aparece: Disconnect → Connect no plugin Rojo (módulos duplicados).
3. Se o Studio mostra algo que o disco não tem: o Rojo vence. Edite no disco.

## Passo 6 — Ferramentas auxiliares

### Print helpers para inspeção
```lua
-- No Command Bar do Studio (View → Command Bar):
print("PlayerGui children:", #game.Players.LocalPlayer.PlayerGui:GetChildren())
print("Root Frame:", game.Players.LocalPlayer.PlayerGui:FindFirstChild("HatchDinoUI") and "EXISTS" or "MISSING")
print("Store ready:", require(game.ReplicatedStorage.Shared.Modules.Store).IsReady())
```

### Log do servidor
```lua
-- No ServerScriptService, adicionar temporariamente:
game.Players.PlayerAdded:Connect(function(p)
    p.UserId; task.wait(1)
    print("Session:", require(game.ServerScriptService.Server.Services.DataService).Get(p) ~= nil)
end)
```

### Captura e vídeo
```powershell
# Ainda no Editor
screen_capture(capture_id = "ScreenCapture_1", studio_id = "...")

# Durante o Play, para movimento e suavidade
video_capture(datamodel_type = "Client", is_start = true, studio_id = "...")
```

### Referências úteis das skills externas
- `roblox-game/references/sharp-edges.md` — 12 armadilhas comuns do Roblox, com severidade.
- `roblox-game/references/testing-patterns.md` — padrões de teste para Luau.
- `roblox-game/workflows/debug-loop.md` — o loop de debug com limite de iterações.
- `roblox-game/workflows/security-audit.md` — revisão de superfície de exploit.
- `roblox-datastores` — sessões, limites e versionamento de dados.
- `roblox-networking` — validação de remotes e rate limit.

## Critérios de aprovação

Um playtest é APROVADO quando:
1. `stylua --check src/` e `selene src/` limpos, e os testes de `tests/` passando
2. HUD completo visível com valores numéricos
3. Navegação entre todas as telas funciona
4. Pelo menos 1 ação de cada sistema (shop, hatch, inventory, battle) executa sem erro no Output
5. Store recebe snapshot e atualiza a UI
6. `get_console_output` sem erros de cliente nem de servidor
7. `screen_capture` confirma o estado final de cada tela tocada
8. Regressões verificadas: os sistemas **não** tocados pela mudança continuam funcionando
   (percorra ao menos o caminho principal: HUD → Inventory → Hatch → Shop)

Se NÃO passar: volte ao Passo 5, identifique a causa, corrija, repita o ciclo.

## NÃO permitido

- Declarar "funciona" sem interagir no jogo
- Declarar "funciona" só porque os testes unitários passaram
- Inventar resultado de teste que não foi executado
- Ignorar warnings no Output
- Pular a verificação do PlayerGui/Store
- Fazer commit/push durante o playtest
- Testar funcionalidades que usem DataStore de produção
- Testar contra dados de jogador reais

