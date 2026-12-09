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
| 1000 | 1001–1008 | mesa/impressora, monitor, mapa 300×107, 5 ícones de botão 33×23 (1004 HIDE, 1005 SEE, 1006 DEPART, 1007 ?, 1008 CRIME) |
| 1100 | 1101–1136 | 36 retratos de testemunha 34×54 |
| 1200 | 1201–1212 | 12 ícones de local 54×32 |
| 1300 | 1301–1310 | 10 retratos de vilão 64×76 |
| 1400 | 1401–1417 | corpos/poses do suspeito (48×32, 46×42, 46×41) |
| 1500 | 1501–1509 | armas da animação de perseguição: machado 1501–1504, pistolas 1505–1508, faca 1509 (44×47, 54×29, 60×16; 1508 é cru 6×1 1 bpp); uso provado em `FUN_1000_2edd` (`0x12edd.c:159-185`); scripts `0x17dd` decodificados (sequências/durações a 60 Hz) |
| 1600 | 1601–1632 | 1601–1606 cenas de prisão, 1607–1611 trio de policiais, 1612–1619 ladrão, 1620–1629 policial, 1630 jaula e 1631/1632 preso (48×49 … 124×121, 45×67); 1601–1606/1607–1611/1612–1619/1620–1629 provados em `FUN_1000_17c8` (chamadas `0x1201a`/`0x11f84`/`0x11f12`/`0x1208d`); 1630 provado por captura; 1631/1632 `[unk]` |
| 2000 | 2001–2005 | logo 245×142 e cintilações 15×20 (2003/2005 provados em `probe15` em (122,60) e (185,60); 2002/2004 inferidos) |
| 2100 | 2101 | título 320×188 |
| 2200–2500 | 2201, 2301, 2401, 2501 | 4 fachadas ACME 259×148 do cartaz da intro, escolhidas por `(segundos % 12)/3` |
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

### 5.7.1 Retomada de save (`resume_strings.json`, G8/item 20)

A pergunta de retomada é uma única string NUL-terminada em `0x1B6D7`:
"Do you wish to resume your saved game (if not, it will be erased)?\r(Y/N) ".
O `(Y/N)` fica no offset `0x1B71A` da mesma string; o aviso de falha está em
`0x1B722` ("Sorry, it was not possible to resume your saved game."). O pack
grava `resume_strings.json` (`counts.resume_strings = 3`) com a pergunta já
separada do sufixo, e o loader expõe `has_resume_strings()`/
`get_resume_strings()`/`find_resume_string(key)`. A captura `probe43` prova o
fluxo no papel do sign-on (quebra 98 px, `x=24`, passo 10, última linha em
`y=138`), os botões Yes/No e os ramos: Yes retoma o caso e apaga o save; No
apaga e imprime o `*** FLASH ***` do caso novo; save ausente ainda pergunta e
Yes imprime o "Sorry...". A geometria e o que ficou `[unk]` estão em
`reference/1990/ui-layout.md` §3.3/§7 (G8).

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

### 5.10 Atributos do caso (`attribute_thresholds.json`)

A tabela de probabilidade de atributo da testemunha está em `0x1BD9E`, em
**12 linhas de 5 bytes** (categoria/local 1..12 x atributo hobby, hair,
feature, vehicle, food). O código a lê em `FUN_1000_2B42` (`0x12C88`) como
`byte[DS:0x26A9 + 5*categoria + atributo]`, com `categoria` 1-based; com o DS
base `0x196F0`, a primeira célula lida (categoria 1, atributo 0) é
`0x1BD9E`, logo depois dos cinco bytes finais da string ` him ` do bloco de
pronomes (`0x1BD99..0x1BD9D`). As 60 células usadas vão de `0x1BD9E` a
`0x1BDD9`, são múltiplos de 8 em `0..64` e, transpostas, reproduzem **célula a
célula** a tabela 1986
`clue_tables.attribute_thresholds` (5x12). O pack grava
`attribute_thresholds.json` (`counts.attribute_thresholds = 12`,
`rows = 12`, `columns = 5`) e o loader expõe
`has_attribute_thresholds()`/`get_attribute_thresholds()`.
`GameScreen1990.extend_program_1990` transpõe a tabela para o layout
attribute-major do motor; se a forma não for 12x5 ou algum valor sair de
`0..64`/múltiplo de 8, a ponte mantém a tabela 1986. O caminho 1986, o
`program.json` e os goldens não mudam.

### 5.11 RNG e ordem dos sorteios do caso 1990

O 1990 usa um **LCG de 32 bits**, não o LCG16 do 1986:

```
state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
draw  = ((state >> 16) & 0xFFFF) % (max + 1)      # 0..max
```

O estado fica em `DS:0x3494` (palavra baixa) e `DS:0x3496` (alta);
`FUN_1000_3FE9` (`0x1356:0x0A89`, linear `0x13FE9`) multiplica por `0x343FD`
com `FUN_1000_5510`, soma `0x269EC3` e divide a palavra alta por `max+1` em
`FUN_1000_5544`. O 1986 usa `ror16((state + 0x9248), 3)`
(`reference/f11-vectors.md` §1); os dois geradores têm larguras e sequências
diferentes e um estado não é conversível no outro.

**Sorteio de atributo** (dentro de `FUN_1000_2B42`, `0x12C63..0x12D2A`):
`rng(4)` escolhe o atributo inicial; até cinco tentativas usam
`rng(255) <= threshold[categoria][atributo]` e avançam o atributo em anel; a
frase do valor do suspeito sai de `rng(n-1)`. Essa ordem e esses intervalos
são os mesmos de `_attribute_clue` no motor 1986; só o RNG concreto difere.

**Início do caso** (draws diretos provados):
- `0x1181D`: cidade, `rng(0x36AA-1)` sobre a lista circular (com as 30
  cidades, `rng(29)`; índice direto 0..29, não `(draw+1)%30` como no 1986);
- `0x11870`: tesouro, `rng(count-1)` sobre os itens da cidade escolhida;
- `0x11C14`: suspeito, `rng(8)+1` (1..9, sem Carmen), quando o campo da
  cidade em `0x3A7C` é `< 0x1D`.

**Dumps do DOSBox (debugger interno).** Três dumps foram obtidos com o
debugger (`Alt+Pause`), via `MEMDUMPBIN DS:0000 ffff`: `build/1990/ui/dbg/run1`,
`run2` e `run3` (ignorados). Em todos `0x36AA = 30` e a lista `0x36AC` tem 30
nós na **ordem alfabética do pack** (Athens..Tokyo, índices 0..29). A simulação
do LCG32 com o algoritmo de `0xFBF6` reproduz a adjacência exata e o estado
final:

| Dump | Estado inicial (`0x36A6/0x36A8`) | Draws | Estado final (`0x3494/0x3496`) |
|---|---|---|---|
| run1 | `0x0EDAC6` | 67 | `0x565BB9B3` |
| run2 | `0x0EE26E` | 70 | `0x47B0DEDC` |
| run3 | `0x0EF028` | 71 | `0x8266C031` |

No run2, depois do grafo o RNG vai para `0x1A78C436` com cidade 20 (Paris) e
tesouro 2 (terceiro item), exatamente como o dump. Isso prova a lista, o
grafo, o LCG32 e a ordem cidade -> tesouro. Os vetores estão em
`godot/tests/run_tests.gd` (`GRAPH_1990_A/B/C`); em nenhum dos três seeds o
`F31E` rejeitou aresta (a simulação sem F31E casa com o dump).

O port 1990 agora usa `lcg32_1990.gd`, `TravelGraphScript.build_1990` e a
ordem 1990 em `GameFlow._draw_case`; a pista também já está ligada. O caminho
1986 continua no LCG16 e na ordem antiga; o §5.12 lista o que ainda falta
(os draws do mandado).

### 5.12 G14: semente, lista de cidades, grafo, pista e relógio

**Semente (provada).** `FUN_1000_0117` (`0x10138`) chama
`FUN_1000_5432(0,0x3494)`; essa função (`0x15432`) executa `INT 1A AH=0` em
`0x1543C` e grava `DX` e `CX` direto em `DS:0x3494/0x3496`. Não há mistura
com o relógio: o estado inicial é o contador de ticks do BIOS. A semente do
DOSBox não é observável sem dump de memória ou hook de `INT 1A`; o port usa
`SESSION_SEED` como escolha determinística, sem afirmar paridade.

**Lista circular de cidades (provada e implementada).** `0x108C6..0x10947`
monta `0x36AC` como lista circular de 30 nós de `0x26` bytes; o nome fica em
`+6` e casa com `CITIES.DAT` registro `cidade*100+0`, payload `+5`. Os dois
dumps mostram `0x36AA = 30` e a ordem Athens..Tokyo, igual ao `cities.json`
(id 100..129). O draw da cidade é o índice direto 0..29.

**Grafo de viagem (provado e implementado).** `FUN_0000_FBF6` (`0xFBF6`)
guarda o estado do RNG em `0x36A6/0x36A8`, zera o grau e, para nível 1..4,
tenta dar até quatro vizinhos a cada nó com `rng(0x36AA)` (0..30). O nó
escolhido anda `draw` passos a partir da própria cidade e a aresta é aceita
se o candidato tem grau livre e não está a até 4 saltos. A simulação sem o
`FUN_0000_F31E` reproduziu **três** adjacências e os três estados finais dos
dumps: run1 (`0x0EDAC6 -> 0x565BB9B3`), run2 (`0x0EE26E -> 0x47B0DEDC`) e
run3 (`0x0EF028 -> 0x8266C031`). O run3 foi extraído do dump
`build/1990/ui/dbg/run3` (mesmo `MEMDUMPBIN 1b11:0000 ffff`) e entrou em
`godot/tests/run_tests.gd` como `GRAPH_1990_C`: a adjacência observada casa
exatamente com a simulação sem F31E, então **F31E não rejeitou nenhuma aresta
nesses três seeds**. `F31E` valida o layout dos rótulos no mapa 300x107 e
**pode** devolver 0; nesse caso `FBF6` desfaz a aresta (`0x0fbf6.c:52-58`).
A rejeição não consome RNG, mas muda o grau e pode mudar quantos draws os
níveis seguintes fazem. **F31E foi decodificada e implementada** (item 32):
as primitivas `12B2/1389/1679/175B` vivem no overlay `00E4`, recuperado do
dump de memória; o layout reproduz byte a byte os 15 retângulos dos três
dumps. O filtro está em `MapLabelLayout1990` (`godot/src/core/
map_label_layout_1990.gd`) e é ligado quando as cidades trazem `map.x/map.y`.
Em 20.003 seeds de `INT 1A` (0..0x1800B0), 43 (0,215%) têm ao menos uma
rejeição, sempre com grau 4 em aglomerados densos; todos mudam o grafo ou o
RNG. Os três dumps de referência continuam sem rejeição. Continua `[unk]` só
o loader que preenche o overlay `00E4` e o writer do `y1=310` do viewport; a
regra de layout é determinística e está fechada.

### 5.13 F31E: layout dos rótulos no mapa

`FUN_0000_F31E` (`0xF31E`) é o filtro de aceitação de aresta do grafo 1990.
Depois de tentar uma aresta, `FBF6` chama F31E para a cidade e para o vizinho;
se qualquer um devolver 0, a aresta é desfeita (`0x0fbf6.c:44-59`). A regra
foi decodificada a partir do overlay de código `00E4` (recuperado por dump de
memória; as primitivas `12B2/1389/1679/175B` não estão na imagem estática) e
implementada em `godot/src/core/map_label_layout_1990.gd`.

- **Viewport**: `(73,10)-(180,310)` (o valor runtime `y1=310`; a imagem
  estática guarda 54). O `writer` exato do 310 é `[unk]`.
- **Slot da cidade**: `(map.y+71, map.x+8)` 4×4. O mapa é desenhado
  rotacionado; `+2` do nó é `map.y` e `+4` é `map.x`.
- **Rótulo**: vertical, `CROSS=7` de largura por `largura_small(nome)+1` de
  altura. A largura é a soma dos `step` da fonte `small` (`fonts.json`); a
  tabela 32..126 está embutida no port para não depender do pack.
- **Direções** (`DS:0x18D8/0x18DA`, 8 pares): `(0,1)`, `(0,-1)`, `(-1,1)`,
  `(-1,-1)`, `(1,1)`, `(1,-1)`, `(-1,0)`, `(1,0)`.
- **Colisão**: `1679` é interseção estrita (encostar na borda não conta);
  `12B2(-2,-2)` expande o slot em 2 px para o teste; `51B6` (memcmp) exige o
  rótulo inteiro dentro do viewport; `51DE` grava o retângulo aceito.
- **Algoritmo**: para cada rótulo `i` (0 = cidade, 1..grau = vizinhos), tenta
  as 8 direções a partir de `retry`, testa viewport, slots de todas as cidades
  e rótulos já colocados; se algum não couber, repete o layout inteiro com
  `retry+1` até 8; devolve 0 se falhar. A direção inicial de cada tentativa é
  `retry` (não 0).

**Validação.** O modelo reproduz **byte a byte** os 15 retângulos dos três
dumps (`run1/run2/run3`) e as três adjacências/estados finais
(`GRAPH_1990_A/B/C`). Nos três seeds F31E não rejeitou. Em 20.003 seeds de
`INT 1A` (0..0x1800B0), 43 (0,215%) têm ao menos uma rejeição, sempre com
grau 4 em aglomerados densos; em todos o grafo ou o RNG muda em relação à
simulação sem filtro. O port liga o filtro quando as cidades trazem
`map.x/map.y`; sem o mapa (chamadas sintéticas), ele fica desligado.

`[unk]`: o loader que preenche o overlay `00E4` e o writer do `y1=310` do
viewport; a regra de layout em si está fechada.

### 5.14 Scripts de animação (`0x17dd`) e o tick de 60 Hz

Os scripts da perseguição/armas vivem no segmento `0x17dd` (arquivo plano
`0x17DD0`), não no DGROUP. A VM é `FUN_0000_d0d8` (`0xd0d8`); `FUN_0000_d474`
copia 8 bytes de header, guarda o cursor em `script+8` e pré-carrega os
quadros `first..last` do bloco (1500/1400/1600). A **cópia de runtime**
(`0x197f:0000`) difere da imagem estática em 3 bytes (`0x60`, `0x68`,
`0x1fc` do segmento); a de runtime é a correta e é a usada nas tabelas.

**Tick.** `FUN_0000_6293(0x3c)` reprograma o PIT para **60 Hz** (divisor
19886; `int 8` em `0x636f`). `DAT_2c9c = 0x14` = **20 ticks = 0,3333 s** por
passo do laço direto da arma; o `wait` dos scripts usa o contador de 32 bits
`DS:0x2c98/0x2c9a`, também a 60 Hz.

**Formato (bytecode, cursor `script+8`):**

| opcode | bytes | efeito |
| --- | --- | --- |
| `00` | 1 | fim |
| `01 count:u16 period:u16` | 5 | `count` chamadas de `d7fa`, uma a cada `period` ticks |
| `10..1f arg:u16` | 3 | callback/som `idx` com `arg` (0 = mostra recurso/som) |
| `20..2f count:u16 rel:i16` | 5 | loop: corpo `count+1` vezes |
| `30..3f mask:u16 val:u16` | 5 | flags |
| `40..4f dx:i16 dy:i16` | 5 | soma posição |
| `50..5f x:i16 y:i16` | 5 | define posição |
| `60..6f first:u16 last:u16` | 5 | intervalo de quadros |
| `70..7f ax ay vx vy` | 9 | velocidade (32 bits; alta = px) |
| `80..8f ...` | 9 | aceleração |
| `90..9f mode` | 2 | desenha agora |

**Durações (60 Hz):** armas `0x0000` 1501–1504 = 68 ticks (1,133 s),
`0x0036` 1505–1508 = 86 ticks (1,433 s), `0x0094` 1509 = 29 ticks; fuga
`0x01d7` 1401–1404 = 280 ticks (4,667 s), `0x0228` 1405–1409 = 429 ticks
(7,150 s), `0x0258` 1410–1417 = 315 ticks (5,250 s); perseguição `0x00bb`
1601–1606 = 580, `0x00f6` 1607–1611 = 272, `0x015e` 1612–1619 = 256 e
`0x01a1` 1620–1629 = 480 ticks. As sequências `[id, ticks]` e os sons estão
tabelados no `build/1990/report-33.md` (ignorado) e no port em
`WEAPON_SCRIPT_SEQUENCES`/`escape_script_sequence`.

**Port.** O laço direto usa 6/7 passos de 20 ticks (2,0/2,33 s; som 206 por
passo); depois vêm 30 ticks de pausa, o script (arma ou fuga) e mais 30 ticks
no ramo do suspeito. A primeira visita à cidade anterior soma 180 ticks. A
posição/hotspot do sprite e os opcodes `0x80`/`0x90` seguem `[unk]`; o port
usa as bordas do painel e o centro vertical de 133 para as armas e a base
`163` para o corpo.

**Horas de viagem (provadas e implementadas).** `FUN_0000_ecc2` (`0xecc2`)
calcula `horas = min((|dx|+|dy|+1)/40 + 2, 7)`, com divisão inteira, a partir
das coordenadas `map.x`/`map.y` de origem e destino; o voo atualiza o relógio
uma hora por segmento (`FUN_1000_3ac6(1,0)`) e fecha com o total. O
`CaseEngine` liga essa fórmula quando `case_style == "1990"` e mantém
`(|dx|+|dy|)/50 + 3` no 1986. A tabela em `DS:0x1cdc` que `FUN_1000_0e3c`
(`0x10e3c`) percorre é de **limiares de rank** (`[0,1,5,12,20,30]`), não de
horas de viagem; a premissa antiga de uma tabela de horas em `0x1cdc` estava
errada.

**Pista da testemunha (provada e implementada).** Em `FUN_1000_2B42`
(`0x12B42`), para cada uma das três pistas:
1. `rng(3)` em `0x12DC0` escolhe o deslocamento; a categoria é
   `pista*4 + rng + 1` (grupos 1-3, 5-7, 9-11; 4/8/12 não aparecem). A
   categoria precisa existir **nas duas** listas (`piVar1` = cidade do
   suspeito, `piVar2` = cidade atual); se não existir, o original **repete o
   `rng(3)`** até achar (laço externo de `0x12B42`);
2. se a cidade atual é a do suspeito: `rng(at_suspect_count-1)+1`
   (`0x12D5C`); se é a anterior: `rng(7)+1` para o prefixo (`0x12BCA`) e
   `rng(city_phrase_count-1)+1` para a frase (`0x12C24`); senão **não há
   draw** — a resposta genérica é indexada pela categoria (`0x12D54`);
3. atributo: `rng(4)` (`0x12C63`), até cinco tentativas
   `rng(255) <= threshold` (`0x12C76`) e `rng(phrase_count-1)+1` para a
   frase (`0x12CC9`);
4. por último `rng(2)` em `0x12DA0` escolhe a variante do papel; o índice
   1-based é `categoria*3 - rng(2)`.

O `CaseEngine` liga essa ordem quando `case_style == "1990"`; o retry da
categoria consome os draws extras como o original. O laço do original não tem
contador de tentativas; o port usa uma trava de 256 (segurança contra a
categoria que não existe nas duas listas) e registra o caso como `[unk]`.
Com os dados do pack, o único par sem interseção em um grupo é Bamako (102) x
Montreal (114) no grupo 5-7, e a falha cai no slot do meio: o resultado real é
**1 pista**, não 2. Não há par real de 2 pistas neste pack; a UI e o fluxo
foram ajustados para 1..3 e testados com uma lista sintética de 2.

**Resultado da investigação e esconderijo (corrigidos).** `FUN_1000_2edd`
(`0x12EDD`) é o handler do resultado, depois da entrada/áudio. A ordem provada
é:
1. se a cidade atual é a do suspeito e `0x265A` ainda é 0, sorteia o
   esconderijo com `rng(2)+1` e **repete enquanto cair no local confirmado**
   (`local_12`; `0x1312F..0x13141`); o original não tem contador;
2. se `0x265A` já existe e `local_12 == 0x265A`, chama a prisão (`0x17C8`);
3. avança o relógio (sem RNG) e, na cidade do suspeito, consome
   `rng(2)` para a arte/pose da transição (`0x131A6`, a linha 159 do
   decompilado) e `rng(2)` para o som (`0x131FB`, linha 190). A mesma
   variante escolhe a arma e a pose de fuga (`FUN_1000_3EB1`), então é **um**
   draw de arte, não dois;
4. na cidade anterior (`0x3982 == 0x39A0`, com `0x399E` não nula e diferente
   da atual), consome `rng(3)` para o som (`0x13281`) e `rng(2)` para a arte
   (`0x132A5`).

O port antes sorteava o esconderijo na entrada de `investigate`, antes dos
draws de áudio, sem repetir e sem consumir arte/som. `CaseEngine.investigate`
agora segue a ordem acima quando `case_style == "1990"`, expõe
`investigation_weapon_variant`, `investigation_transition_sound` e
`investigation_escape_pose` (a pose repete o valor da arma) e devolve
`weapon_variant`/`transition_sound`/`escape_pose` no resultado. O caminho 1986
continua prendendo antes do relógio/áudio, como antes. O retry do esconderijo
usa o mesmo limite de segurança `CATEGORY_ATTEMPTS_1990` porque o original não
tem contador e uma cidade com um único local travaria o laço; isso continua
`[unk]`.

**Relógio e movimento (provados).** `FUN_1000_3AC6` (`0x13AC6`) avança a hora
`0x19EA` e o dia `0x19E8`, **sem RNG**; a pausa noturna é `hora < 8` ou
`hora >= 23` (+9 h, `0x13B69/0x13B70`) e o timeout é `dia >= 6 && hora >= 17`
(`0x13BA5/0x13BAC`). O 1986 usa `hora >= 22` ou `< 7` e domingo 17h. O
movimento do suspeito em `0xEA0E` faz `rng(neighbors-1)` e **repete o draw**
enquanto cai na cidade anterior (`0xEA28..0xEA4E`), diferente do 1986, que
avança o anel sem novo draw. Na primeira investigação na cidade do suspeito
(`0x1312F`), o original sorteia o esconderijo com `rng(2)+1`, **depois do
resultado** e repetindo enquanto cair no local confirmado, e guarda em
`0x265A`; o port faz o mesmo em `investigate` com `hideout_location` (ver o
parágrafo do resultado da investigação). Em um caso com menos de 3 pistas, o
local sorteado pode não estar na lista exibida; esse caso continua `[unk]`.

**Mandado (medido; sem implementação).** `FUN_0000_E001` (`0xE001`) varre os
10 suspeitos e, **em todo COMPUTE**, imprime "Wait..." (`0x1793`) e entra no
laço de animação: cada iteração de um `do..while` consome `rng(4)` (`0xE09A`)
e `rng(0xF)` (`0xE0AE`), nessa ordem. O corpo roda **ao menos uma vez**. A
condição de repetição é `FUN_0000_5C47`, o OR de `0x2c8a|0x2c88|0x2d12`
(flags do driver de som), **não uma tecla**: o laço roda enquanto o som 217
(`0xd9`, sequência de tons só de `CARMEN.DAT`; ausente de `MIDISND` e
`DIGISND`) ainda toca.

O experimento do item 27 usou o debugger com `F5` (não existe comando `RUN`
no 0.74-3) e breakpoints em `0F73:02F1` (entrada de E001) e `0F73:03BC`
(saída do `do..while`), com o segmento calculado de `DS - 0x196F + 0xDD1`.
Três execuções deram **250 draws = 125 iterações** cada:

| Run | Config | Estado A (entrada) | Estado C (saída) | Draws |
|---|---|---|---|---|
| probe27g | cycles 3000, PC speaker padrão | `0xFE17373F` | `0x851A4749` | 250 |
| probe27j | cycles 3000, `pcspeaker=false`, `sbtype=none` | `0x46634A0D` | `0x4B4DDBC7` | 250 |
| probe27k | cycles 10000, idem | `0x20375D05` | `0x40C2DB7F` | 250 |

Em todas, `C` está a exatamente 250 passos do LCG32 a partir de `A`
(`A -> LCG -> ... -> C`), então a ordem `rng(4)`/`rng(0xF)` por iteração está
confirmada; o que **não** é 2 é o número de iterações. O laço só para quando o
driver zera as flags, e esse tempo é a duração da cue 217 no relógio de
quadro. Desligar o speaker no DOSBox não encurtou o laço: a flag é de
software/PIT, não do alto-falante físico. O número de quadros continua
dependendo do driver/hardware/relógio de vídeo; 125 é o valor medido no
DOSBox, não uma constante provada da máquina original.

**Decisão.** O port **consome 250 draws por COMPUTE** 1990 (125 iterações de
`rng(4)`+`rng(0xF)`), o valor medido em três runs do debugger e fixado em
`WARRANT_WAIT_FRAMES_1990`; a regra é 2 draws por quadro da cue 217. O número
de quadros é a duração da cue no relógio de quadro do DOSBox (125); se a cue
ou o relógio mudar em outra configuração, o valor precisa ser revisto, mas
250 é a referência do projeto para o caminho `nosound`/PC speaker.

**Como os dumps foram obtidos (debugger do DOSBox).** O `dosbox` do pacote
não traz a tabela de comandos do debugger; foi compilado um 0.74-3 com
`./configure --enable-debug` (a única correção foi trocar `win->_begy` por
`getbegy(win)` em `src/debug/debug_gui.cpp`). O debugger desenha em curses no
**terminal/PTY** do processo, não na janela SDL. O probe sobe o DOSBox no
Xvfb, espera o caso, envia `Alt+Pause`, e digita no PTY:

```
MEMDUMPBIN 1b11:0000 ffff
```

**Não existe comando `RUN` no 0.74-3** (o `RUN` antigo dos probes na verdade
não fazia nada; o debugger retomava sozinho quando um IRQ mudava `CS:EIP`).
Para retomar de fato use `F5`; o `curses` com `keypad()` aceita a sequência
xterm `\x1b[15~`. Para medir o COMPUTE do item 27, o probe usa `F5` e
breakpoints em `0F73:02F1`/`0F73:03BC` (entrada/saída de E001), com o segmento
calculado de `DS - 0x196F + 0xDD1` porque o segmento de carga variou entre
`0x1A1` e `0x1A2` nos runs (DS `0x1B11`/`0x1B10`).

`MEMDUMPBIN` grava `MEMDUMP.BIN` no diretório de trabalho do processo. Com o
segmento de carga `0x1A2`, o segmento de dados no dump é `DS=0x1B11` (carga
`0x1A2` + `0x196F`); a lista `0x36AC`, o RNG `0x3494` e o grafo ficam nesse
dump. Os arquivos ficam em `build/1990/ui/dbg/run1`, `run2` e `run3`
(ignorados). O `MEMDUMP.BIN` dos runs tem 65535 bytes (`ffff`); para 64 KiB
exatos, usar `10000`.

**Decisão.** O caminho 1990 usa o **LCG32**, a **lista alfabética**, o
**grafo de `0xFBF6`**, a ordem **cidade -> tesouro -> suspeito**, a **ordem
da pista** (categoria/fonte/atributo/papel, com retry), o movimento com
redraw, a pausa noturna `<8`/`>=23` e a **ordem do resultado da investigação**
(esconderijo depois do resultado e repetindo o local; arte/som da transição).
O 1986 permanece no LCG16 e na ordem antiga. `[unk]` restante: a trava de 256
do retry (o original não tem contador), a trava do retry do esconderijo e o
efeito exato de `F31E` em seeds não amostrados (não rejeitou em três dumps; a
tabela `DS:0x1858` e as primitivas de colisão continuam sem reprodução). Os
draws do mandado são consumidos (250 = 125 quadros) e o valor está fixado em
`WARRANT_WAIT_FRAMES_1990`.
