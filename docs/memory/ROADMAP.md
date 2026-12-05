# Hatch Dino — Roadmap

Prioridade atual: **estabilizar e concluir a V1 antes de ampliar o escopo.**

## V1 — Completo (em andamento)

| Feature | Status | Notas |
|---------|--------|-------|
| Arquitetura server-authoritative | ✅ | ActionRouter + per-player queue |
| 26 espécies, 4 elementos, 4 raridades | ✅ | |
| 4 tipos de ovo com drops ponderadas | ✅ | Basic, Forest, Volcano, Crystal |
| Ilhas + 6 ninhos | ✅ | |
| Produção passiva + offline | ✅ | 50% rate, 8h cap |
| XP e níveis (1–30) | ✅ | |
| Stats individuais (0–10) | ✅ | |
| 7 mutações | ✅ | |
| Fusão (2 same-species) | ✅ | Custo 250 Gems |
| DinoDex (descoberta + resgate manual) | ✅ | `DexService` + 3 telas; schema v2 persiste `dex` |
| Batalha 3v3 vs NPCs | ✅ | Engine + AI + tela `Battle.luau` por turnos |
| Recompensa de batalha creditada | ✅ | `EconomyService.Grant` com `grantId` da battle (2026-12-05) |
| Shop (comprar ovos) | ✅ | |
| Upgrades (produção + incubador) | ✅ | |
| Inventário + favoritos | ✅ | |
| DataStore + Migrations (v1→v2) | ✅ | |
| Economia (Coins, Gems, Food) | ✅ | Grants idempotentes |
| Tutorial | ✅ | Primeira sessão guiada |
| HUD + ConnectionNotice | ✅ | |
| Suíte de testes verde | ✅ | 57 specs / 585 testes (2026-12-05) |

## V1 — Pendente (bloqueadores)

| Feature | Prioridade | Bloqueador |
|---------|-----------|------------|
| Visual polish (modelos 3D, animações) | Média | |
| Tutorial flow completo | Média | |
| Rodada nova de auditoria de segurança | Média | A auditoria Codex de 2026-11-30 foi aplicada em 2026-12; falta uma revisão independente |

## Pós-V1 — Planejado (não implementado)

| Feature | Status | Notas |
|---------|--------|-------|
| PvP | Planejado | Engine pronta, falta matchmaking |
| Rankings | Planejado | Data structure existe, sem UI |
| Dino Racing | Planejado | |
| Skins robóticas / Cosméticos | Planejado | Data structure existe |
| Cruzamento de espécies | Planejado | |
| Clãs | Planejado | |
| Novos biomas | Planejado | |
| Eventos especiais | Planejado | |
| Monetização | Planejado | Preparada (Grant idempotente), sem produtos ainda |

## Não faremos na V1

- Roubo de dinossauros entre jogadores
- Cruzamento de espécies
- Trading
- Clãs
- Batalhas em tempo real
- Missões além do tutorial
