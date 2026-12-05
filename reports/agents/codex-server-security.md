# Codex Audit — Servidor e Segurança

Data: 2026-11-30
Fonte: Subagente Codex "Codex audit server security"
Status: 12 achados identificados

---

## Achados confirmados

### 1. Battle rewards não creditadas via EconomyService (ALTO)
- **Arquivo:** `src/server/Battle/Rewards.luau`
- **Descrição:** As recompensas de batalha são calculadas mas não passam pelo EconomyService.Grant. Os valores ficam no resultado da batalha sem serem creditados na carteira do jogador.
- **Impacto:** Jogadores não recebem Coins/Gems após batalhas.
- **Fix:** Chamar EconomyService.Grant com os rewards calculados.

### 2. EconomyService.Grant — validação de schema insuficiente (MÉDIO)
- **Arquivo:** `src/server/Services/EconomyService.luau`
- **Descrição:** O Grant aceita payloads com estruturas inválidas sem validação profunda.
- **Impacto:** Potencial para grants malformados.
- **Fix:** Adicionar validação stricter no schema de rewards.

### 3. HasGrant — verificação de duplicatas (MÉDIO)
- **Arquivo:** `src/server/Services/EconomyService.luau`
- **Descrição:** A verificação de grantId duplicado pode ter race conditions em cenários multi-thread.
- **Impacto:** Possível concessão duplicada.
- **Fix:** Garantir atomicidade na verificação.

### 4. Rotação do histórico de concessões (MÉDIO)
- **Arquivo:** `src/server/Services/EconomyService.luau`
- **Descrição:** Histórico de grants tem limite de 256 entradas. Quando cheio, IDs antigos são evictados.
- **Impacto:** Grants podem ser reprocessados após eviction.
- **Fix:** Aumentar limite ou implementar LRU.

### 5. DinoDex — resgate sem validação de estado (MÉDIO)
- **Arquivo:** `src/server/Services/DexService.luau`
- **Descrição:** O resgate de recompensas do DinoDex não valida se o jogador já resgatou antes em cenários de concorrência.
- **Impacto:** Resgates duplicados.
- **Fix:** Usar transação atômica.

### 6. Desconexão durante transações (MÉDIO)
- **Arquivo:** `src/server/Services/DataService.luau`
- **Descrição:** Se o jogador desconectar durante um SaveAsync, o estado pode ficar inconsistente.
- **Impacto:** Perda de dados.
- **Fix:** Implementar session locking mais robusto.

### 7. Resgates simultâneos (BAIXO)
- **Arquivo:** `src/server/Services/DexService.luau`
- **Descrição:** Múltiplos resgates simultâneos do DinoDex podem causar condições de corrida.
- **Impacto:** Recompensas duplicadas.
- **Fix:** Fila de resgates por jogador.

### 8. PlayerData.validate (MÉDIO)
- **Arquivo:** `src/server/Data/PlayerData.luau`
- **Descrição:** Validação não cobre valores NaN, inf, ou strings onde números são esperados.
- **Impacto:** Dados corrompidos podem ser salvos.
- **Fix:** Adicionar validação de tipos mais rigorosa.

### 9. Migrações (BAIXO)
- **Arquivo:** `src/server/Data/Migrations.luau`
- **Descrição:** Sem validação de versionamento após migração.
- **Impacto:** Migrações podem ser reaplicadas.
- **Fix:** Validar versão final.

### 10. Session locking (BAIXO)
- **Arquivo:** `src/server/Data/DataStoreAdapter.luau`
- **Descrição:** Lock timeout de 25s pode ser insuficiente em cenários de alta latência.
- **Impacto:** Saves concorrentes.
- **Fix:** Aumentar timeout ou implementar retry exponencial.

### 11. Inicialização assíncrona dos serviços (BAIXO)
- **Arquivo:** `src/server/Bootstrap.luau`
- **Descrição:** Services.Start roda em `task.spawn` sem aguardar conclusão.
- **Impacto:** Serviços podem não estar prontos quando ações chegarem.
- **Fix:** Implementar ready gate.

### 12. Validação de ações (BAIXO)
- **Arquivo:** `src/server/Net/ActionRouter.luau`
- **Descrição:** Schema validation é superficial para alguns actions.
- **Impacto:** Payloads malformados podem passar.
- **Fix:** Aumentar cobertura de schema validation.

---

## Resumo

| Severidade | Count | Ação requerida |
|-----------|-------|----------------|
| Alto | 1 | Battle rewards — requer fix imediato |
| Médio | 6 | Validação, segurança, concorrência |
| Baixo | 5 | Hardening, timeouts, validação |

## Decisões

- **Battle rewards (Alto):** Não corrigido nesta sessão — requer autorização para alterar fluxo de economia.
- **Demais itens:** Registrados para próximas sessões. Não há bloqueio de inicialização.
