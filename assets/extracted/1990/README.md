# Extraídos 1990 — não versionados

Artefatos derivados da versão Enhanced VGA de 1990, a partir de
[`../../originals/1990/`](../../originals/1990/README.md).

## Estrutura

| Caminho | Conteúdo | Gerador |
|---|---|---|
| `enhanced-1990/` | imagem do EXE descompactada (PKLITE + RLE) e metadados | `tools/unpack_carmen_enhanced.py` |
| `bmp/` | telas `CARMEN01.BMP`…`CARMEN21.BMP` decodificadas para PNG | `tools/decode_1990.py` |
| `cities/` | ilustrações e textos das 30 cidades decodificados | `tools/decode_1990.py` |

O pack final, já no formato do loader, é gerado em
`godot/assets/generated-1990/` por `tools/build_resource_pack_1990.py`.

## Regenerar

```sh
python3 -I tools/unpack_carmen_enhanced.py \
  assets/originals/1990/CARMEN.EXE \
  --out-dir assets/extracted/1990/enhanced-1990

python3 -I tools/decode_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out assets/extracted/1990 --cities --resources
```

Nada aqui é versionado nem publicado.
