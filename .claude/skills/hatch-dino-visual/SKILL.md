---
name: hatch-dino-visual
description: Visuais do Hatch Dino (DinoModelFactory, Rarity, ViewportFrame, Core/Tween, padrões de animação). Use antes de criar animações, VFX, modificar modelos de dino ou ajustar visuais.
---

# Hatch Dino: visuais, modelos, animações e VFX

Fonte de verdade: `docs/ARCHITECTURE.md` seções 2, 5 e 6.

## DinoModelFactory (`src/shared/Visual/DinoModelFactory.luau`)

### Conceito

Modelos 3D de dinossauros feitos apenas com Parts — sem assets externos. Roda no **servidor** (coloca no ninho) e no **cliente** (reutiliza em `ViewportFrame`).

### API

```lua
DinoModelFactory.build(speciesId: string): Model
-- Devolve um Model com:
--   PrimaryPart     — corpo (Body)
--   Attributes: SpeciesId, Element, Rarity, GroundOffset
--   Nome: nome da espécie ou "Unknown" para espécie desconhecida
```

### Convenções do modelo

| Regra | Valor |
|---|---|
| Partes máximas | `MAX_PARTS = 12` |
| Orientação | Frente para **-Z** |
| PrimaryPart | Corpo (`Body`), na origem `(0,0,0)` |
| Colisão | Todas as Parts: `Anchored = true`, `CanCollide = false`, `CanTouch = false`, `CanQuery = false` |
| Material | `SmoothPlastic` (exceto elemento Fire: `Neon` na chama e ponta da cauda) |
| GroundOffset | Atributo numérico: distância do pivô até o chão. Usado por `NestView.setDino` para apoiar o modelo na base do ninho |

### Estrutura do modelo (parts)

```
Body      — bola 3.0, centro (0,0,0), cor do elemento
Belly     — bola 2.4, (0,-0.35,-0.55), cor belly
Head      — bola, tamanho varia por espécie (hash), (0,1.5,-1.5)
EyeLeft   — bola 0.55, (-0.6, eyeY, eyeZ), EYE_COLOR
EyeRight  — bola 0.55, (0.6, eyeY, eyeZ), EYE_COLOR
FootLeft  — bola 1.0, (-0.8,-1.4,-0.6), 15% mais escuro
FootRight — bola 1.0, (0.8,-1.4,-0.6), 15% mais escuro
Tail      — bola 1.5, (0,-0.3, tailLength+0.1), cor do corpo
TailTip   — bola 0.9, (0,0.3, tailLength+1.1), Neon para Fire
+ Features do elemento (1-2 parts)
+ Gem (Epic/Legendary): bola 0.6, (0,2.4,-2.3), Neon, cor da raridade
```

### Variação por espécie

O `hash(speciesId)` gera um número estável que varia:

- **Tom (tone):** ±8% de claridade/escurecimento
- **Tamanho da cabeça:** `2.1 + (seed % 3) * 0.2` (3 variações)
- **Comprimento da cauda:** `1.6 + ((seed // 3) % 3) * 0.3` (3 variações)

### Features por elemento

| Elemento | Parts adicionais |
|---|---|
| Fire | `Flame` (bola 0.95, Neon, accent) |
| Water | `HeadFin`, `BackFin` (blocks pequenos) |
| Nature | `LeafLeft`, `LeafRight` (blocks inclinados 32°) |
| Earth | `SpikeFront`, `SpikeBack` (blocks girados 45°) |

### Fallback

Espécie desconhecida: modelo cinza (`FALLBACK_PALETTE`), sem features de elemento, sem gem.

## Rarity (`src/shared/Visual/Rarity.luau`)

### API

```lua
Rarity.Order      -- { "Common", "Rare", "Epic", "Legendary" } (table.freeze)
Rarity.Styles     -- table.freeze do STYLES
Rarity.rank(rarity): number   -- 1 a 4, 0 para desconhecida
Rarity.get(rarity): Style     -- fallback para Common
```

### Style por raridade

| Raridade | Cor (texto/UI) | Cor escura | Escala modelo |
|---|---|---|---|
| Common | `(156, 178, 150)` | `(96, 118, 92)` | 1.0 |
| Rare | `(70, 172, 252)` | `(32, 104, 188)` | 1.1 |
| Epic | `(194, 96, 236)` | `(122, 44, 168)` | 1.25 |
| Legendary | `(255, 200, 44)` | `(212, 124, 12)` | 1.4 |

**Fonte única para UI e modelos 3D.** Nunca duplique essas cores em telas ou builders.

## ViewportFrame — Exibição de modelos na UI

### Padrão atual

As telas (Inventory, DinoDetails, HatchReveal) exibem modelos usando `ViewportFrame`:

1. Criar `ViewportFrame` com `ViewportFrame.CurrentCamera = Instance.new("Camera")`.
2. Chamar `DinoModelFactory.build(speciesId)` para obter o Model.
3. Posicionar a câmera para enquadrar o modelo.
4. Parentar o modelo ao `ViewportFrame`.

### Regras

- O modelo já vem com `PrimaryPart` e `GroundOffset` — use-os para alinhar.
- `TweenService` no ViewportFrame: `TweenService:Create()` aplica o destino imediatamente em testes.
- Não compartilhe o mesmo `Model` entre `ViewportFrame` e ninho do mundo — clone com `model:Clone()`.
- Limpe `ViewportFrame:ClearAllChildren()` ao trocar de espécie.

## Core/Tween (`src/client/Core/Tween.luau`)

### API

```lua
Tween.to(instance, properties, duration?, style?, direction?): Tween
-- Anima propriedades de GUI. Duração padrão 0.2s, Quad Out.

Tween.lerp(from, to, alpha): number
-- Interpolação linear (testável).

Tween.number(from, to, duration, onStep): () -> ()
-- Anima um número ao longo do tempo. Devolve função de cancelamento.
-- Easing: ease-out quadrático: 1 - (1-α)²

Tween.pop(guiObject, peak?): ()
-- Pulso de escala em UIScale. Peak padrão 1.12, duração 0.25s, Back Out.
-- Para feedback de toque e recompensa.
```

### Padrões de animação na UI

| Padrão | Uso | Implementação |
|---|---|---|
| **Fade in/out** | Abertura/fechamento de telas | `Tween.to(window, { BackgroundTransparency = ... }, 0.3)` |
| **Slide** | Painéis laterais, HUD | `Tween.to(frame, { Position = ... }, 0.25, Quad, Out)` |
| **Pop** | Feedback de toque, level up | `Tween.pop(button)` — cria `UIScale` filho |
| **Count-up** | Números de moeda, XP | `Tween.number(from, to, duration, onStep)` |
| **Sequência** | Hatch reveal, fusão | Combinar `Tween.to` + `Tween.number` + `task.delay` |

### Convenções

- Durações entre **0.15s e 0.4s**. Nada mais longo que 0.6s na UI.
- Easing padrão: `Quad Out` para entradas, `Quad In` para saídas.
- `Tween.number` para valores numéricos visíveis ao usuário (moedas, XP, timers).
- `Tween.pop` em botões após ação bem-sucedida.
- Sequências complexas usam `task.delay` entre tweens, nunca `wait()`.

## VFX e partículas — Recursos planejados

> **Diferença importante:** o projeto ainda não tem sistema de VFX/partículas. Os itens abaixo são planejados, não implementados.

### O que está planejado (ver GDD e ARCHITECTURE)

| Recurso | Status | Local |
|---|---|---|
| Partículas de hatch (eclosão) | Planejado | `HatchReveal` screen |
| Brilho em dino Epic/Legendary | Parcial — gem Neon no modelo | `DinoModelFactory` |
| Efeitos de fusão | Planejado | `Fusion` screen |
| VFX de batalha (impactos, projéteis) | Planejado | `Battle/` (cliente) |
| Partículas de coleta de moedas | Planejado | `ProductionService` feedback |

### Diretrizes quando implementar

1. **Criar um módulo `src/client/Core/Vfx.luau`** com API similar a `Tween`:
   ```lua
   Vfx.spawn(template, parent, position?): () -> ()
   Vfx.sequence({...}): () -> ()
   ```
   Devolver função de cleanup. Nunca deixar partículas órfãs.

2. **Templates de partícula** vivem em `ReplicatedStorage.Assets.Particles` (criar ao implementar).
   Nomes seguem padrão `Element_<Acao>` (ex: `Fire_Impact`, `Water_Heal`).

3. **Performance:** limitar partículas ativas por jogador (ex: máx 20).
   Reutilizar objetos com `ParticleEmitter.Enabled` ao invés de `Instance.new`/`Destroy` repetido.

4. **Cores dos elementos** para VFX: usar as paletas de `DinoModelFactory.PALETTES` — consistência visual.

## Skins robóticas e acessórios — Planejado

### Estrutura preparada (não implementada)

O `DinoModelFactory` já tem estrutura para extensões:

- `addElementFeatures` injeta 1-2 parts por elemento → padrão similar para acessórios.
- `Rarity.style.modelScale` já escala o modelo → skins poderiam alterar paleta.
- `cosmetics.equipped` em `PlayerData` já existe → string do acessório equipado.

### Quando implementar

1. Criar `DinoModelFactory.applyAccessories(model, cosmetics)` que adiciona/remove parts por slot.
2. Slots: `hat`, `back`, `wing`, `tail`. Cada slot é um nome de part filho do Model.
3. Acessórios são Models separados em `ReplicatedStorage.Assets.Accessories` (não existe ainda).
4. `NestView.setDino` já recebe o Model pronto — acessórios são aplicados antes de exibir.

## Regras gerais de visuais

- **Nenhuma cor hardcoded** em telas ou builders. Use `Colors.luau`, `Rarity.luau` ou `DinoModelFactory.PALETTES`.
- **Nenhum asset externo** no MVP. Tudo via Parts e `Instance.new`.
- **Nomes de parts** devem ser legíveis (`Body`, `Head`, `Flame`) — são usados em `FindFirstChild` pelo cliente.
- **ViewportFrame** em telas: sempre defina `CurrentCamera`. Sem câmera, o modelo não aparece.
- **UTF-8 sem BOM** em todos os arquivos `.luau`. BOM quebra Lune e luau-lsp.
- **Tamanho de modelo:** respeite `MAX_PARTS = 12`. Se precisar de mais, aumente o limite com justificativa.
