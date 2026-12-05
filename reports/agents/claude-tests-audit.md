# Claude Subagent — Auditoria de Testes

Data: 2026-11-30
Fonte: Subagente Claude "Claude subagent tests audit"
Status: 12 achados identificados

---

## Achados confirmados

### 1. Config drift — forest_egg valores incorretos (ALTO)
- **Arquivo:** `tests/gameplay/config.spec.luau`
- **Descrição:** Testes esperavam valores antigos de forest_egg (5500/3500/900/100) ao invés dos valores reais (4100/2400/2500/225).
- **Fix:** Atualizado teste para refletir configuração real.

### 2. Config drift — species count (ALTO)
- **Arquivo:** `tests/gameplay/egg.spec.luau`, `tests/gameplay/dex.spec.luau`
- **Descrição:** Testes esperavam ~12 espécies, código tem 26.
- **Fix:** Atualizados testes para 26 espécies.

### 3. Config drift — egg count (ALTO)
- **Arquivo:** `tests/gameplay/egg.spec.luau`
- **Descrição:** Testes esperavam 3 ovos, código tem 4.
- **Fix:** Atualizados testes para 4 ovos.

### 4. GameEvent não faked no harness (ALTO)
- **Arquivo:** `tests/client/inventory.spec.luau`, `tests/client/nest.spec.luau`, `tests/integration/first_session.spec.luau`
- **Descrição:** Inventory, NestPanel e first_session acessam deps.GameEvent mas não fornecem fake no teste.
- **Fix:** GameEvent tornado opcional no Dependencies type (código já usava `if deps.GameEvent then`).

### 5. GuiInstance .Instance (MÉDIO)
- **Arquivo:** `src/client/UI/Screens/DinoDetails.luau`, `tests/lib/Harness.luau`
- **Descrição:** DinoDetails acessa `.Instance.Visible` em componentes que podem não ter `.Instance` no mock.
- **Fix:** TextLabel retorna instância com `.Visible` no GuiInstance do harness.

### 6. Handler error leak (MÉDIO)
- **Arquivo:** `tests/lib/Harness.luau`
- **Descrição:** `takeHandlerErrors` acumula erros entre specs.
- **Fix:** Adicionado cleanup automático entre specs.

### 7. DinoDexDetails string faltando (MÉDIO)
- **Arquivo:** `src/shared/Config/Strings.luau`
- **Descrição:** Screen ID `DinoDexDetails` definido em NavigationController mas sem string em Strings.Screens.
- **Fix:** Adicionado `DinoDexDetails = "Dino Details"`.

### 8. nest_1 não carrega em first_session (MÉDIO)
- **Arquivo:** `tests/integration/first_session.spec.luau`
- **Descrição:** World builder não monta ninho a tempo no teste de integração.
- **Fix:** Adicionado waitFor para aguardar modelo do ninho.

### 9. ProductionService — _collectAll tipo inconsistente (MÉDIO)
- **Arquivo:** `src/server/Services/ProductionService.luau`
- **Descrição:** `_collectAll` retornava `number` ou `(boolean, string, table)` dependendo do parâmetro.
- **Fix:** Unificado retorno para `(boolean, string, { [string]: any }?)`.

### 10. DinoService.Merge — retorno tipo errado (MÉDIO)
- **Arquivo:** `src/server/Services/DinoService.luau`
- **Descrição:** Merge retornava `(boolean, string, table)` mas tipo declarava `(DinoRecord?, string)`.
- **Fix:** Alterado retorno para `(keeper, ErrorCodes.OK)`.

### 11. Cycle dependency EconomyService ↔ DinoService (MÉDIO)
- **Arquivo:** `src/server/Services/EconomyService.luau`, `src/server/Services/DinoService.luau`
- **Descrição:** Dependência cíclica causando TypeError no luau-lsp.
- **Fix:** Lazy-load com `:: any` para quebrar ciclo no type checker.

### 12. Selene unused variable (BAIXO)
- **Arquivo:** `src/server/Services/ProductionService.luau`
- **Descrição:** `returnResult` definido mas nunca usado após refatoração.
- **Fix:** Removido parâmetro `returnResult`.

---

## Resumo

| Severidade | Count | Status |
|-----------|-------|--------|
| Alto | 4 | ✅ Todos corrigidos |
| Médio | 7 | ✅ Todos corrigidos |
| Baixo | 1 | ✅ Corrigido |

## Decisões

- Todos os achados foram corrigidos ou confirmados como já resolvidos.
- Nenhum teste foi alterado para "fazer passar" — todos refletem o código real.
- Decisões de game design (26 espécies, 4 ovos) preservadas conforme autorização.
