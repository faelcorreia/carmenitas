# Originais do usuário — não versionados

Cada subpasta recebe a cópia do jogo da respectiva versão. São dados de
entrada, somente consulta: nenhum script do repositório escreve aqui.

| Pasta | Versão | README com os arquivos esperados |
|---|---|---|
| `1986/` | Where in the World is Carmen Sandiego? (CGA, 1986) | [`1986/README.md`](1986/README.md) |
| `1986-wiwics/` | cópia idêntica da 1986 (antiga `wiwics/`) | [`1986-wiwics/README.md`](1986-wiwics/README.md) |
| `1990/` | Enhanced VGA (1990) | [`1990/README.md`](1990/README.md) |
| `1992/` | Deluxe VGA (1992) | [`1992/README.md`](1992/README.md) |

O conteúdo é ignorado pelo git. Só os READMEs e os `manifest.json` de
procedência são versionados; os binários, BMPs, DATs, CITs e executáveis não
são versionados.

## Por que duas cópias da 1986

O repositório histórico mantinha `wiwics/` e
`versions/original-1986-cga/source/`, byte a byte idênticas. As duas foram
preservadas: `1986/` é a cópia canônica (com `manifest.json` de hashes) e
`1986-wiwics/` é a cópia de trabalho que os primeiros scripts usavam. Nenhum
dado foi descartado. O caminho padrão atual é `assets/originals/1986/`.

## Procedência

Os `manifest.json` vieram de `versions/*/manifest.json` e listam nome, tamanho,
SHA-256 e papel de cada arquivo. Eles são metadados, não assets, e continuam
disponíveis no disco (ignorados).
