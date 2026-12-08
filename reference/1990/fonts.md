# Enhanced 1990 (VGA) — fontes bitmap proporcionais

> Documento interno de pesquisa. Não publica nem redistribui assets do
> original. Descreve endereços, formato e extração; os bitmaps ficam em
> `build/` (ignorado) e no pack local `godot/assets/generated-1990/`.

**Status:** G1 fechado para as fontes. As três fontes proporcionais do
`CARMEN.EXE` foram localizadas, decodificadas e comparadas pixel a pixel com
capturas e BMPs. O pack 1990 agora traz `fonts.json`; o loader
`resource_pack_1990.gd` e o núcleo `bitmap_font_1990.gd` consomem o arquivo.

## 1. Endereços

A imagem descompactada é `assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin`
(base 0, `tools/unpack_carmen_enhanced.py`). As fontes ficam no segmento que
começa em `0x1815:0x0000` no endereço de módulo; o carregador MZ soma a base de
carga ao segmento em runtime. Os offsets abaixo são relativos ao início da
imagem, como os das demais tabelas já documentadas.

| Nome no pack | Offset | Endereço de módulo | Códigos | Glifos | Métrica |
| --- | --- | --- | --- | --- | --- |
| `small` | `0x18150` | `0x1815:0x0000` | `0x20..0x7E` | 95 | 5 px, sem descida; só maiúsculas (a–z apontam para A–Z) |
| `body` | `0x184F5` | `0x1815:0x03A5` | `0x20..0x83` | 100 | 7 px + 2 de descida, larga: barra, cabeçalho, corpo |
| `narrow` | `0x18AEC` | `0x1815:0x099C` | `0x20..0x85` | 102 | 7 px + 2 de descida, estreita: listas e texto compacto |

O pack usa a ordem `small`, `body`, `narrow`. `body` é a fonte que aparece na
barra de menu, no cabeçalho de cidade e no corpo/descrição; `small` é a legenda
de 5 px (por exemplo o papel da testemunha, "BAGGAGE CLERK"); `narrow` é a
fonte estreita das listas (o roster usa `narrow` para nomes, ranks e "Sleuth").

Os ids `CARMEN.DAT` 10–12 continuam sendo texto Huffman e 100–101/200–229
continuam sem classificação, mas **não são a fonte**: as três fontes estão no
EXE descompactado e casam pixel a pixel com as telas.

## 2. Prova na decompilação

A rotina de inicialização `FUN_1000_0117` (endereço de módulo `0x10117`,
decompilação em `build/1990/ghidra/functions/0x10117.c`) monta ponteiros
distantes para o bloco de fontes. Em `0x1062e` e `0x10643` o assembly
desmontado é:

```asm
; fonte small: 0x1815:0x0000
mov ax,0x0000
mov dx,0x1815
push dx
push ax
call 0x00e4:0x68c2
mov ds:0x391a,ax
mov ds:0x391c,dx

; fonte narrow: 0x1815:0x099c
mov ax,0x099c
mov dx,0x1815
push dx
push ax
call 0x00e4:0x68c2
mov ds:0x36bc,ax
mov ds:0x36be,dx
```

`0x1815:0x0000` é `0x18150` (small) e `0x1815:0x099c` é `0x18aec` (narrow).
Os desenhistas de texto recebem a fonte no campo `+0x2c` do widget; por
exemplo `FUN_1000_27da` (`0x127da`) grava `DS:0x391A` e `DS:0x36BC` nesse
campo ao alternar entre título e corpo. O ponteiro literal para `body`
(`0x1815:0x03a5`) não aparece como imediato na mesma rotina, mas o endereço é
fixo entre as duas fontes carregadas e a comparação com as telas fecha a
identidade (abaixo).

## 3. Formato

### 3.1 Cabeçalho da fonte (10 bytes)

| Offset | Campo | Valor observado |
| --- | --- | --- |
| `+0` | `u8 first` | `0x20` |
| `+1` | `u8 last` | `0x7E` (small), `0x83` (body), `0x85` (narrow) |
| `+2` | `u16 baseline` | 5 (small), 7 (body/narrow) |
| `+4` | `u16 descender` | 0 (small), 2 (body/narrow) |
| `+6` | `u16 row_bytes` | 1 |
| `+8` | `u16 bpp` | 1 |

Depois do cabeçalho vêm `last - first + 1` offsets `u16` little-endian,
relativos ao início da fonte. O primeiro offset é sempre
`10 + 2 * glyph_count`; é a assinatura que separa a fonte de dados vizinhos. A
fonte `small` tem offsets não monotônicos de propósito: as entradas `a..z`
reaproveitam os glifos `A..Z`.

### 3.2 Glifo (6 bytes + linhas)

| Offset | Campo | Conteúdo |
| --- | --- | --- |
| `+0` | `u16 height` | altura da caixa, incluindo linhas em branco no topo |
| `+2` | `u16 advance` | largura da caixa/avanço sem o espaço entre glifos |
| `+4` | `u8 row_bytes` | 1 neste build (há glifo especial de 2 a 4 bytes em outras versões) |
| `+5` | `u8 padding` | 0 |
| `+6` | `height × row_bytes` | pixels 1 bpp, MSB primeiro |

O glifo é desenhado no topo da caixa. `g`, `p`, `q` e `y` têm
`height = baseline + descender` (9 no body/narrow), com duas linhas em branco
no topo e duas abaixo da linha de base; `A` tem 7 linhas e alinha na mesma
base. O campo `first_ink_row` do `fonts.json` registra a primeira linha com
tinta (útil para recorte), mas o desenho usa a caixa inteira.

O avanço real é `advance + 1`: o original insere 1 px entre glifos. O pack
grava `step = advance + 1` para o consumidor não precisar saber da regra. A
altura de linha do body/narrow é `baseline + descender + 1 = 10`, igual ao
passo de 10 px observado nas descrições; a small usa 6.

### 3.3 Glifos especiais

* `body` tem `0x7F..0x83`: peças de caixa/scroll (0x80–0x83 são blocos de
  7–8 linhas).
* `narrow` tem `0x7F..0x85`: além das peças, `0x82..0x85` são setas/triângulos
  de 5 linhas usados por widgets.
* Esses códigos não são texto; o `bitmap_font_1990.gd` os preserva para quem
  desenhar widgets e o `fonts.json` os exporta como qualquer outro glifo.

## 4. Extração e integração

`tools/decode_1990.py` ganhou:

* `FONT_BASES` com os três endereços;
* `read_font_bytes(image, base, name)` e `read_font(path, name)`;
* `read_fonts(path)`, que devolve a lista na ordem `small`, `body`, `narrow`;
* verificação no `--self-test`: cabeçalho do `body` (`first=0x20`,
  `last=0x83`, `baseline=7`, `descender=2`), glifo `A` =
  `78 cc cc fc cc cc cc`, e "San Marino" medindo 65 px com `step`.

`tools/build_resource_pack_1990.py` grava `fonts.json` no pack e adiciona
`counts.fonts = 3` ao `manifest.json`; o restante do pack (30 cidades, 21
telas, 135 recursos, 12 locais) não muda.

No Godot:

* `godot/src/assets/resource_pack_1990.gd` carrega `fonts.json` quando ele
  existe (packs antigos sem o arquivo continuam válidos) e expõe
  `get_fonts()`, `has_fonts()` e `find_font(name)`;
* `godot/src/core/bitmap_font_1990.gd` carrega um dos dicionários, mede
  (`measure_line`), quebra (`wrap_text`) e devolve o avanço por código
  (`advance_for`, já com o `step`).

Reprodução:

```sh
python3 -I tools/decode_1990.py --self-test \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out build/1990/pack
```

## 5. Validação contra as telas

O script interno `build/1990/fonts/verify_font.py` (ignorado) lê o
`fonts.json` do pack, rasteriza as strings e compara com os pixels das
capturas. Resultado atual, contando apenas a área de texto (sem molduras):

| Fonte | Texto | Origem | tp | fp | fn |
| --- | --- | --- | --- | --- | --- |
| `body` | `San Marino` | `CARMEN08.BMP` (40,18) | 188 | 0 | 0 |
| `body` | `Monday, 9 a.m.` | `CARMEN08.BMP` (30,28) | 242 | 0 | 0 |
| `body` | `Postage stamps and` | `CARMEN08.BMP` (156,20) | 343 | 0 | 0 |
| `body` | `tourism are San Marino's` | `CARMEN08.BMP` (156,30) | 399 | 0 | 0 |
| `small` | `BAGGAGE CLERK` | `CARMEN09.BMP` (156,155) | 139 | 0 | 0 |
| `narrow` | `Sleuth` | `probe14/05_hall.png` (189,86) | 69 | 0 | 0 |

Zero falso-positivo e zero falso-negativo: os glifos, o avanço de 1 px e a
linha de base batem com o original. Uma amostra rasterizada fica em
`build/1990/fonts/sample.png` ("Game Options Acme Dossiers", cabeçalho, duas
linhas de descrição, legenda `small` e roster `narrow`).

## 6. Pendências

* O ponteiro explícito para `body` não foi isolado como imediato no código de
  inicialização; a identidade está provada pelo formato e pelos pixels. Se
  alguém precisar do caminho exato, o próximo passo é achar o campo da tabela
  de widgets que recebe `0x1815:0x03a5`.
* Os ids `CARMEN.DAT` 100–101/200–229 continuam sem classificação e não são
  necessários para a fonte.
* Cores: as fontes são máscaras 1 bpp; a cor vem do widget/recurso (preto,
  branco, amarelo, azul etc.), não do glifo.
