# Enhanced 1990 (VGA) — formatos de dados e imagem

> Documento interno de pesquisa. Nada aqui pode ser publicado nem
> redistribuído com assets do jogo. Contém offsets, algoritmos e estrutura de
> formato; não contém imagens nem textos do original.

Alvo: `assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin`
(SHA-256 `028a74eafd89de97a88d46c5f7aae299968bfdf15c99abfa0dc4cf47901c28d9`,
117.407 bytes, base 0). O extrator é `tools/unpack_carmen_enhanced.py`.

## 1. É o mesmo jogo, com UI VGA

- 133 strings iguais ao 1986 (pistas, mandado, roster, Hall, título).
- `CITIES.DAT` é o merge dos 30 `.CIT`: id = `cidade*100 + registro`,
  cidade 100..129 na mesma ordem alfabética do 1986 (100 Athens … 129 Tokyo).
- Registros da cidade: `0` nome+mapa, `1` header?, `2` ilustração,
  `3` descrições, `4` itens, `10` categorias (1986 id 100), `11..22` templates
  de pista (1986 ids 101..112). Os conteúdos 1990 não são idênticos aos do
  1986 (texto e gráfico mudaram), mas o modelo é o mesmo.
- O container é o mesmo: header `u32 trailer_offset` + `u16 trailer_length`;
  trailer `u16 count` + `count` × `{u16 id, u32 offset, u16 length}`;
  1 byte de checksum depois de cada payload.
- Cada payload começa com **1 byte de prefixo** (não é checksum simples;
  ver §2/§3). O dado útil começa no offset 1.

## 2. Texto: Huffman

Função: `FUN_0000_8198` (linear `0x8198`).
Tabela: 256 bytes em `DS:0x2DF4` = linear **`0x1C4E4`** (DS = `0x196F`).
A tabela é ASCII em ordem de frequência (`00 20 61 65 74 6F 6E …`).

Payload: `[prefix][dados Huffman]`.

Cabeçalho:
- `u16 out_len` nos 2 primeiros bytes dos dados;
- `u8 code_len_byte` no terceiro;
- `var_len = (code_len_byte >> 6) + 5` (5..8);
- o bitstream começa no **bit 5** de `code_len_byte` (byte 2), isto é,
  `bitpos = 18` contando do início dos dados, MSB primeiro. Os 2 bits do topo
  são o `var_len` e são consumidos.

Laço por símbolo:
1. `lc = 4`; leia `lc` bits MSB-first em `val`;
2. se `val == 0` e `lc == 4`: `lc = var_len` e repita a leitura (escape);
3. se `lc != 8`: `val = tabela[val]`;
4. emita `val` (8 bits = literal).

Saída: `out_len` bytes; o primeiro byte é a **contagem de strings**, seguido de
strings separadas por `NUL`. Exemplos (Cairo, id 10603/10612):
`03 "Cairo, located at …"`, `05 "wanted to know …"`.
Placeholders: um byte por token, `0x80 + N` = `@N`. Tabela em linear
`0x1BD70` (DS:`0x2680`), parser `FUN_1000_3E03`; a forma é escolhida pelo
gênero do suspeito (`FUN_1000_2B42`). As substituições já incluem espaços:

| byte | feminino | masculino | papel |
|---|---|---|---|
| `0x80` | `She ` | `He ` | sujeito maiúsculo |
| `0x81` | ` she ` | ` he ` | sujeito |
| `0x82` | ` her ` | ` his ` | possessivo |
| `0x83` | ` her ` | ` him ` | objeto |

O 1986 usava `'@'+dígito` (3 formas); o 1990 reescreveu os textos e
acrescentou a 4ª forma (objeto). Contagem nas 30 cidades: `0x81`×207,
`0x82`×60, `0x83`×3, `0x80`×0.

Observação: o `startbit=18` foi confirmado nas quatro amostras (descrição,
itens, dois templates). Não confundir com o bit reader do LZSS, que é LSB.

## 3. Imagem: LZSS (e RLE)

Função de carga: `FUN_0000_75f8` (linear `0x75F8`); ela copia 6 bytes de header
e escolhe o codec pelo **modo** (`flags >> 8 & 0xF`).

Header (6 bytes, começa no offset **1** do payload; o offset 0 é o prefixo):

| Campo | Conteúdo |
|---|---|
| `u16 height` | altura em pixels (ex.: 149) |
| `u16 width` | largura em pixels (ex.: 138) |
| `u16 flags` | `bits_por_pixel = ((flags >> 12) & 7) + 1`; `mode = (flags >> 8) & 0xF` |

`stride = ceil(width * bpp / 8)`; tamanho = `stride * height`.
Para as ilustrações de cidade: 149×138, 4 bpp, stride 69, 10.281 bytes.

Modos:
- `0` — cru;
- `1` — PackBits (controle com sinal) linear (`FUN_0000_835A`);
- `2` — PackBits com stride (`FUN_0000_8390`);
- `3` — **LZSS linear** (`FUN_0000_876E`);
- `4` — **LZSS com stride** (`FUN_0000_8821`).

LZSS (modos 3/4): ring de 0x400 bytes, escrita começa em `0x3BE`, offset de
10 bits e comprimento de 6 bits. Bit de flag **LSB primeiro**:
- flag 1: copia 1 byte literal;
- flag 0: lê 2 bytes `b0,b1`; `offset = ((b0 << 8) | b1) & 0x3FF`;
  `len = (b0 >> 2) + 3`; copia `len` bytes do ring (com wrap).
O ring é escrito na ordem linear da saída; o modo 4 muda só a posição no buffer
de saída (`pos += stride`, wrap a cada `height` bytes → layout em colunas).

**Status:** modos 3 e 4 fechados. São 19 cidades de flags `0xB300`
(LZSS linear) e 11 de flags `0xB400` (LZSS com stride 69):
101 Baghdad, 102 Bamako, 105 Buenos Aires, 110 Kigali, 114 Montreal,
116 Moscow, 118 New York, 120 Paris, 121 Peking, 124 Rio de Janeiro e
125 Rome. As 30 decodificam para 149×138, 4 bpp, sem listras.

O modo 4 não é um transpose de pixels: `FUN_0000_7B58` grava o stride
calculado por `FUN_0000_7D98` por cima do campo `flags` do header antes de
chamar o codec; `FUN_0000_8821` então escreve `destino[linha*stride +
coluna]` (avança `di += stride`, e a cada `height` bytes faz
`di -= total - 1`). O stream é `stride` colunas de `height` bytes; o raster
final é `reshape(stream, (stride, height)).T`. Não há deinterleave/planar
adicional: `FUN_0000_84F3` só remapeia a paleta e `FUN_0000_8400` é a
expansão planar de desenho no driver EGA.

### Paleta da ilustração

É **por cidade** e fica no `CITIES.DAT`, registro `cidade*100 + 1`:
1 byte de prefixo, `u16 linked_count = 1`, `u8 colors = 0x10`, 16 cores RGB
com **6 bits por componente** (`v << 2` para 8 bits). Caminho:
`FUN_0000_EA0E` → `FUN_1000_395F` → `FUN_0000_DB68` → `FUN_0000_7F14` →
`FUN_0000_88FD` (portas `0x3C8`/`0x3C9`). O renderizador usa 16 cores por
grupo; os ~47 bytes finais do registro não são lidos.

Pixels: **nibble alto = pixel par**. A ilustração 138×149 ocupa
`(4,46)-(141,194)` na tela 320×200. Validado pixel a pixel contra 13 telas
BMP de cidade (12 com 100%, Kigali com 99,98%). As 30 paletas estão em
`build/1990/palette/palettes_all.json`.

## 4. Imagens de tela cheia

21 `CARMENnn.BMP` externos: BMP 320×200, 8 bpp, 256 cores, `BI_RLE8`.
São as telas estáticas (título, menus, desfechos). Pillow decodifica.
Os recursos de imagem de `CARMEN.DAT` (ids 1001..3001) seguem o mesmo
header/LZSS de §3; os ids 10–12 são texto Huffman (§2) e 100–101/200–229
ainda não foram classificados. As três fontes proporcionais não estão nesses
ids: ficam no EXE descompactado (§5.3).

## 5. Próximos passos

1. Fechar a tabela de ~47 bytes do fim do registro 1 (não usada na paleta).
2. Mapear os 21 BMPs para os estados do fluxo 1990.
3. Pack 1990: gerado com 30 cidades (texto, ilustração e ponto de mapa),
   21 telas, 30 paletas, **135 imagens de UI** dos grupos 1000, 1100, 1200,
   1300, 1400, 1500, 1600, 2000, 2100, 2200–2500 e 3000, cada uma com a
   paleta `N00` do grupo, e as **três fontes** em `fonts.json`. O loader no
   Godot (`resource_pack_1990.gd`) carrega `resources.json`, o mapa das
   cidades e as fontes.
4. Implementar as telas 1990 no port.

### 5.1 Mapa das cidades (registro 0)

O registro `cidade*100+0` do `CITIES.DAT` é:
`[prefixo de 1 byte][y u8][0 reservado][x u16 LE][nome NUL]`.
As coordenadas são pixels dentro do mapa 1003 (300×107): o overlay das 30
cidades cai nos continentes, com `x` linear na longitude. O prefixo e o byte
reservado ficam como `[unk]` (o prefixo é o mesmo campo de 1 byte de todo
payload). O pack grava `map: {prefix, name, x, y, reserved, raw}` em
`cities.json`.

### 5.2 Recursos de UI (`CARMEN.DAT`)

Cada grupo `N00` é uma paleta de 99 bytes (mesmo layout do registro de
paleta das cidades: prefixo, u16 count, u8 colors = 0x10, 16 RGB de 6 bits).
As imagens `N01..` usam o header/LZSS/RLE de §3 e essa paleta. O pack exporta
os 135 ids abaixo como PNGs em `resources/<id>.png.bin`, indexados em
`resources.json` (`id`, `group`, `name`, `width`, `height`, `path`):

| Grupo | Ids | Conteúdo |
| --- | --- | --- |
| 1000 | 1001–1008 | mesa/impressora, monitor, mapa 300×107, 5 ícones 33×23 |
| 1100 | 1101–1136 | 36 retratos de testemunha 34×54 |
| 1200 | 1201–1212 | 12 ícones de local 54×32 |
| 1300 | 1301–1310 | 10 retratos de vilão 64×76 |
| 1400 | 1401–1417 | corpos/poses do suspeito (48×32, 46×42, 46×41) |
| 1500 | 1501–1509 | armas (44×47, 54×29, 60×16; 1508 é cru 6×1 1 bpp) |
| 1600 | 1601–1632 | policiais, preso, jaula (48×49 … 124×121, 45×67) |
| 2000 | 2001–2005 | logo 245×142 e reticências 15×20 |
| 2100 | 2101 | título 320×188 |
| 2200–2500 | 2201, 2301, 2401, 2501 | 4 fachadas ACME 259×148 |
| 3000 | 3001 | moldura do Hall 258×150 |

Os ids 10, 11 e 12 são texto Huffman (perguntas de promoção e respostas);
não são imagens. Os ids 100–101 e 200–229 continuam sem classificação
(`[unk]`) e não são a fonte: as três fontes estão no EXE (§5.4).

### 5.3 Nomes de local (G12)

Os 12 nomes de local estão contíguos no EXE descompactado em `0x1A558`, em
ASCII terminado por NUL, na mesma ordem dos bytes de categoria do registro
`+10`: `Bank, Hotel, Museum, Sport Club, Library, Airport, Harbor, Riverfront,
Palace, Stock Exchange, Marketplace, Foreign Ministry` (índices 1..12). O
registro `+10` é `[prefixo][u8 count][count × {u8 0, u8 categoria}]`; o pack
grava `categories` já sem o byte de padding e `locations.json` com os 12
nomes. O ponteiro explícito para a tabela não foi localizado; a ordem é a
evidência disponível.

### 5.4 Fontes (G1)

As três fontes proporcionais do EXE estão em `0x18150` (`small`, 5 px só
maiúsculas), `0x184F5` (`body`, 7 px + 2 de descida, larga) e `0x18AEC`
(`narrow`, 7 px + 2 de descida, estreita). `tools/decode_1990.py` lê o
cabeçalho de 10 bytes, a tabela de offsets `u16`, o cabeçalho de 6 bytes por
glifo e as linhas 1 bpp; `tools/build_resource_pack_1990.py` grava
`fonts.json` e `counts.fonts = 3`. O formato completo, a prova na
decompilação (`FUN_1000_0117` carrega `0x1815:0x0000` e `0x1815:0x099C`) e a
validação pixel a pixel contra `CARMEN08`/`CARMEN09`/`probe14` estão em
`reference/1990/fonts.md`.

### 5.5 Strings de UI (G13 parcial)

O bloco ASCII terminado em NUL com os textos de UI está inventariado em
`build/1990/ui/strings-1990.tsv` (derivado, não versionado). Para o pack não
depender de `build/` em runtime, `tools/build_resource_pack_1990.py` lê os
offsets documentados de sign-on/atribuição direto do EXE e grava
`strings.json` (35 entradas, `counts.strings = 35`). O item 22 acrescentou os
textos do roster (`0x1B293`, `0x1B490`, `0x1B495`, `0x1B49A`) e do Hall
(`0x1B286`, `0x1B464`). O loader expõe `find_string(key)`/`get_strings()`. O
texto é guardado limpo (sem NUL, CR final ou espaços externos) e o shell quebra
as linhas.

### 5.6 Strings da testemunha (`clue_strings.json`)

O bloco de pistas tem contagem + strings NUL-terminated: 36 papéis em
`0x1A5CA` (12 locais × 3), 8 prefixos em `0x1AAD6`, 12 respostas genéricas em
`0x1A798`, 4 falas da cidade do suspeito em `0x1AD0C` e 40 células de
atributo em 5 grupos (hobby/hair/feature/vehicle/food; offsets
`0x199A4`/`0x1993E`..`0x19CC8`). As frases de atributo guardam os tokens
`0x80..0x83`; o shell 1990 os converte para `@0..@3`. O pack grava
`clue_strings.json` (`counts.clue_strings = 100`) e o loader expõe
`has_clue_strings()`/`get_clue_strings()`. A composição e o golden da captura
estão em `reference/1990/ui-layout.md` §3.7 e no item 20 do `BACKLOG.md`.

### 5.7 About e Game > New (`about_strings.json`, G5)

O bloco de créditos do About fica em `0x1974C..0x19847`: os cinco rótulos
(`Design:`, `Programming:`, `Graphic Artists:`, `Music & Sound:`,
`Product Manager:`), os cinco valores (nomes separados por CR quando há dois)
e o bloco título/versão/copyright (`0x197FA`, `0x19821`, `0x19834`; o `ø` de
Brøderbund é o glifo `0x7F`). A pergunta do Game > New é `0x1BCCD`. O pack
grava `about_strings.json` (`counts.about_strings = 14`) e o loader expõe
`has_about_strings()`/`get_about_strings()`/`find_about_string(key)`. A
geometria do diálogo e o 102 bytes do Save estão em
`reference/1990/ui-layout.md` §3.14.

### 5.8 Options: Sound e Joystick (`options_strings.json`, G6)

O bloco de menu em `0x1B1F1` codifica cada item como
`/<letra><scancode><rótulo>` (o scancode é o do teclado PC; `!<glifo>`
acrescenta um prefixo, e o `\x80` de `Sound` é o check da fonte `body`). O
pack não guarda os bytes de controle: `tools/build_resource_pack_1990.py` lê
os rótulos visíveis em `0x1B224` (`Options`), `0x1B231` (`Sound`) e `0x1B23A`
(`Joystick`, depois de `/J$`), a mensagem em `0x1AA6D` e o `Ok` em `0x1AA5E`,
e grava `options_strings.json` (`counts.options_strings = 5`). O loader expõe
`has_options_strings()`/`get_options_strings()`/`find_options_string(key)`.
A geometria do check, o estado ligado por padrão, a ausência de persistência e
o diálogo do Joystick estão em `reference/1990/ui-layout.md` §3.15/§7 (G6).

### 5.9 Desfecho e epílogo (`outcome_strings.json`, G3)

O bloco do epílogo é ASCII/NUL contíguo em `0x1B894..0x1BD2E`: o cabeçalho
"Message from Interpol:", "Bad news...", o texto do timeout, a manchete da
perseguição ("There goes\rthe suspect!"), os ramos sem mandado/suspeito errado,
o sucesso (polícia/tesouro/agradecimento/registro/promoção/rank/contador) e
Carmen/Hall, além das palavras `One..Ten` em `0x1BCEC..0x1BD19` usadas pelo
contador de promoções. O pack grava `outcome_strings.json`
(`counts.outcome_strings = 35`) e o loader expõe
`has_outcome_strings()`/`get_outcome_strings()`/`find_outcome_string(key)`.
A ordem dos blocos, as pausas de 2 s/1 s, o papel/jaula e o que ficou `[unk]`
estão em `reference/1990/ui-layout.md` §3.13 e §7 (G3). A progressão de rank
1990 é a tabela de seis `u16` em `0x1B3CC` = `[0,1,5,12,20,30]`, lida por
`FUN_1000_0e3c`; o pack grava `rank_thresholds.json`
(`counts.rank_thresholds = 6`) e o loader expõe `has_rank_thresholds()`/
`get_rank_thresholds()`. O port expande a tabela em `rank_levels` por caso
(Rookie 0, Sleuth 1, Private Eye 5, Investigator 12, Ace 20), sem reusar a
tabela per-caso do 1986.
