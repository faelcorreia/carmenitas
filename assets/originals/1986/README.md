# Original 1986 (CGA) — não versionado

Cópia canônica da versão de 1986. Coloque aqui os arquivos da sua própria
cópia; o repositório não distribui nenhum deles.

## Arquivos esperados

| Arquivo | Papel |
|---|---|
| `CARMEN.EXE` | executável DOS MZ empacotado (27.059 bytes) |
| `CARMEN.DAT` | container de recursos gráficos |
| `DETECTIV.DAT` | roster do detetive (288 bytes) |
| `HALLFAME.DAT` | Hall da Fama (562 bytes) |
| `*.CIT` | 30 arquivos de cidade, listados abaixo |
| `manifest.json` | metadados de procedência (nome, tamanho, SHA-256) |

### Cidades (`*.CIT`)

```
ATHENS.CIT     BAGHDAD.CIT    BAMAKO.CIT     BANGKOK.CIT
BUDAPEST.CIT   BUENOSAI.CIT   CAIRO.CIT      COLOMBO.CIT
ISTANBUL.CIT   KATHMAND.CIT   KIGALI.CIT     LIMA.CIT
LONDON.CIT     MEXICOCI.CIT   MONTREAL.CIT   MORONI.CIT
MOSCOW.CIT     NEWDELHI.CIT   NEWYORK.CIT    OSLO.CIT
PARIS.CIT      PEKING.CIT     PORTMORE.CIT   REYKJAVI.CIT
RIODEJAN.CIT   ROME.CIT       SANMARIN.CIT   SINGAPOR.CIT
SYDNEY.CIT     TOKYO.CIT
```

Total: 34 arquivos de jogo (4 fixos + 30 cidades), mais `manifest.json`.

## Uso

```sh
python3 -I tools/build_resource_pack.py --source assets/originals/1986
python3 -I tools/decode_graphics.py --dat assets/originals/1986/CARMEN.DAT \
  --cit-dir assets/originals/1986 --out assets/extracted/1986/graphics
```

A pasta é ignorada pelo git. Não adicione assets ao índice.
