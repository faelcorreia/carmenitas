# Fronteira de publicação

Decisão do usuário (31/10/2026): o repositório público contém **apenas o código
do jogo em Godot e os conversores de recursos**. Nenhum asset, texto, binário
ou artefato derivado do jogo original é publicado.

> Isto não é aconselhamento jurídico. Se a publicação for adiante, confirmar a
> titularidade atual e as condições com um advogado de propriedade intelectual.

## Entra no repositório público

- `godot/` — projeto Godot (cenas, GDScript, shaders, export presets), exceto
  `godot/assets/generated/` e `godot/.godot/`.
- `tools/` — conversores e extratores (o código; não a saída deles).
- `tests/` — testes com fixtures sintéticos.
- `docs/` — documentação técnica escrita pelo projeto, revisada.
- `README.md`, `LICENSE`, `NOTICE`, `PUBLISHING.md`.

## Nunca entra

- `versions/`, `wiwics/` — arquivos originais do usuário.
- `reference/` — imagens descompactadas, `.CIT` em JSON, strings, código
  decompilado, dumps do Ghidra, listagens e manifests com conteúdo extraído.
  Exceção somente se revisada e sem assets: `reference/diffs-1986-1990.md`.
- `build/`, `godot/.godot/`, `godot/assets/generated/` — saídas de conversão e
  de export.
- Qualquer build jogável (web ou desktop) que contenha assets convertidos.
- Qualquer cópia do `CARMEN.EXE` ou de imagens/textos extraídos.

Regra prática: o **conversor** é publicável; a **saída** dele não é.

## Regras do conversor de recursos

- Recebe o diretório da versão original por argumento e falha com mensagem
  clara se os arquivos não estiverem lá.
- Escreve em `godot/assets/generated/` (ignorado pelo git) ou em `--out` fora
  do repositório.
- Testes usam fixtures sintéticos; nenhuma amostra do jogo é versionada.
- O README explica que o usuário precisa da própria cópia do jogo.

## Checklist antes de tornar o repositório público

1. `git status` não lista nada de `versions/`, `wiwics/`, `reference/`,
   `build/` ou `godot/assets/generated/`.
2. Nenhum `.EXE`, `.BIN`, `.DAT`, `.CIT`, `.BMP` ou `.PNG` original/derivado no
   índice do git.
3. README explica a obtenção dos dados pelo usuário e o comando do conversor.
4. `NOTICE` com aviso de não afiliação e de que "Carmen Sandiego" e seus
   assets pertencem aos titulares.
5. Licença do código definida (ex.: MIT), separada de qualquer asset.
6. Builds publicados não contêm assets convertidos.

## Se houver licença escrita

Se o titular conceder permissão, guardar o documento em `docs/` (ou referência
privada), registrar aqui o escopo exato — assets cobertos, território, prazo,
uso comercial, marca e obras derivadas — e só então alterar esta fronteira.
