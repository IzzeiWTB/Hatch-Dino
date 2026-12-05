# MCP Studio Integration Reference (adaptado para o Roblox Studio MCP oficial)

> **Adaptação local do Hatch Dino.** A versão original deste arquivo descrevia um servidor MCP da
> comunidade (`boshyxd/robloxstudio-mcp`, 39 ferramentas) e um servidor oficial antigo
> (`run_code`, `insert_model`, `get_console_output`, `start_stop_play`, `run_script_in_play_mode`,
> `get_studio_mode`). O Roblox Studio MCP instalado nesta sessão é o **servidor oficial**, com
> **41 ferramentas** e nomes diferentes. O catálogo abaixo foi reescrito para os nomes reais.
> Se outra máquina usar um servidor da comunidade, volte ao catálogo antigo descrito no `README.md`
> do repositório de origem.

## Overview

Carregue esta referência ao executar qualquer um destes:

- **Operações MCP** — executar Luau, ler/escrever instâncias, gerenciar assets via MCP
- **Autonomous building** — criar estrutura, gerar sistemas, iterar no build
- **Debugging via Studio** — ler console, rastrear erros, aplicar correções
- **Exploração do projeto** — entender a arquitetura do place

---

## 1. Detecção do modo MCP

### Modo `official` — MCP oficial do Roblox (41 ferramentas) — **modo deste projeto**

**Detecte por:** `list_roblox_studios`, `get_studio_state`, `execute_luau`, `search_game_tree`,
`inspect_instance`, `script_read`, `script_grep`, `start_stop_play`, `get_console_output`,
`screen_capture`.

Se `list_roblox_studios` responder com pelo menos um Studio conectado, o modo é `official`.

### Modo `community` — servidor da comunidade (39 ferramentas)

**Detecte por:** `execute_luau` + `get_file_tree` + `grep_scripts` + `create_build`.
Só entre neste modo se `search_game_tree` e `script_grep` **não** existirem.

### Modo `offline` — nenhum MCP

Nenhuma ferramenta do Studio presente. Gere código Luau pronto para colar, com instruções de
posicionamento e o mapeamento Rojo.

### Prioridade de detecção

Se ambos os servidores estiverem presentes, use o **oficial** (é o que está instalado aqui) e
recorra ao da comunidade apenas para o que o oficial não faz.

---

## 2. Catálogo real das 41 ferramentas do servidor oficial

### 2.1 Sessão e estado

| Ferramenta | Finalidade | Quando usar |
|---|---|---|
| `list_roblox_studios` | Lista os Studios conectados (id, nome, placeId, modo) | **Primeira chamada** de qualquer sessão que vá mexer no Studio |
| `get_studio_state` | Modo atual do Studio e DataModels disponíveis | Antes de qualquer operação sensível a modo (`Edit` / `Client` / `Server`) |
| `list_roblox_skills` | Lista as Skills oficiais do Roblox disponíveis | Antes de usar API que possa ter mudado |
| `get_roblox_skill` | Carrega uma Skill oficial do Roblox | Seguir a orientação atual do Roblox, não a memória do modelo |
| `create_skill` / `edit_skill` | Cria/edita Skill do usuário no Studio | Só sob pedido explícito |
| `submit_feedback` | Envia feedback ao time do Roblox Studio | Quando uma ferramenta falhar de forma inesperada |

### 2.2 Leitura do DataModel

| Ferramenta | Finalidade | Quando usar |
|---|---|---|
| `search_game_tree` | Árvore hierárquica com filtros (path, instance_type, keywords, max_depth) | Exploração inicial; substitui `get_file_tree` |
| `inspect_instance` | Propriedades, atributos e resumo de filhos de uma instância | Ler antes de escrever |
| `script_read` | Código-fonte de um script, com faixa de linhas opcional | Entender a implementação antes de editar |
| `script_search` | Busca difusa por **nome** de script | Achar o caminho de um script quando ele não está onde você espera |
| `script_grep` | Busca de padrão **dentro** do conteúdo de todos os scripts | Localizar referências, rastrear chamadas |

> `script_search` acha pelo nome; `script_grep` acha pelo conteúdo. São complementares, não
> substitutos um do outro.

### 2.3 Escrita e execução

| Ferramenta | Finalidade | Quando usar |
|---|---|---|
| `execute_luau` | Executa Luau no DataModel indicado (`Edit` / `Client` / `Server`) | Ferramenta principal de automação |
| `multi_edit` | Várias edições em um script, criando-o se necessário | Editar scripts do place com precisão |
| `subagent` | Agente especializado (`explore`, `screen_capture`, `unit_test`) | Varredura grande sem poluir o contexto |

> **`execute_luau` roda na thread principal do Studio:** o Studio fica congelado até o código
> ceder. Sempre inclua `task.wait()` em loops longos e divida operações pesadas em lotes.
> O custo de um `.Parent = ...` escala com o tamanho da subárvore inteira, então monte cada lote
> **fora** do DataModel e parentear por lote, nunca a árvore toda de uma vez.

### 2.4 Playtest e verificação

| Ferramenta | Finalidade | Quando usar |
|---|---|---|
| `start_stop_play` | Inicia/encerra o Play | Ciclo de validação |
| `get_console_output` | Saída do console do Studio | Ler erros de servidor e cliente depois do Play |
| `screen_capture` | Captura de tela em modo Edit | Verificação visual |
| `video_capture` | Gravação de vídeo durante o Play | Verificar animação, suavidade, flicker |
| `user_mouse_input` | Mouse: mover, clicar, rolar, esperar | **Interagir** de verdade com a UI |
| `user_keyboard_input` | Teclado: keyDown/keyUp/keyPress/textInput | Interagir com campos e atalhos |
| `character_navigation` | Move o personagem no mundo | Testar mundo, ilhas, ninhos |
| `wait_job_finished` | Espera job assíncrono (geração de asset) | Só quando o resultado é necessário agora |

### 2.5 Geração e assets

| Ferramenta | Finalidade |
|---|---|
| `generate_mesh` | Malha texturizada a partir de prompt |
| `generate_procedural_model` | Modelo de primitives com atributos editáveis |
| `generate_scene` | Cena completa a partir de prompt e/ou imagens |
| `generate_texture` | Re-texturiza malha existente |
| `generate_material` | Gera MaterialVariant |
| `segment_mesh` | Divide malha em partes nomeadas |
| `generate_animation` | Animação nova ou upscale de R6 → R15 |
| `generate_avatar` | Avatar R15 novo e animado |
| `auto_setup_avatar` | Transforma um Model estático em avatar R15 |
| `search_asset` | Busca no Creator Store e no inventário |
| `insert_asset` | Insere asset por ID |
| `store_image` / `upload_image` | Converte imagem local em URI / sobe para o Asset Server |

### 2.6 Open Cloud, plugins e docs

| Ferramenta | Finalidade | Cuidado |
|---|---|---|
| `open_cloud_invoke` | Chamadas autenticadas às APIs Open Cloud | Escopos concedidos pelo criador; nunca envie credenciais à mão |
| `save_place` | Salva o place (equivale a Ctrl+S) | Cada chamada cria versão; não salve a cada edição |
| `list_plugin_actions` / `open_plugin` | Abre/fecha janelas de plugins | Só quando necessário |
| `http_get` | Documentação do Roblox (Engine, Cloud, Performance) | **Somente** URLs `create.roblox.com/docs*` e `github.com/Roblox/libmp` |
| `user_keyboard_input` / `user_mouse_input` | Ver acima | — |

---

## 3. Regras específicas do Hatch Dino

### Rojo é a fonte da verdade

O código local (`src/`) é a fonte da verdade deste projeto. O Rojo sincroniza `src/` com o Studio
via `default.project.json`.

**Consequência prática:**

- **Para alterar código**, edite os arquivos em `src/` no disco. O Rojo leva ao Studio.
- **Para alterar o mundo/instâncias** (ilhas, ninhos, iluminação, decor), use `execute_luau`
  no modo `Edit` e **entenda que o próximo sync do Rojo pode sobrescrever** o que não estiver
  versionado em arquivo.
- Se o Rojo e o Studio divergirem, o Rojo vence para código. Reconecte o plugin Rojo
  (Disconnect → Connect) depois de criar um módulo novo, para evitar módulos duplicados.

### Nunca editar `src/` pelo Studio MCP

`multi_edit` e `execute_luau` mexem no place carregado, não nos arquivos. Editar um script do
`src/` pelo Studio cria divergência com o disco, e o sync do Rojo sobrescreve. Edite no disco.

### Antes de executar qualquer coisa

1. `list_roblox_studios` → descubra o `studio_id` e confirme qual place está aberto.
2. `get_studio_state` → confirme o modo (`Edit`, `Client`, `Server`).
3. Escolha o `datamodel_type` certo: `Edit` para o place, `Server`/`Client` durante o Play.

### Salvamento

`save_place` só quando o usuário pedir ou no fim de um bloco de trabalho. Cada chamada versiona o
place. Não chame após cada edição.

---

## 4. Padrões de orquestração

### Ciclo de validação (o ciclo oficial deste projeto)

```
1. EDIT      → arquivos em src/ no disco
2. LINT      → stylua --check src/ ; selene src/
3. SYNC      → Rojo leva src/ ao Studio
4. PLAY      → start_stop_play(is_start = true)
5. INSPECT   → get_console_output (servidor E cliente) ; screen_capture ; interagir com mouse/teclado
6. DIAGNOSE  → script_grep para achar a origem ; script_read para ler
7. FIX       → corrigir no disco (não no Studio)
8. REPEAT    → voltar ao passo 3
```

### Debug loop

```
DETECT   → get_console_output
LOCATE   → script_grep (conteúdo) + script_search (nome)
READ     → script_read (faixa de linhas se o script for grande)
FIX      → editar em src/ no disco
VERIFY   → lint → sync → play → get_console_output
ITERATE  → máximo 5 voltas; depois reporte o que sobrou
```

### Exploração do projeto

```
STRUCTURE → search_game_tree (instance_type = "BaseScript" para achar todos os scripts)
SCRIPTS   → script_search por nome ; script_grep por padrão ("require", "RemoteEvent")
DETAIL    → inspect_instance nos pontos de entrada ; script_read no código
REPORT    → serviços usados, contagem de scripts, arquitetura, riscos
```

### Operação em lote (com cuidado)

```
SEARCH   → search_game_tree com instance_type/filtros
PLAN     → contar alvos e confirmar com o usuário
WAYPOINT → game:GetService("ChangeHistoryService"):SetWaypoint("Antes: <descricao>")
EXECUTE  → execute_luau em lotes ; parentear cada lote por vez
VERIFY   → inspect_instance em amostras ; reportar "alterados X, verificados Y"
```

---

## 5. Salvaguardas

### Antes da operação

1. **Confira o modo do Studio** antes de qualquer operação. Não execute código de build enquanto
   um Play está ativo — as mudanças se perdem quando o Play termina.
2. **Crie waypoints** antes de operações em lote ou destrutivas:
   ```lua
   game:GetService("ChangeHistoryService"):SetWaypoint("Antes: <descricao>")
   ```
3. **Leia antes de escrever** — `script_read` antes de sobrescrever qualquer script.
4. **Verifique existência** — confirme que o caminho resolve para uma instância real.

### Operações destrutivas

- **Deletar instâncias**: confirme com o usuário antes de `:Destroy()` em instâncias nomeadas ou
  significativas. Partes anônimas e temporárias podem ir sem confirmação.
- **Sobrescrever scripts**: registre a origem anterior (ou ao menos tamanho e funções-chave).
- **Limpar contêineres**: nunca `:ClearAllChildren()` em serviço (Workspace, ServerScriptService)
  sem confirmação explícita.
- **Este projeto**: `src/` é sacred. Não apague nem sobrescreva código-fonte por MCP.

### Segurança no Play

- Não use `execute_luau` para modificar o DataModel durante o Play — as mudanças são perdidas.
- Use `datamodel_type = "Server"` / `"Client"` para o que precisa existir em runtime.
- Encerre o Play (`start_stop_play(is_start = false)`) antes de aplicar correções.

---

## 6. Anti-padrões

### Assumir nomes de ferramenta

```lua
-- ERRADO: grep_scripts não existe no servidor oficial
script_grep("RemoteEvent")
```
```lua
-- CERTO: use script_grep (conteúdo) e script_search (nome) — os dois existem
script_grep("RemoteEvent", studio_id = "...")
script_search("Hatch", studio_id = "...")
```

### Executar sem checar o estado

```lua
-- ERRADO
execute_luau(code = "workspace.Part.Position = ...", datamodel_type = "Edit")
-- CERTO
get_studio_state(studio_id = "...")   → confirma o modo
execute_luau(code = "...", datamodel_type = "Edit", studio_id = "...")
```

### Sobrescrever script às cegas

```lua
-- ERRADO: perde o que já existia
execute_luau(code = 'script.Source = "..."')
```
```lua
-- CERTO
script_read(target_file = "game.ServerScriptService.X", studio_id = "...")
-- entender → mesclar ou confirmar com o usuário → aplicar
```

### Ignorar a saída de erro

```lua
-- ERRADO
execute_luau(code = "...")
-- CERTO
execute_luau(code = "...")  → get_console_output(studio_id = "...")  → se falhou, entre no debug loop
```

### Congelar o Studio

```lua
-- ERRADO: 5000 partes em um loop sem ceder
for i = 1, 5000 do createPart() end
```
```lua
-- CERTO: lote de ~500, com task.wait() entre lotes
for lote = 1, 10 do
    for i = 1, 500 do createPart() end
    task.wait()
end
```
