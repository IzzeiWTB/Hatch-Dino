# Hatch Dino — Key Decisions

Decisões arquiteturais e de design com sua justificativa. Quando o código diverge do planejado original, a divergência é registrada como nota.

## Arquitetura

| Decisão | Data | Contexto | Status |
|---------|------|----------|--------|
| Server-authoritative | 2026-10 | Cliente envia intenções; servidor valida tudo | ✅ Implementado |
| ActionRouter como único ponto de entrada de ações | 2026-10 | Centraliza validação, rate limit, dedup de requestId | ✅ Implementado |
| Cliente puramente UI, sem lógica de gameplay | 2026-10 | Separação de responsabilidades | ✅ Implementado |
| `--!strict` em todo arquivo novo | 2026-10 | Type safety | ✅ Implementado |
| Módulos puros separados do Roblox | 2026-10 | Testabilidade fora do Studio | ✅ Implementado |
| `require` por instância, não `require(id)` | 2026-10 | Compatível com qualquer versão do Roblox | ✅ Implementado |
| `table.freeze()` em configs e outputs | 2026-10 | Imutabilidade | ✅ Implementado |
| DataStore com lock próprio via `UpdateAsync` | 2026-10 | Evita corrida e corrupção | ✅ Implementado |
| Migrations sequenciais, rejeitam versões futuras | 2026-11 | Preserva progresso de jogadores antigos | ✅ Implementado |
| Economy grants idempotentes via grantId único | 2026-11 | Evita crédito duplicado | ✅ Implementado |
| Produção offline calculada no servidor | 2026-11 | `OfflineRate = 0.5`, `OfflineCapSeconds = 8h` | ✅ Implementado |
| Sem relógio do cliente | 2026-10 | Servidor usa `os.time()`; cliente usa `GetServerTimeNow()` | ✅ Implementado |
| Rojo para sync src/ → Studio | 2026-10 | Fonte de verdade é o disco | ✅ Implementado |
| Lune para testes headless | 2026-11 | CI + validação local | ✅ Implementado |
| `BattleService` mora em `src/server/Services/` | 2026-12 | Ele tem estado de jogador e concede economia — não é engine pura. A engine (`BattleEngine`, `Rewards`, `NpcAI`) fica em `src/server/Battle/` | ✅ Implementado |
| Schema de save v2 inclui `dex` | 2026-12 | Descobertas, desbloqueios e recompensas resgatadas do DinoDex passam a persistir | ✅ Implementado |
| `Modal` fecha só com clique fora do painel | 2026-12 | Overlay é um TextButton de tela cheia e recebia cliques destinados aos filhos do painel | ✅ Implementado |
| Linhas com largura fixa ao lado usam colunas proporcionais, não `UIListLayout` | 2026-12 | No eixo do layout o tamanho = `Scale * parentSize + Offset` e os filhos são empilhados em sequência: filhos com `Scale` não descontam irmãos fixos e transbordam a linha | ✅ Implementado |

## Game Design

| Decisão | Data | Contexto | Status |
|---------|------|----------|--------|
| Sem roubo de dinossauros na V1 | 2026-10 | GDD §3 | ✅ Nenhum mecanismo de roubo/troca implementado |
| 26 espécies planejadas | 2026-10 | Expandido de ~12 do GDD original | ⚠️ DIVERGÊNCIA: GDD diz ~12, código tem 26. **Código é fonte de verdade.** |
| 4 tipos de ovo (Basic, Forest, Volcano, Crystal) | 2026-11 | GDD diz 3; Crystal adicionado depois | ⚠️ DIVERGÊNCIA: GDD diz 3, código tem 4. |
| Raridades: 8C, 8R, 5E, 5L | 2026-10 | Distribuição planejada | ✅ Implementado exatamente |
| Elementos: Fire, Water, Nature, Earth | 2026-10 | GDD §9 | ✅ Implementado |
| Fire > Nature > Water > Fire | 2026-10 | Ciclo de vantagens | ✅ Implementado |
| Earth é defensivo (0.9x dano recebido) | 2026-10 | Sem vantagem ofensiva | ✅ Implementado |
| Níveis 1–30 | 2026-10 | GDD §5 | ✅ Implementado |
| Stats individuais 0–10 | 2026-10 | GDD §5 | ✅ Implementado |
| Fusão não apaga descobertas da DinoDex | 2026-11 | `dex.discovered` é separado de `dinos` | ✅ Implementado |
| Recompensas DinoDex com resgate manual | 2026-11 | Cliente solicita, servidor valida e credita | ✅ Implementado |
| Batalha 3v3, todos em campo, ordem por velocidade | 2026-10 | GDD §10 | ✅ Implementado |
| Moedas nunca são convertidas entre si | 2026-10 | Gems não viram Coins | ✅ Implementado |

## Economia

| Decisão | Data | Contexto | Status |
|---------|------|----------|--------|
| 3 moedas: Coins, Gems, Food | 2026-10 | Cada uma com finalidade clara | ✅ Implementado |
| Coins: moeda principal (produção, compras) | 2026-10 | GDD §3 | ✅ Implementado |
| Gems: moeda premium | 2026-10 | Futuramente Robux | ✅ Implementado (data structure, sem monetização) |
| Food: alimentação + XP | 2026-10 | GDD §8 | ✅ Implementado |
| Nest coleta usa `Economy.Add`, não `Grant` | 2026-11 | Evita estourar histórico de 256 grants | ✅ Implementado |
| Eventos únicos usam `Economy.Grant` com grantId | 2026-11 | Idempotente | ✅ Implementado |

## Prioridades

- V1 = estabilizar e concluir. Não expandir escopo.
- Features futuras (NÃO implementadas): Dino Racing, Skins robóticas, Cosméticos, Cruzamento, Clãs, Novos biomas, Eventos especiais, PvP, Rankings, Monetização, Evolução e alimentação (conforme estado real).
