# Pack de recursos 1986 — não versionado

Saída de `tools/build_resource_pack.py` a partir de
`assets/originals/1986/`. É o pacote consumido por
`godot/src/assets/resource_pack.gd` (`ResourcePack`).

Nada aqui é versionado. Para recriar:

```sh
python3 -I tools/build_resource_pack.py --source assets/originals/1986
```

## Arquivos esperados

```
generated/
├── manifest.json                     # formato, contagens, hashes
├── cities/<stem>.png.bin             # 30 ilustrações de cidade (136×164)
├── resources/<id>_<nome>.png.bin     # 62 imagens de CARMEN.DAT
└── data/
    ├── index.json
    ├── resources.json
    ├── program.json
    └── cities/<stem>.json            # 30 cidades
```

### Cidades (`cities/` e `data/cities/`)

```
athens baghdad bamako bangkok budapest buenosai cairo
colombo istanbul kathmand kigali lima london mexicoci
montreal moroni moscow newdelhi newyork oslo paris
peking portmore reykjavi riodejan rome sanmarin singapor
sydney tokyo
```

### Recursos (`resources/`)

62 arquivos no padrão `<id>_<nome>.png.bin`:

- `0101_landmark_01` … `0112_landmark_12` (12);
- `1001_terminal_keyboard`, `1002_world_map`, `1003` … `1017` (17);
- `2002` … `2025`, `2026_jail`, `2027`, `2028` (27);
- `3001_broderbund_logo`, `3002_acme_office`, `3003`, `3004`,
  `3005_title_logo`, `3006_carmen_portrait` (6).

### Packs de áudio opcionais

O mesmo comando também gera, quando apontado para as versões certas:

- `audio-1990/manifest.json` + `audio-1990/audio/<cue>.wav.bin` (29 arquivos
  de áudio, 30 no total);
- `audio-1992/manifest.json` + `audio-1992/audio/<cue>.wav.bin` (376 arquivos
  de áudio, 377 no total).

O `manifest.json` é a lista autoritativa de todos os arquivos e SHA-256. Os
contadores atuais são: 30 cidades, 30 PNGs de cidade, 62 imagens de
`CARMEN.DAT`, 33 arquivos de `data/` e o `manifest.json`.
