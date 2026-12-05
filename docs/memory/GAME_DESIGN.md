# Hatch Dino — Game Design Reference

Fonte de verdade do design. Detalhes de implementação estão em `docs/ARCHITECTURE.md`.
Valores numéricos específicos estão em `src/shared/Config/`.

## Conceito

Simulador de incubação, coleção, progressão e batalhas de dinossauros na Roblox.
O jogador começa com uma pequena ilha pré-histórica e constrói um império de dinossauros.

**Loop central:**
```
comprar ovos → incubar → chocar → atribuir ao ninho → produzir moedas →
melhorar ilha/upgrades → alimentar e evoluir → batalhar contra NPCs → coletar mais
```

## Espécies

- **26 espécies** planejadas e implementadas (código é fonte de verdade).
- GDD original mencionava ~12. O elenco foi expandido.

### Raridades (8C, 8R, 5E, 5L)

| Raridade | Count | Produção base | Cor |
|----------|-------|---------------|-----|
| Common | 8 | 1 coin/s | Verde musgo |
| Rare | 8 | 4 coin/s | Azul |
| Epic | 5 | 15 coin/s | Roxo |
| Legendary | 5 | 50 coin/s | Dourado |

### Elementos

| Elemento | Vantagem sobre | Defesa especial | Cor |
|----------|---------------|-----------------|-----|
| Fire | Nature (1.5x) | — | Laranja |
| Water | Fire (1.5x) | — | Azul |
| Nature | Water (1.5x) | — | Verde |
| Earth | — | 0.9x dano recebido | Marrom |

Ciclo: Fire → Nature → Water → Fire. Earth é defensivo.

## Ovos

| Ovo | Preço (Coins) | Incubação | Drop table |
|-----|---------------|-----------|------------|
| Basic Egg | 100 | 30s | 8 Common + 8 Rare |
| Forest Egg | 1,500 | 5min | 14 Rare + 5 Epic + 4 Legendary |
| Volcano Egg | 12,000 | 30min | 5 Epic + 5 Legendary |
| Crystal Egg | 50,000 | 1h | 10 Legendary only |

> **Nota:** GDD menciona 3 ovos. Crystal Egg foi adicionado posteriormente.

## Moedas

| Moeda | Uso | Obtenção |
|-------|-----|----------|
| Coins | Comprar ovos, comida, upgrades, expandir ilha | Produção de ninhos, batalhas, recompensas |
| Gems | Cosméticos (futuro) | Recompensas de DinoDex, tutoriais |
| Food | Alimentar dinossauros (XP) | Compra com Coins, recompensas, batalhas |

> **Regra:** Gems nunca viram Coins, ovos ou tentativas aleatórias pagas.

## Dinossauros

- **Níveis:** 1 a 30
- **Stats individuais:** 0 a 10 pontos (hp, attack, defense, speed)
- **XP curve:** Base + Step × (n-1) + Curve × (n-1)(n-2)/2 → 20, 35, 55, 80...
- **Mutações:** 7 tipos (balanced, strong_hp, strong_atk, strong_def, strong_spd, elite, ancient, swift)
- **Fusão:** 2 dinos mesma espécie → 1 dino com stats individuais melhorados (custo: 250 Gems)

## Ilhas e Ninhos

- 1 ilha por jogador, gerada por código
- 6 slots de ninho inicialmente
- Produção passiva baseada em espécie + raridade + nível + upgrades
- Offline: 50% da taxa, máximo 8 horas
- Acúmulo online: até 1h de produção por ninho

## Batalhas

- 3v3, turnos por velocidade
- Cliente antecipa animações; servidor valida tudo
- Recompensas calculadas pelo servidor (coins, food, XP)
- Descoberta de espécies por vitória em batalha

## DinoDex

- Descoberta por: eclosão de ovos + derrotar espécies em batalha
- Recompensas por milestones de descobertas (resgate manual)
- Idempotente: mesma descoberta não creditada duas vezes
- Fusão não apaga descobertas

## Fora do escopo V1

- Dino Racing
- Skins robóticas / Cosméticos
- Cruzamento de espécies
- Clãs
- Novos biomas
- Eventos especiais
- PvP (engine pronta, falta matchmaking)
- Rankings (data structure existe, sem UI)
- Monetização (preparada mas não ativa)
- Missões além do tutorial
