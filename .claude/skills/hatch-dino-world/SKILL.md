---
name: hatch-dino-world
description: Construção de mundo e ilhas do Hatch Dino (IslandBuilder, NestView, IslandService, coordenadas, modelos no ninho). Use antes de modificar arquivos em src/server/World/, src/server/Services/IslandService.luau ou adicionar elementos ao mundo.
---

# Hatch Dino: construção de mundo e ilhas

Fonte de verdade: `docs/ARCHITECTURE.md` seções 3 e 6 (Etapa 3).

## Ilhas no mundo

Cada jogador tem uma ilha própria gerada por código em `Workspace.Islands.Island_<slot>`. O arquivo `.rbxl`/`.rbxlx` não contém as ilhas — elas são construídas em runtime por `IslandBuilder.build`.

### Ciclo de vida

1. `DataService.PlayerLoaded` dispara → `IslandService.onLoaded` reserva um slot livre.
2. Se não houver slot, o jogador entra em fila com retry (até ~60s, 5s entre tentativas).
3. `IslandService.finishLoad` chama `IslandBuilder.build(slot, userId, unlocked, options)`.
4. O modelo é parentado a `Workspace.Islands`.
5. O `RespawnLocation` do jogador é definido; personagens existentes e novos são teleportados.
6. Na saída (`DataService.PlayerLeaving`), o slot é liberado e o modelo destruído.

### Layout das ilhas

```
Config/Island.Layout (table.freeze)
  Columns      = 10          -- ilhas por linha
  Spacing      = 200         -- studs entre centros de ilhas vizinhas
  Size         = 120         -- tamanho do terreno (x e z)
  OriginX      = 500         -- centro da primeira ilha (coluna 1)
  OriginZ      = -900        -- centro da primeira ilha (linha 1)
```

`IslandBuilder.positionFor(slot)` calcula o centro no chão (`y = 0`) por:
```
column = (slot - 1) % Columns
row    = (slot - 1) // Columns
center = Vector3.new(OriginX + column * Spacing, 0, OriginZ + row * Spacing)
```

Linhas crescem em **+Z**, colunas em **+X**. A primeira ilha (slot 1) fica em (500, 0, -900).

`MaxIslands = 100` em `Config/Island`. `IslandService.Start` avisa se `Players.MaxPlayers` exceder esse valor.

## Coordenadas locais da ilha

Sistema de coordenadas relativo ao centro da ilha (`CFrame.new(center)`):

```
+z ───────────────────────────  Frente da ilha (onde o jogador nasce)
│
│   Estrutura principal (z ≈ -42)
│   Incubadora   (z ≈ +40)
│   Área de upgrades (z ≈ +42)
│
-x ─────── +x ───────────────  Esquerda / Direita
```

O jogador nasce em `(0, 0.5, 36)` e o anchor de teleporte é `(0, 4, 36)`. A estrutura fica atrás do ponto de spawn.

## IslandBuilder (`src/server/World/IslandBuilder.luau`)

### API

```lua
IslandBuilder.positionFor(slot: number): Vector3
-- Centro da ilha no chão. Usado para posicionar a ilha no Workspace.

IslandBuilder.build(slot, ownerUserId, unlocked?, nestOptions?): Built
-- Constrói a ilha completa e retorna:
--   model       — Model raiz com atributos Slot e OwnerUserId
--   nests       — map nestId → Model do ninho
--   spawn       — SpawnLocation
--   anchor      — CFrame onde o personagem é teleportado
--   center      — Vector3 do centro no chão
```

### Peças da ilha

| Peça | Descrição |
|---|---|
| Terrain | Part 120×4×120, `Grass`, centro em (0, -2, 0) |
| BuildArea | Part 30×0.4×24, `Sand`, para futuros edifícios do jogador |
| UpgradeArea | Part 24×0.4×20, `SmoothPlastic`, espaço reservado para upgrades |
| MainStructure | Model com chão, 3 paredes e telhado |
| IncubationArea | Model com pad e até `MaxIncubatorSlots` suportes + cúpulas |
| Nests | 6 ninhos em grade 3×2 |
| Spawn | SpawnLocation em (0, 0.5, 36) |

### Cores dos materiais (não alterar sem motivo)

```lua
COLORS = {
    grass      = Color3.fromRGB(95, 160, 80),
    sand       = Color3.fromRGB(220, 200, 150),
    stone      = Color3.fromRGB(150, 150, 155),
    wood       = Color3.fromRGB(140, 100, 65),
    roof       = Color3.fromRGB(170, 70, 60),
    incubator  = Color3.fromRGB(235, 225, 190),
    upgrade    = Color3.fromRGB(110, 170, 210),
}
```

## NestView (`src/server/World/NestView.luau`)

### API

```lua
NestView.build(nestId, ownerUserId, cframe, unlocked, options?): Model
-- Constrói um ninho: base cilíndrica, 4 pedras na borda, ProximityPrompt.

NestView.setDino(model, speciesId?, buildModel)
-- Coloca ou remove o modelo do dinossauro no ninho. O modelo vem de DinoModelFactory.build.

NestView.setUnlocked(model, unlocked)
-- Atualiza a cor da base e o atributo Unlocked.

NestView.setPromptText(model, actionText, objectText)
-- Atualiza textos do ProximityPrompt.
```

### Estrutura do ninho

| Parte | Descrição |
|---|---|
| Base | Cilindro `Shape = Ball`, girado 90° em Z para eixo vertical. Cor: aberto `(150,110,70)`, bloqueado `(80,80,85)` |
| Rim ×4 | 4 Parts nas bordas em ângulos de 45° |
| Prompt | `ProximityPrompt` com `HoldDuration = 0`, `MaxActivationDistance = 12`, `RequiresLineOfSight = false` |
| Dino | Model injetado, colocado sobre a base com `GroundOffset` do `DinoModelFactory` |

**Importante:** o `ProximityPrompt.Triggered` é conectado no **servidor**, não no cliente. O handler confere `player.UserId == ownerUserId`. O cliente não depende de `PromptTriggered` (client-side).

### Posicionamento dos ninhos

```lua
NEST_X = { -28, 0, 28 }   -- colunas (3 ninhos por linha)
NEST_Z = { 14, -10 }       -- linhas (2 linhas)
```

Grade 3 colunas × 2 linhas. A coluna é `(index - 1) % 3 + 1` e a linha é `(index - 1) // 3 + 1`.

## IslandService (`src/server/Services/IslandService.luau`)

### Fluxo de carregamento

```
onLoaded (DataService.PlayerLoaded)
  ├── entries[player] já existe? → retorna (idempotente)
  ├── reserveSlot() → slot livre ou nil
  │   ├── slot livre → finishLoad(player, data, slot)
  │   └── sem slot → fila com retry a cada 5s, até 12 tentativas
```

### Ações registradas

| Ação | Schema | Função |
|---|---|---|
| `AssignNest` | `{ dinoId, nestId }` | Atribui dino ao ninho. Valida: dono do dino, ninho desbloqueado, ninho vazio, dino não está em outro ninho. |
| `UnassignNest` | `{ nestId }` | Remove dino do ninho. Chama `ProductionService.Settle` primeiro para pagar o acumulado. |
| `UnlockNest` | `{ nestId }` | Abre ninho com Coins. Valida ordem (anterior precisa estar aberto), preço em `Island.NestPrices`. |

### Regras de estado

- `nest.dinoId` e `dino.nestId` são mantidos como par de via dupla: toda atribuição altera os dois campos juntos.
- `DataService.MarkDirty` é chamado para `"island"` e `"dinos"` após cada alteração.
- `refreshNest(player, nestId)` sincroniza a view: chama `NestView.setUnlocked` e `NestView.setDino`.

### APIs públicas

```lua
IslandService.GetSlot(player): number?
IslandService.GetIsland(player): Model?
IslandService.GetAnchor(player): CFrame?
IslandService.SetModelBuilder(builder)   -- para testes; padrão é DinoModelFactory.build
IslandService.SetNestTexts(options)       -- textos dos prompts dos ninhos
```

## Futuras pistas e áreas

### Pistas de corrida

- Adicionar em `IslandBuilder.build` como novo Model filho do modelo principal.
- Usar `COLORS` existentes ou adicionar nova paleta.
- Posicionar com `at(x, y, z)` relativo ao centro.
- Para pistas com movimento, usar `Tween` do cliente (`Core/Tween.number`) com path CFrame.
- Registrar área clicável com `ProximityPrompt` ou `ClickDetector` se for interação direta.

### Novas áreas da ilha

- **Área de batalha:** adicionar em `IslandBuilder` como novo Model. O cliente `ArenaController` pode referenciar por nome ou atributo.
- **Decorações:** `Island.Expansions` já tem estrutura para `island.decorations`. `IslandBuilder` deve ler `data.island.decorations` e posicionar os objetos correspondentes.
- **Colecionáveis:** spawn points fixos na ilha, definidos por `IslandBuilder`. O cliente varre por `CollectionService` tag.

### Regras ao adicionar elementos

1. Todo elemento novo é um Model com `PrimaryPart` definido.
2. Cores vêm de `Config` ou de constantes locais — nunca de strings fixas nas telas.
3. Modelos de dino em ninhos respeitam `MAX_PARTS` e `GroundOffset` (ver `hatch-dino-visual`).
4. Teste no emulador de celular: a câmera 3D pode cortar elementos próximos ao chão.
5. `Island.MaxIslands` precisa continuar cobrindo `Players.MaxPlayers` após qualquer mudança de layout.
