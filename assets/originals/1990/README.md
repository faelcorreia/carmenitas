# Original 1990 (Enhanced VGA) — não versionado

Cópia da versão enhanced de 1990. O `CARMEN.EXE` original fica aqui; a imagem
descompactada dele é artefato extraído e mora em
[`../../extracted/1990/enhanced-1990/`](../../extracted/1990/enhanced-1990/README.md).

## Arquivos esperados

| Arquivo | Papel |
|---|---|
| `CARMEN.EXE` | executável DOS empacotado com PKLITE |
| `CARMEN.DAT` | container principal de recursos |
| `CITIES.DAT` | dados das 30 cidades |
| `ACME.DAT` | dados auxiliares |
| `DIGISND.DAT` | samples digitalizados |
| `MIDISND.DAT` | músicas MIDI (SMF) |
| `DESKTOPD.CFG` | configuração da versão desktop |
| `Copy Protection.txt` | nota de proteção de cópia que acompanha a cópia |
| `CARMEN01.BMP` … `CARMEN21.BMP` | 21 telas VGA |
| `manifest.json` | metadados de procedência (nome, tamanho, SHA-256) |

Total: 29 arquivos de jogo (8 fixos + 21 BMPs), mais `manifest.json`.

## Uso

```sh
python3 -I tools/unpack_carmen_enhanced.py \
  assets/originals/1990/CARMEN.EXE \
  --out-dir assets/extracted/1990/enhanced-1990

python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out build/1990/pack
```

A pasta é ignorada pelo git. Não adicione assets ao índice.
