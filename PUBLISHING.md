# Fronteira de publicação

Decisão do usuário (31/10/2026): o repositório público contém **apenas o código
do jogo em Godot e os conversores de recursos**. Nenhum asset, texto, binário
ou artefato derivado do jogo original é publicado.

> Isto não é aconselhamento jurídico. Se a publicação for adiante, confirmar a
> titularidade atual e as condições com um advogado de propriedade intelectual.

## Entra no repositório público

- `godot/` — projeto Godot (cenas, GDScript, shaders, export presets), exceto
  `godot/assets/generated*/` e `godot/.godot/`; os READMEs dos packs entram.
- `tools/` — conversores e extratores (o código; não a saída deles).
- `tests/` — testes com fixtures sintéticos.
- `docs/` — documentação técnica escrita pelo projeto, revisada.
- `reference/` — apenas documentação versionada, sem assets (ver abaixo).
- `assets/README.md` e os READMEs/manifests de `assets/originals/` e
  `assets/extracted/`, que só descrevem nomes e hashes.
- `README.md`, `LICENSE`, `NOTICE`, `PUBLISHING.md`.

## Nunca entra

- `assets/originals/**` — arquivos originais do usuário (EXE, DAT, CIT, BMP).
  Só os `README.md` e os `manifest.json` de procedência entram.
- `assets/extracted/**` — imagens descompactadas, `.CIT` em JSON, strings,
  código decompilado, dumps do Ghidra e capturas. Só os `README.md` entram.
- `build/` — saídas de conversão, capturas e análise.
- `godot/.godot/`, `godot/assets/generated*/` — packs gerados; só os READMEs
  entram.
- `reference/1990/` — notas de formato em análise; entra na fase 2, quando
  revisada. As demais notas de `reference/` são documentação sem assets.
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

1. `git status` não lista nada de `assets/originals/` (exceto README e
   manifest), `assets/extracted/` (exceto README), `build/`,
   `godot/assets/generated*/` (exceto README) nem `reference/1990/`.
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
