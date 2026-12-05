# Hatch Dino — Lessons Learned

Aprendizados registrados durante o desenvolvimento. Não repetir erros.

## Arquitetura

1. **Fonte de verdade é o disco, não o Studio.** Instâncias editadas diretamente no Studio são perdidas no próximo sync do Rojo. Sempre edite em `src/` e deixe o Rojo sincronizar. Após criar um módulo novo, reconecte o Rojo (Disconnect → Connect) — módulos novos podem duplicar no place.

2. **Bootstrap precisa de ordem: Init antes de Start.** Todos os `Init` terminam antes do laço de `Start`. O router recusa ações sem dados carregados (`NOT_LOADED`).

3. **`task.spawn` não cria barreira de prontidão.** Funciona porque os `Start` examinados fazem setup inicial sem yield antes de conectar. Se um serviço futuro precisar esperar outro, usar `Promise` ou `task.wait()` explícito.

4. **Grant history limit (256) é real.** Não usar `Grant` para eventos frequentes (coleta de ninho). Usar `Economy.Add` sem `yield`. `Grant` é para eventos únicos (DinoDex, tutorial, battle).

5. **`UpdateAsync` é o único método seguro para DataStore.** `SetAsync` pode causar perda de dados em concorrência. Nunca usar.

6. **Migrations devem ser idempotentes.** O passo 1 da migração v1→v2 já verifica `data.dex == nil` antes de criar — reexecutar não duplica dados.

## Testes

7. **Harness precisa fakear todas as dependências globais.** `DataStoreService`, `HttpService`, `RunService` são fakes. ✅ Resolvido em 2026-12: o remote `GameEvent` saiu do contrato do cliente (`GameEventController` usa `Signal`), então não há mais o que fakear; os specs de UI de inventory/nest/integration existem e passam.

8. **`GuiInstance` precisa criar `.Instance` para tipos base.** TextLabel não tem `.Instance` no Roblox real, mas código cliente pode acessar `.Instance.Visible`. ✅ Resolvido em 2026-12: `wrap()` usa `proxies[value:GetAttribute("HarnessProxyId")]`, sem depender de `_members`.

9. **Handler errors devem ser isolados por spec.** `takeHandlerErrors` acumula entre specs — specs que intencionalmente disparam erros poluem specs subsequentes. ✅ Resolvido em 2026-12: `tests/run.luau` limpa o buffer ao final de cada spec.

10. **Config drift é inevitável.** Cada mudança em `Species.luau`, `Eggs.luau` ou `Economy.luau` deve ser acompanhada de atualização nos testes correspondentes. Considerar gerar expectations de teste a partir da própria config.

11. **`math.random()` nunca.** Todo RNG deve usar `Random.new(seed)` ou o módulo `Rng`. `math.random()` é não-determinístico e causa flaky tests.

## Gameplay

12. **Fusão não deve apagar DinoDex.** `dex.discovered` é separado de `dinos`. Ao fundir, remover dino antigo mas manter a descoberta no dex.

13. **Validação de save deve ser defensiva.** `PlayerData.validate` deve verificar tipos antes de comparar valores. `xp` string causa crash na comparação `< 0`. Usar `pcall` no loader. ✅ Resolvido em 2026-12: helpers `isFinite` / `isIntInRange` / `isFlag` / `isFlagMap` / `isCountMap`, validação campo a campo e loader protegido com `pcall`.

14. **Batalha: rewards calculadas ≠ rewards creditadas.** `Rewards.compute` retorna valores, mas `BattleService` deve chamar `EconomyService.Grant` para creditar. Esquecer esse passo = jogador vence mas não recebe. ✅ Resolvido em 2026-12: `BattleService` chama `Grant` com `grantId = Rewards.grantId(battleId)`. Detalhe fino: `dinoXp` só entra no mapa quando `xp > 0` — um mapa vazio é rejeitado pela validação "tudo ou nada" da concessão.

19. **Mapas de concessão precisam de pelo menos uma entrada.** A validação do `EconomyService.Grant` é tudo ou nada: um mapa vazio (ou com zero em tudo) invalida a concessão inteira. Construir mapas só com valores positivos.

## Interface

20. **`UIListLayout` empilha filhos em sequência e não desconta irmãos de tamanho fixo.** No eixo do layout o tamanho de um filho é `Scale * parentSize + Offset`. Dois filhos com `Scale = 0.5` dentro de uma linha de largura W ocupam W cada (2 × 0.5W) e transbordam — somados ao padding, saem da linha. Sintoma clássico: uma coluna de largura fixa empurrada para fora do painel (medido: 898.8→975.8 contra borda em 885.1). Correção: usar colunas proporcionais ancoradas por `Position`/`Size` em escala, sem `UIListLayout` na linha.

21. **`LayoutOrder` precisa ser explícito quando há filhos de tamanhos diferentes.** Com `SortOrder = LayoutOrder`, empates mantêm a ordem de inserção e um filho com `LayoutOrder = 1` vem depois dos irmãos com 0. Fixar a ordem de cada filho da linha (Nome 1, Barra 2, Valor 3) evita o valor renderizar ao lado do nome.

22. **Soma da largura dos filhos de uma linha precisa fechar em W.** Com name (80) + padding (8) + barra (`1, -136`) + padding (8) + valor (40) = W exato. Barras com `1, -128` deixavam 8 px de transbordo além da borda do painel.

## Infraestrutura

15. **MCP Studio pode não ter acesso a APIs.** Em máquinas sem autenticação KPA, o Studio retorna 403. O harness detecta e usa in-memory fallback automaticamente.

16. **Lune 0.11.1 executa 57 specs / 585 testes em ~60s.** Nenhum timeout observado. Ambiente headless funciona bem para CI.

17. **Skills especializadas carregam sob demanda.** Não carregar todas as skills simultaneamente. O `hatch-dino-orchestrator` escolhe o conjunto mínimo por tarefa.

18. **Memória compartilhada entre agentes.** Usar `docs/memory/` como fonte de verdade persistente. Agentes Claude Code e Codex consultam antes de iniciar tarefas. Somente o coordenador consolida alterações.

23. **`screen_capture` do Studio MCP desloca a imagem ~57 px na vertical.** A faixa azul do Studio ocupa o topo da captura: coordenada real = `y_imagem − 57`. Clicar na coordenada da imagem erra o alvo em ~57 px. Medir com `AbsolutePosition`/`AbsoluteSize` via `execute_luau` para confirmar em vez de confiar no olho.

24. **`user_mouse_input` exige `mouse_button: "left"`** — sem esse campo o clique não acontece.

25. **`string.find` trata `+`, `-` e `.` como operadores de padrão.** Buscas como `string.find(src, "260 + 120 + 16")` dão falso negativo. Usar `string.find(src, needle, 1, true)` (busca literal) ou comparar trechos por dump direto.

26. **`%"` não é escape válido em Luau.** Código enviado a `execute_luau` com `%"` falha com "Failed to parse command code". Usar aspas simples e aspas duplas literais dentro: `'Name = "Bar"'`.

27. **Rojo sincroniza sozinho após editar o disco.** O `ModuleScript.Source` no Studio já reflete o arquivo novo — basta esperar o sync e comparar a fonte com o arquivo (sem mexer na instância pelo Studio).

