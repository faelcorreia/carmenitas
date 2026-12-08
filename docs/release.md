# Release

O Carmenitas publica **um binário único por plataforma**. O PCK do Godot é
embutido no executável e o jogo lê a pasta `data/` que o usuário gera ao lado
dele. A release do GitHub contém somente os dois binários — nunca `data/`, assets
originais, imagens, áudio ou capturas de tela.

## Artefatos

| Plataforma | Preset do Godot | Arquivo publicado |
|---|---|---|
| Linux x86_64 | `Linux` | `carmenitas-linux-x86_64` |
| Windows x86_64 | `Windows Desktop` | `carmenitas-windows-x86_64.exe` |

Os dois presets ficam em `godot/export_presets.cfg` com
`binary_format/embed_pck=true`. O script de export falha se um `.pck` aparecer ao
lado do executável, porque isso indicaria que o binário não é único.

## Layout de `data/`

O executável procura os packs ao lado de si mesmo:

```
minha-pasta/
├── carmenitas-linux-x86_64
└── data/
    ├── 1986/
    ├── 1990/
    └── 1992/
```

No Windows, o layout é o mesmo com `carmenitas-windows-x86_64.exe`. Sem a pasta
`data/`, o jogo mostra a tela inicial de apoio e não carrega a versão. O README
explica como gerar cada pack com a cópia legal do usuário. A release não inclui
nem transporta esses dados.

## CI

`.github/workflows/ci.yml` roda em push e pull request com três jobs, usando
somente `actions/checkout`:

- `godot-tests`: baixa o Godot 4.7.2 stable Linux x86_64 do release oficial e
  roda o runner headless do projeto.
- `python-tests`: roda os testes das ferramentas.
- `repo-guards`: valida a seção `## Estado atual` do `README.md` (contra a base
  do PR ou contra o commit anterior no push) e recusa assets/binários
  versionados.

Comandos equivalentes:

```sh
godot --headless --path godot --script res://tests/run_tests.gd
python3 -I -m unittest discover -s tests -p 'test_*.py' -v
python3 -I tools/check_readme_state.py --base origin/main
python3 -I tools/check_no_assets.py
```

## Workflow de release

`.github/workflows/release.yml` dispara de duas formas:

- push de uma tag `v*`, como `v0.1.0`;
- `workflow_dispatch` com o input `version` no mesmo formato `v*`.

O job faz, nesta ordem:

1. baixa o Godot 4.7.2 e os export templates oficiais (`.tpz`) do release do
   Godot;
2. instala os templates em `~/.local/share/godot/export_templates/4.7.2.stable/`;
3. roda os testes Python e Godot;
4. roda `tools/export_release.py`, que exporta Linux e Windows e confere o
   binário único;
5. publica a release com `gh release create` usando `GITHUB_TOKEN`
   (`permissions: contents: write`), anexando apenas os dois binários.

O workflow tem permissão de escrita só para publicar a release. O CI de push e
pull request é somente leitura.

## Export local

Pré-requisitos: Godot 4.7.2 e os templates de exportação da mesma versão. No
Arch Linux, o pacote `godot` fornecido pelo sistema pode não incluir os
templates; instale o `.tpz` oficial:

```sh
curl -fL -o /tmp/godot-templates.tpz \
  https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
mkdir -p ~/.local/share/godot/export_templates/4.7.2.stable
rm -rf /tmp/godot-templates
unzip -q /tmp/godot-templates.tpz -d /tmp/godot-templates
cp -a /tmp/godot-templates/templates/. ~/.local/share/godot/export_templates/4.7.2.stable/
```

Com os presets `Linux` e `Windows Desktop` no projeto:

```sh
python3 -I tools/export_release.py --out dist --godot godot --version v0.1.0
sha256sum dist/carmenitas-linux-x86_64 dist/carmenitas-windows-x86_64.exe
```

O script imprime caminho, tamanho e SHA-256 de cada binário. Ele falha com
mensagem clara quando falta template, quando falta preset ou quando o export
gera um `.pck` separado. Também é possível chamar o Godot diretamente:

```sh
godot --headless --path godot --export-release "Linux" dist/carmenitas-linux-x86_64
godot --headless --path godot --export-release "Windows Desktop" dist/carmenitas-windows-x86_64.exe
```

Para testar o binário Linux localmente:

```sh
chmod +x dist/carmenitas-linux-x86_64
./dist/carmenitas-linux-x86_64
```

Coloque `data/1986/` ao lado do executável antes de abrir. O binário Windows é
testado numa máquina Windows com a mesma pasta `data/`.

## Criar o repositório e proteger a main

O remote previsto é `faelcorreia/carmenitas`. Com o `gh` autenticado:

```sh
gh auth status
gh repo create faelcorreia/carmenitas --public --source=. --remote=origin --push
```

Depois de o primeiro push existir, proteja a `main` para exigir pull request,
checks do CI e impedir force push:

```sh
gh api -X PUT repos/faelcorreia/carmenitas/branches/main/protection --input - <<'JSON'
{
  "required_status_checks": {
    "strict": true,
    "contexts": ["godot-tests", "python-tests", "repo-guards"]
  },
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "required_approving_review_count": 0
  },
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
JSON
```

O mesmo payload está versionado em `docs/branch-protection.json`; para aplicá-lo
diretamente:

```sh
gh api -X PUT repos/faelcorreia/carmenitas/branches/main/protection \
  --input docs/branch-protection.json
```

A contagem de aprovações fica em `0` para o fluxo de uma pessoa; aumente para
`1` se houver outro revisor. A branch `main` só recebe mudança por pull request.
O mesmo bloco está versionado em [`docs/branch-protection.json`](branch-protection.json)
e é o arquivo usado pela fila da sessão:

```sh
gh api -X PUT repos/faelcorreia/carmenitas/branches/main/protection \
  --input docs/branch-protection.json
```

## Publicar uma release

Por tag:

```sh
git tag -a v0.1.0 -m "Carmenitas v0.1.0"
git push origin v0.1.0
```

Ou manualmente, sem criar a tag antes (o `gh release create` do workflow cria a
tag no commit atual):

```sh
gh workflow run release.yml -f version=v0.1.0
gh run list --workflow=release.yml
```

Acompanhar e conferir:

```sh
gh run watch
gh release view v0.1.0
gh release download v0.1.0 --pattern 'carmenitas-*'
```

A release publicada tem exatamente dois anexos: `carmenitas-linux-x86_64` e
`carmenitas-windows-x86_64.exe`. O CI não publica `data/`, assets, capturas nem
arquivos compactados com material derivado do jogo.
