# Extraídos 1992 — não versionados

Artefatos de engenharia reversa da edição Deluxe de 1992, derivados de
[`../../originals/1992/`](../../originals/1992/README.md).

## Conteúdo esperado

| Caminho | Conteúdo | Gerador |
|---|---|---|
| `unpacked/` | imagem plana de `CARMEN.EXE` | `tools/unpack_carmen_deluxe.py` |
| `audio/` | WAVs e metadados de `AUDIO.DAT`, `DIGISND.DAT`, `IBM_SND.DAT`, `MIDISND.DAT`, `MT32SND.DAT` | `tools/build_resource_pack.py --audio-1992-source` |

Os derivados pesados de análise continuam em `build/deluxe-1992/` e
`build/rea/` (ignorados). Nada aqui é versionado nem publicado.

## Regenerar

```sh
python3 -I tools/unpack_carmen_deluxe.py \
  --source assets/originals/1992/CARMEN.EXE \
  --out build/deluxe-1992/CARMEN_UNPACKED.BIN

python3 -I tools/build_resource_pack.py \
  --audio-1992-source assets/originals/1992
```
