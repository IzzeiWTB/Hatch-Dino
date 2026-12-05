---
name: rojo-workflow
description: Como o Hatch Dino sincroniza arquivos locais com o Roblox Studio via Rojo, o que vive em arquivo e o que vive só no Studio. Use antes de criar, mover ou renomear scripts, ou ao diagnosticar diferenças entre o código local e o Studio.
---

# Rojo no Hatch Dino

## Projetos

- `default.project.json`: o jogo. `src/shared` → `ReplicatedStorage.Shared`, `src/server` → `ServerScriptService.Server`,
  `src/client` → `StarterPlayer.StarterPlayerScripts.Client`, mais `Workspace.Baseplate`, `Lighting` e `SoundService`
  com propriedades fixas.
- `dev.project.json` (+ pasta `dev/`): projeto de desenvolvimento. Confira o conteúdo antes de usar; não troque o projeto
  sem o usuário pedir.

## Regras

- Edite sempre os arquivos locais; o Rojo leva a mudança ao Studio. Edições feitas direto no Studio em scripts
  sincronizados são sobrescritas.
- Nomes de arquivo viram nomes de Instance: `X.luau` → ModuleScript, `X.server.luau` → Script, `X.client.luau` →
  LocalScript, `init.server.luau`/`init.client.luau` → o script vira a própria pasta (por isso `script.Services` e
  `script.UI` funcionam).
- Renomear um arquivo muda o caminho do `require` (`script.Parent.X`, `ReplicatedStorage.Shared...`). Procure todos os
  usos com `rg "Nome"` antes de renomear.
- Não altere `default.project.json` sem pedido explícito; ele também alimenta o `Harness` dos testes.
- Duplicatas: com edição ao vivo, o Rojo às vezes deixa cópia de um módulo. O `Bootstrap` avisa
  `duplicate service "X" ignored` e pede para reconectar o Rojo.
- O que não está no projeto (mapa, modelos, ilhas geradas por `IslandBuilder`, ajustes manuais no Studio) só existe no
  arquivo `.rbxl`/`.rbxlx`. Para incluir no Git, adicione ao projeto Rojo de propósito.

## Comandos

```bash
rojo serve default.project.json          # sincronização ao vivo (plugin do Rojo no Studio: Connect)
rojo build default.project.json -o build.rbxlx
rojo sourcemap default.project.json -o sourcemap.json   # usado pelo luau-lsp
```

Se o Studio mostra código diferente do local: confirme que o plugin está conectado à porta certa, que não há outro
`rojo serve` aberto e reconecte. Outra ferramenta escutando na mesma porta (ex.: um servidor MCP) causa conflito.
