# Conversor de recursos — Carmen Sandiego (DOS, 1986 e 1990)

`build_resource_pack.py` transforma a **cópia local do usuário** da versão
1986 em um pacote de recursos carregável pelo projeto Godot e,
opcionalmente, gera o pack de áudio da versão 1990. O projeto não inclui
nem baixa nenhum arquivo do jogo: o usuário precisa apontar para a própria
cópia (por exemplo `assets/originals/1986/`,
`assets/originals/1986-wiwics/` ou `assets/originals/1990/`).

O conversor é código publicável; a saída contém arte e textos derivados do
jogo e **não deve ser publicada nem redistribuída** (ver `PUBLISHING.md`).

## Requisitos

- Python 3 com Pillow (`python3 -m pip install pillow`).
- Um diretório da versão 1986 com:
  - os arquivos de cidade `*.CIT` (30 na versão original);
  - `CARMEN.DAT` (recursos gráficos).
- Para o pack 1990 (opcional): um diretório da versão enhanced com
  `MIDISND.DAT` e `DIGISND.DAT` (por exemplo
  `assets/originals/1990/`).

## Comando

Da raiz do repositório:

```sh
python3 -I tools/build_resource_pack.py --source assets/originals/1986

# pack 1990 opcional (pode ser gerado sozinho, sem --source)
python3 -I tools/build_resource_pack.py \
  --audio-1990-source assets/originals/1990
```

O destino padrão é `godot/assets/generated/`, que é **ignorado pelo git**.
O pack 1990 vai para `godot/assets/generated/audio-1990/`; os dois podem ser
gerados na mesma execução. Para gerar em outro lugar:

```sh
python3 -I tools/build_resource_pack.py \
  --source assets/originals/1986 \
  --out /tmp/carmen-pack-1986
```

O conversor reutiliza `decode_graphics.py` (cabeçalho de 6 bytes, RLE
PackBits, paleta CGA e diretório de `CARMEN.DAT`) e `extract_cit.py`
(registros, checksums e textos das cidades). Não há um segundo decoder.

## Saída

```
<out>/
├── manifest.json                 # formato, contagens e SHA-256 de origem/saída
├── cities/<stem>.png.bin         # 30 ilustrações de cidade (136×164, CGA)
├── resources/<id>_<nome>.png.bin # 62 imagens únicas de CARMEN.DAT
└── data/
    ├── index.json                # índice das cidades (nome, mapa, contagens)
    ├── cities/<stem>.json        # descrições, itens e pistas por categoria
    ├── resources.json            # imagens + aliases de ids de CARMEN.DAT
    └── program.json              # opcional: fonte, textos e tabelas de CARMEN.EXE
```

Com `--audio-1990-source`, acrescenta:

```
<out>/audio-1990/
├── manifest.json                 # formato, origem, renderer, cues e SHA-256
└── audio/
    ├── midi_218.wav.bin ... midi_229.wav.bin   # 12 SMFs renderizados
    └── digi_200.wav.bin ... digi_216.wav.bin   # 17 samples decodificados
```

Detalhes:

- `audio-1990/`: pack opcional da versão enhanced. O manifest tem formato
  `carmen-sandiego-1990-audio-pack`, hashes de `MIDISND.DAT`/`DIGISND.DAT`,
  metadados do renderer próprio (`soundfont: null`, sem samples de
  terceiros), contagens, cues, aliases confirmados
  (`key_beep`/`suspect_fled`/`failure`), grupo `henchman` e a lista de cues
  do port sem mapeamento (`unmapped_port_cues`). Os WAVs são PCM 16 bits
  mono: MIDI renderizado a 22050 Hz; digitais na taxa original
  (8000/11000 Hz). Nenhum áudio do original é versionado. O caminho pode ser
  trocado com `--audio-1990-out`.
- `cities/<stem>.png.bin`: bytes PNG do registro 2 de cada `.CIT`, 1×
  (136×164 px na versão original), paleta CGA fixa. O sufixo `.bin` evita
  que o importador do Godot substitua o arquivo por `.ctex`; o loader lê os
  bytes e valida o SHA-256 do manifest, inclusive no export Web.
- `resources/<id>_<nome>.png.bin`: recursos decodificados de `CARMEN.DAT`.
  Ids que compartilham o mesmo offset (ex.: `2001 = 1001`, `3007–3016 =
  2003–2012`) apontam para o mesmo arquivo e aparecem em
  `data/resources.json` como `aliases`.
- `data/index.json`: lista de cidades com `stem`, nome, `map_a`/`map_b`,
  contagens e caminhos do PNG/JSON.
- `data/cities/<stem>.json`: dados legíveis da cidade, incluindo
  `descriptions`, `items` e `clues` (categoria → templates).
- `data/resources.json`: `images` (id, nome, dimensões, codificação,
  `pixel_sha256`) e `aliases` (`id`, `alias_of`).
- `data/program.json`: gerado quando `CARMEN.EXE` está em `--source`; contém
  fonte, textos, ranks, suspeitos, tabelas de pistas e a seção `sounds`
  (sequências PC speaker `{frequência Hz, duração em ticks}` e grupos
  aleatórios). Formato e endereços em `reference/audio/README.md`.
- `manifest.json`:
  - `format` = `carmen-sandiego-1986-resource-pack`, `format_version` = 1;
  - `source.root` = identificador estável da variante
    (`original-1986-cga`, como `enhanced-1990-vga`/`deluxe-1992-vga` nos packs
    de áudio), nunca o diretório da cópia local; `source.files[]` com tamanho
    e SHA-256 de cada `.CIT` e do `CARMEN.DAT` usados;
  - `counts` (cidades, PNGs, registros/imagens/aliases de `CARMEN.DAT`,
    arquivos de saída e, com `CARMEN.EXE`, glifos/ranks/suspeitos e
    cues/grupos de som);
  - `outputs[]` com caminho relativo, tipo, tamanho e SHA-256 de **todos**
    os arquivos gerados (o próprio `manifest.json` não entra na lista).

O pack 1990 tem um `manifest.json` separado dentro de `audio-1990/`,
descrito acima; ele não entra no manifest 1986.

Todas as escritas são determinísticas e sem timestamp: duas execuções com o
mesmo `--source` (ou com cópias idênticas em diretórios diferentes) produzem
árvores de arquivos byte a byte idênticas. Se o
`--out` já contém um pacote gerado por este conversor, as pastas `cities/`,
`resources/` e `data/` são recriadas; arquivos alheios não são tocados. Um
diretório de saída não vazio sem manifest deste conversor é recusado.

## Pack gráfico 1990

`build_resource_pack_1990.py` gera o pack gráfico da versão enhanced, separado
do 1986 e do áudio 1990:

```sh
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out build/1990/pack
```

Saída (os PNGs usam o sufixo `.bin` pelo mesmo motivo do pack 1986):

```
<out>/
├── manifest.json                 # formato, origem, contagens e SHA-256
├── cities.json                   # 30 cidades com map (registro 0), textos e pistas
├── palettes.json                 # 30 paletas de cidade (registro +1)
├── resources.json                # 135 recursos de UI de CARMEN.DAT
├── locations.json                # 12 nomes de local (índices 1..12)
├── fonts.json                    # fontes small/body/narrow do EXE
├── graphics/cities/<id>.png.bin  # 30 ilustrações 138×149
├── screens/<carmen>.png.bin      # 21 telas BMP
└── resources/<id>.png.bin        # UI: 1001–1008, 1101–1136, 1201–1212, …
```

Detalhes:

- `cities.json`: cada entrada tem `map` com `prefix`, `name`, `x`, `y`,
  `reserved` e `raw`. O registro `cidade*100+0` é
  `[prefixo][y u8][0][x u16 LE][nome NUL]`; `x`/`y` são pixels do mapa 1003
  (300×107). O prefixo e o byte reservado ficam documentados como `[unk]`.
- `resources.json`: lista `id`, `group`, `name`, `width`, `height`, `bpp`,
  `mode` e `path` de cada imagem de UI. Cada grupo `N00` é a paleta de 99
  bytes usada por suas imagens `N01..`. Grupos exportados: 1000, 1100, 1200,
  1300, 1400, 1500, 1600, 2000, 2100, 2200–2500 e 3000 (135 imagens). O
  desempacotador respeita o stride: largura ímpar em 4 bpp (o logo 2001 e as
  fachadas 2201–2501, 259 px) deixa um nibble de padding no fim de cada linha;
  ler os nibbles em sequência deslocava a arte uma coluna por linha.
- `locations.json`: os 12 nomes de local lidos em ASCII do EXE em `0x1A558`,
  na ordem dos índices 1..12 usados pelas categorias do `CITIES.DAT`.
- `fonts.json`: as três fontes bitmap proporcionais do EXE em `0x18150`
  (`small`), `0x184F5` (`body`) e `0x18AEC` (`narrow`). Cada fonte tem
  `first`, `last`, `baseline`, `descender`, `line_height`, `bpp`, `spacing` e
  `glyphs` (`code`, `height`, `advance`, `step`, `first_ink_row`, `rows` em
  hex, 1 bpp MSB). O formato e a prova estão em
  `reference/1990/fonts.md`.
- `strings.json`: textos ASCII do EXE usados pela UI: sign-on/atribuição
  (29 entradas), mais o roster/Hall desta fatia — `roster_title` (`0x1B293`),
  `roster_name` (`0x1B490`), `roster_rank` (`0x1B495`), `roster_cases`
  (`0x1B49A`), `hall_title` (`0x1B286`) e `hall_empty` (`0x1B464`).
- `computer_strings.json`: rótulos e mensagens do computador de mandados
  (CRIME), em ASCII no EXE: `sex`..`vehicle` e `compute` (`0x1AE50`..), `ready`
  (`0x1AE7B`), `wait`/`eliminated`/`no_warrant`/`suspect_one`/`issued`/
  `suspects` (`0x1AE83`..`0x1AF1A`). Os CRs internos de `suspect_one` são as
  quebras de linha da mensagem impressa; o builder remove só os CRs finais.
- `attribute_thresholds.json`: tabela 12x5 (categoria x atributo) em
  `0x1BD9E`, lida pelo builder como 60 bytes. É a transposta exata da tabela
  1986 `attribute_thresholds`; ver `reference/1990/README.md` §5.10.
- `manifest.json`: `format = carmen-sandiego-1990-resource-pack`, versão 1,
  hashes de `CITIES.DAT`, `CARMEN.DAT` e da imagem descompactada, e `files`
  com tamanho e SHA-256 de toda saída. `counts` traz `cities`, `screens`,
  `resources`, `locations`, `fonts`, `strings`, `clue_strings`,
  `computer_strings` e `attribute_thresholds`.
- O pack é copiado para `godot/assets/generated-1990/` (ignorado). O loader
  `godot/src/assets/resource_pack_1990.gd` expõe `find_resource(id)`,
  `load_resource_texture(id)`, `find_location(index)`, `find_font(name)`,
  `get_fonts()`, além de `find_city`/`load_city_texture`. O núcleo
  `godot/src/core/bitmap_font_1990.gd` mede e quebra texto com uma fonte.
- Os ids 10–12 do `CARMEN.DAT` são texto Huffman (promoção); 100–101 e
  200–229 seguem sem classificação e não são a fonte.

## Falhas esperadas

O conversor sai com código diferente de zero e mensagem no `stderr` quando:

- nem `--source` nem `--audio-1990-source` foram informados;
- `--source` não existe ou não é diretório;
- `--audio-1990-source` não existe ou não contém `MIDISND.DAT`/`DIGISND.DAT`;
- um DAT 1990 tem trailer/checksum inválido, registro sem prefixo `0x02`,
  SMF malformado, taxa DIGISND inesperada ou saída não vazia sem manifest
  1990;
- não há nenhum `*.CIT` ou não há `CARMEN.DAT`;
- um `.CIT`, o diretório de `CARMEN.DAT` ou um checksum está inválido;
- o `--out` não está limpo e não contém um manifest deste conversor;
- Pillow não está instalado.

Nenhum dado é inventado ou baixado.

## Testes

Os testes usam apenas fixtures sintéticas criadas em diretório temporário
pelo próprio teste — nenhum `.CIT`, `.DAT` ou PNG do jogo é versionado e
`assets/originals/1986/` não é necessário:

```sh
python3 -I tests/test_build_resource_pack.py
```

Eles cobrem montagem completa do pacote, hashes de origem/saída, PNGs e JSONs,
aliases, estabilidade byte a byte entre execuções, mensagens de falha, a
extração das tabelas PC speaker e o pack 1990 (container/checksum, codec
DIGISND, parser/renderização SMF determinística, manifest, aliases, grupo,
rejeição de DAT inválido e limpeza de saída) — tudo com fixtures sintéticas,
sem arquivos do original.

## `decode_1990.py` — decodificador 1990

Lê a imagem descompactada do EXE 1990 (produzida por
`tools/unpack_carmen_enhanced.py`) e a cópia local de `CITIES.DAT`/`CARMEN.DAT`
para decodificar os formatos enhanced: container, texto Huffman e imagem
LZSS/RLE. É código publicável; os artefatos derivados ficam em `build/` ou
`assets/extracted/` (ambos ignorados).

```sh
python3 -I tools/decode_1990.py --self-test \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin
```

Estado: 30/30 cidades com texto e 30/30 ilustrações (19 de modo 3 linear e
11 de modo 4 em colunas), mais as três fontes bitmap proporcionais do EXE
(`read_fonts`). O formato está em `reference/1990/README.md` (interno) e o
das fontes em `reference/1990/fonts.md`. Testes:
`python3 -I tests/test_decode_1990.py` (fixtures sintéticas; a integração é
pulada se os arquivos originais não existirem).

## `build_resource_pack_1990.py` — pack 1990

Gera um pacote separado do 1986 com as 30 cidades (textos + ilustrações), as
21 telas BMP, as 30 paletas por cidade (registro `cidade*100+1` do
`CITIES.DAT`) e as três fontes. A saída é determinística e vai para um
diretório ignorado.

```sh
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out build/1990/pack
```

O `palettes.json` tem as 16 cores (8 bits) de cada cidade; o manifesto lista
contagens (30 cidades, 21 telas), hashes de origem e hashes de cada arquivo de
saída. Testes: `python3 -I tests/test_build_resource_pack_1990.py`.

## Carga no Godot

O loader opcional fica em `godot/src/assets/resource_pack.gd`
(`ResourcePack`). Ele valida o `manifest.json` (formato, tamanhos, SHA-256 das
saídas e, quando os originais ainda estão acessíveis, das origens), carrega os
JSONs e decodifica os PNGs em `Texture2D` sem depender do pipeline de
importação do editor. O runner headless
(`godot --headless --path godot --script res://tests/run_tests.gd`) exercita o
pacote quando `godot/assets/generated/` existe e imprime `SKIP` quando não
existe; os testes do núcleo continuam passando sem o pacote.

## Guardas e release

Três scripts de repositório rodam no CI e também localmente:

```sh
python3 -I tools/check_readme_state.py --base origin/main
python3 -I tools/check_readme_state.py --staged
python3 -I tools/check_no_assets.py
python3 -I tools/export_release.py --out dist --godot godot --version v0.1.0
```

- `check_readme_state.py`: exige que o `README.md` tenha a seção
  `## Estado atual` e que o arquivo apareça no diff (staged ou contra uma
  referência). É o guarda da regra de atualizar o estado a cada avanço.
- `check_no_assets.py`: lê `git ls-files` e recusa extensões de binário/asset
  do jogo, arquivos fora da allowlist em `assets/originals/` e
  `assets/extracted/` (só `README.md` e `manifest.json`), conteúdo em
  `godot/assets/generated*/` (só `README.md`) e em `data/` (só o README do
  formato). A logo em `docs/brand/` é permitida.
- `export_release.py`: confere os templates de exportação, roda os exports
  `Linux` e `Windows Desktop` com PCK embutido, recusa `.pck` separado e
  imprime caminho, tamanho e SHA-256 dos dois binários. Detalhes do fluxo em
  `docs/release.md`.

Testes: `python3 -I tests/test_check_readme_state.py`,
`python3 -I tests/test_check_no_assets.py` e `python3 -I tests/test_make_logo.py`.

## Marca

`make_logo.py` gera a marca original do projeto em `docs/brand/logo.svg` e, se
`rsvg-convert` estiver instalado, `docs/brand/logo.png`. A arte é desenhada em
código (tipografia de pixels e lupa), sem asset dos jogos:

```sh
python3 -I tools/make_logo.py
```

Use `--out-dir` para outro destino e `--no-render` para gravar só o SVG.
