# Conversor de recursos — Carmen Sandiego (DOS, 1986 e 1990)

`build_resource_pack.py` transforma a **cópia local do usuário** da versão
1986 em um pacote de recursos carregável pelo projeto Godot e,
opcionalmente, gera o pack de áudio da versão 1990. O projeto não inclui
nem baixa nenhum arquivo do jogo: o usuário precisa apontar para a própria
cópia (por exemplo `wiwics/`, `versions/original-1986-cga/source/` ou
`versions/enhanced-1990-vga/source/`).

O conversor é código publicável; a saída contém arte e textos derivados do
jogo e **não deve ser publicada nem redistribuída** (ver `PUBLISHING.md`).

## Requisitos

- Python 3 com Pillow (`python3 -m pip install pillow`).
- Um diretório da versão 1986 com:
  - os arquivos de cidade `*.CIT` (30 na versão original);
  - `CARMEN.DAT` (recursos gráficos).
- Para o pack 1990 (opcional): um diretório da versão enhanced com
  `MIDISND.DAT` e `DIGISND.DAT` (por exemplo
  `versions/enhanced-1990-vga/source/`).

## Comando

Da raiz do repositório:

```sh
python3 -I tools/build_resource_pack.py --source wiwics

# pack 1990 opcional (pode ser gerado sozinho, sem --source)
python3 -I tools/build_resource_pack.py \
  --audio-1990-source versions/enhanced-1990-vga/source
```

O destino padrão é `godot/assets/generated/`, que é **ignorado pelo git**.
O pack 1990 vai para `godot/assets/generated/audio-1990/`; os dois podem ser
gerados na mesma execução. Para gerar em outro lugar:

```sh
python3 -I tools/build_resource_pack.py \
  --source versions/original-1986-cga/source \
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
`wiwics/` não é necessário:

```sh
python3 -I tests/test_build_resource_pack.py
```

Eles cobrem montagem completa do pacote, hashes de origem/saída, PNGs e JSONs,
aliases, estabilidade byte a byte entre execuções, mensagens de falha, a
extração das tabelas PC speaker e o pack 1990 (container/checksum, codec
DIGISND, parser/renderização SMF determinística, manifest, aliases, grupo,
rejeição de DAT inválido e limpeza de saída) — tudo com fixtures sintéticas,
sem arquivos do original.

## Carga no Godot

O loader opcional fica em `godot/src/assets/resource_pack.gd`
(`ResourcePack`). Ele valida o `manifest.json` (formato, tamanhos, SHA-256 das
saídas e, quando os originais ainda estão acessíveis, das origens), carrega os
JSONs e decodifica os PNGs em `Texture2D` sem depender do pipeline de
importação do editor. O runner headless
(`godot --headless --path godot --script res://tests/run_tests.gd`) exercita o
pacote quando `godot/assets/generated/` existe e imprime `SKIP` quando não
existe; os testes do núcleo continuam passando sem o pacote.
