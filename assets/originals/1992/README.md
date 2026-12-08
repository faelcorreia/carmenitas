# Original 1992 (Deluxe VGA) — não versionado

Cópia da edição Deluxe de 1992. Contém o executável, o container principal e
os cinco DATs de áudio.

## Arquivos esperados

| Arquivo | Papel |
|---|---|
| `CARMEN.EXE` | executável DOS deluxe |
| `CARMEN.DAT` | container principal de recursos |
| `AUDIO.DAT` | container de pistas de áudio |
| `DIGISND.DAT` | samples digitalizados |
| `IBM_SND.DAT` | instrumentos Adlib/OPL |
| `MIDISND.DAT` | músicas MIDI (SMF) |
| `MT32SND.DAT` | músicas MT-32 |
| `COUNTRY.DAT` | dados de países |
| `DANGER.DAT` | dados de perigo |
| `ENDS.DAT` | desfechos |
| `HENCH.DAT` | capangas |
| `CONFIG.DAT` | seleção de som/configuração |
| `SETUP.CFG` | configuração do instalador |
| `SETUP.DAT` | dados do instalador |
| `SETUP.EXE` | instalador |
| `CONEDIT.COM` | editor de países |
| `manifest.json` | metadados de procedência (nome, tamanho, SHA-256) |

Total: 16 arquivos de jogo, mais `manifest.json`.

## Uso

```sh
python3 -I tools/unpack_carmen_deluxe.py \
  --source assets/originals/1992/CARMEN.EXE \
  --out build/deluxe-1992/CARMEN_UNPACKED.BIN

python3 -I tools/build_resource_pack.py \
  --audio-1992-source assets/originals/1992
```

A pasta é ignorada pelo git. Não adicione assets ao índice.
