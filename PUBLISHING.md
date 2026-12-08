# Fronteira de publicação: Carmenitas

Decisão do usuário (31/10/2026): o repositório público contém **apenas o código
do jogo em Godot e os conversores de recursos**. Nenhum asset, texto, binário
ou artefato derivado do jogo original é publicado.

O código original do projeto é licenciado sob a MIT License (`LICENSE`), que
não cobre assets, marcas ou obras de terceiros. A release do CI leva somente o
binário por plataforma, nunca a pasta `data/` nem qualquer asset. O usuário
gera `data/` com a própria cópia dos arquivos originais.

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
- `README.md`, `LICENSE`, `NOTICE`, `CONTRIBUTING.md`, `PUBLISHING.md`.
- A logo original do projeto em `docs/brand/` e os documentos de `docs/`.

## Release

- GitHub Releases é permitido para publicar o binário do jogo.
- A release contém somente o binário por plataforma (Linux e Windows).
- A release nunca contém `data/`, assets originais, packs gerados, capturas ou
  qualquer artefato derivado dos jogos.
- O usuário gera `data/` com a própria cópia usando os conversores e coloca a
  pasta ao lado do executável.
- Sem screenshot, print ou captura na release, no `README.md` ou em `docs/`.

## Nunca entra

- `assets/originals/**` — arquivos originais do usuário (EXE, DAT, CIT, BMP).
  Só os `README.md` e os `manifest.json` de procedência entram.
- `assets/extracted/**` — imagens descompactadas, `.CIT` em JSON, strings,
  código decompilado, dumps do Ghidra e capturas. Só os `README.md` entram.
- `build/` — saídas de conversão, capturas e análise.
- `godot/.godot/`, `godot/assets/generated*/` — packs gerados; só os READMEs
  entram.
- `reference/1990/` — documentação de formato versionada, sem assets; a arte
  derivada fica em `assets/extracted/`. As demais notas de `reference/` também
  são documentação sem assets.
- Qualquer build jogável (web ou desktop) que contenha assets convertidos.
- A pasta `data/` gerada pelo usuário (`data/1986`, `data/1990`, `data/1992`).
- Qualquer cópia do `CARMEN.EXE` ou de imagens/textos extraídos.
- Capturas de tela, prints, gravações ou imagens dos jogos originais.

Regra prática: o **conversor** é publicável; a **saída** dele não é.

## Regras do conversor de recursos

- Recebe o diretório da versão original por argumento e falha com mensagem
  clara se os arquivos não estiverem lá.
- Escreve em `godot/assets/generated/` (ignorado pelo git), em `data/`
  (ignorado) ou em `--out` fora do repositório.
- Testes usam fixtures sintéticos; nenhuma amostra do jogo é versionada.
- O README explica que o usuário precisa da própria cópia do jogo.

## Checklist antes de tornar o repositório público

1. `git status` não lista nada de `assets/originals/` (exceto README e
   manifest), `assets/extracted/` (exceto README), `build/`, `data/` nem
   `godot/assets/generated*/` (exceto README).
2. Nenhum `.EXE`, `.BIN`, `.DAT`, `.CIT`, `.BMP` ou `.PNG` original/derivado no
   índice do git.
3. README explica a obtenção dos dados pelo usuário e o comando do conversor.
4. `NOTICE` com aviso de não afiliação e de que "Carmen Sandiego" e seus
   assets pertencem aos titulares.
5. Licença do código definida (MIT), separada de qualquer asset.
6. Builds publicados não contêm assets convertidos; a release leva apenas o
   binário.
7. Nenhum print, captura ou screenshot no repositório ou na documentação.

## Se houver licença escrita

Se o titular conceder permissão, guardar o documento em `docs/` (ou referência
privada), registrar aqui o escopo exato — assets cobertos, território, prazo,
uso comercial, marca e obras derivadas — e só então alterar esta fronteira.
