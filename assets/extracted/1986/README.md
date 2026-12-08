# Extraídos 1986 — não versionados

Arte, textos, capturas e artefatos de engenharia reversa da versão CGA de
1986, todos derivados de [`../../originals/1986/`](../../originals/1986/README.md).

## Estrutura

| Caminho | Conteúdo | Gerador |
|---|---|---|
| `cit/` | 30 cidades em JSON + payload gráfico bruto | `tools/extract_cit.py` |
| `graphics/` | 30 ilustrações de cidade + recursos de `CARMEN.DAT` em PNG | `tools/decode_graphics.py` |
| `captures/` | capturas canônicas do DOSBox (título, sign-on, cidade, mandado) | `tools/capture_dosbox_1986.py`, `tools/capture_roster_1986.py` |
| `unpacked/` | imagem plana de `CARMEN.EXE` e metadados de empacotamento | `tools/unpack_carmen.py` |
| `strings/` | strings do EXE empacotado e da imagem plana | `tools/extract_strings.py` |
| `ghidra-unpacked/` | pseudocódigo do Ghidra sobre a imagem plana | Ghidra via `tools/ghidra/` |
| `ghidra-named/` | cópia do pseudocódigo com nomes descritivos | `tools/rename_decompiled.py` |
| `ghidra-export/` | exportação bruta do Ghidra | Ghidra via `tools/ghidra/` |
| `carmen-dos-decompiled/` | decompilação obsoleta (fluxo empacotado) | histórico |
| `derived/` | índice/callgraph obsoletos derivados do anterior | `tools/build_reference.py` |
| `function-names.json` | mapa `endereço -> nome/descrição` | manual |

Os diretórios `carmen-dos-decompiled/` e `derived/` são obsoletos: foram
gerados sobre o fluxo empacotado e não correspondem ao código executado. Ficam
como registro histórico.

## Regenerar

```sh
python3 -I tools/unpack_carmen.py
python3 -I tools/extract_cit.py
python3 -I tools/decode_graphics.py
python3 -I tools/extract_strings.py \
  assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN --unpacked
python3 -I tools/rename_decompiled.py
```

Nada aqui é versionado nem publicado.
