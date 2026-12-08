# Enhanced 1990 — paleta das ilustrações e placeholders de texto

> Documento interno de pesquisa (ignorado pelo git). Não contém imagens;
> contém formato, offsets, tabelas de cores derivadas e curtos exemplos de
> tokens necessários para documentar a substituição.

Alvo: `assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin`
(SHA-256 `028a74e…28d9`) e `assets/originals/1990/{CITIES,CARMEN}.DAT`.
Complementa `reference/1990/README.md` §2 e §3 sem substituí-lo.

## 1. Paleta das ilustrações de cidade

### Onde está

A paleta é **por cidade** e mora no próprio registro da cidade:

- `CITIES.DAT`, registro `id = cidade*100 + 1` (o "record 1" que o README
  chamava de "header?").
- 30 cidades, 30 paletas. Todas têm o primeiro word = 1 e `colors = 0x10`
  (um grupo de 16 cores).
- Registro de 99 bytes; conteúdo depois do prefixo de 1 byte do container:

| offset no payload | bytes | conteúdo |
|---|---|---|
| 0 | 1 | prefixo do container (não é dado da paleta) |
| 1..2 | 2 | `u16 linked_count = 1` — o loader lê `linked_count` recursos a partir de `id+1` (em `cidade*100+2`, a ilustração). `FUN_0000_db68` depois sobrescreve esse word com a máscara de slots alocados por `FUN_0000_7906`. |
| 3 | 1 | `u8 colors = 0x10` — cores por grupo (16) |
| 4..51 | 48 | **16 cores RGB, 6 bits por componente** (16×3) |
| 52..98 | 47 | tabela extra ainda não usada pelo renderizador (ver §1.3) |

O ponteiro que o jogo passa ao setter aponta para o byte 1 (depois do prefixo);
por isso o código lê a paleta em `ptr + 3` (offset 4 do payload).

### Caminho no código

- `FUN_0000_88fd` (0x88fd): escreve RGB nas portas `0x3c8`/`0x3c9`, 3 bytes
  por cor (valores 0..63).
- `FUN_0000_7f14` (0x7f14): percorre os 16 bits do word de grupos (a máscara
  que `FUN_0000_db68` gravou); para cada bit `i` setado chama
  `FUN_0000_88fd(ptr + grupo*0x30 + 3, 16, i*0x10)`. Ou seja,
  cada grupo de 16 cores vai para os registradores `i*16 .. i*16+15`.
- `FUN_0000_db68` (0xdb68): carrega o recurso, reserva os grupos livres com
  `FUN_0000_7906` (0x7906, `ceil(colors/16)` bits no mapa global `0x2df2`) e
  chama `FUN_0000_7f14`.
- `FUN_0000_ea0e` (0xea0e): ao montar a tela de cidade chama
  `FUN_1000_395f(0x19be, *(cidade+0x1a) + 1, 0xffff)`, isto é, carrega o
  registro `cidade*100 + 1` como paleta.

Receita de extração (sem asset no doc):

```python
# recs = read_container("CITIES.DAT"); payload = data[off:off+ln]
count = payload[1] | (payload[2] << 8)     # 1 (recurso ligado: id+1)
colors = payload[3]                        # 0x10
pal6 = [tuple(payload[4+i:4+i+3]) for i in range(0, 48, 3)]
rgb8 = [tuple(v << 2 for v in c) for c in pal6]
```

Os mesmos 99 bytes aparecem nas paletas de UI do `CARMEN.DAT` ids 1000, 1100,
1200, 1300, 1400, 1500 e 1600; `FUN_1000_001b` carrega 1100/1300/1500/1000/1200
na inicialização. Elas não são a paleta da ilustração, mas usam o mesmo formato.

### Escala e ordem dos pixels

- Componentes são 6 bits (0..63). Para 8 bits, multiplica por 4 (`v << 2`);
  é exatamente o valor gravado nos BMPs, por isso a comparação é exata.
- Ilustração: 138×149, 4 bpp empacotado, `stride = 69`.
- **Nibble alto = pixel par (esquerda); nibble baixo = pixel ímpar (direita).**
- Na tela 320×200, a ilustração de 138×149 ocupa o retângulo
  **`(4,46)-(141,194)`** (canto superior esquerdo em x=4, y=46).

### Evidência

Comparação pixel a pixel entre a ilustração decodificada (modo 3 + paleta do
registro 1) e o recorte `(4,46)` das telas BMP:

| BMP | cidade | acertos de paleta | igualdade na região |
|---|---|---|---|
| CARMEN08 / 09 / 17 / 21 | San Marino (126) | 15/16 | **100,00%** |
| CARMEN11 / 12 | Reykjavik (123) | 15–16/16 | **100,00%** |
| CARMEN13 | Port Moresby (122) | 14/16 | **100,00%** |
| CARMEN14 | Moscow (116) | 16/16 | **100,00%** |
| CARMEN15 | Paris (120) | 13/16 | **100,00%** |
| CARMEN16 | Buenos Aires (105) | 15/16 | **100,00%** |
| CARMEN18 | Singapore (127) | 15/16 | **100,00%** |
| CARMEN19 | Bangkok (103) | 15/16 | **100,00%** |
| CARMEN20 | Kigali (110) | 15/16 | 99,98% |

12 dessas 13 telas batem 100% dos 20.562 pixels; Kigali bate 99,98% (poucos
pixels de borda). A ordem de nibble trocada cai para ~77–90% e/ou desloca a
região em 1 px. O `CARMEN10` é a tela de mapa/dossiê, não uma ilustração de
cidade.

Artefatos gerados (ignorados): `build/1990/palette/`
- `106_cairo.png` / `106_cairo_x3.png`
- `100_athens.png` / `100_athens_x3.png`
- `evidence_portmoresby.png` — BMP13 recortado × ilustração decodificada (idênticos)
- `palettes.json` — tabela 6-bit e 8-bit de Cairo e Atenas
- `palettes_all.json` — as 30 paletas (6-bit e 8-bit)
- `cities_all_contact.png` — as 19 cidades de modo 3 renderizadas com a própria
  paleta (as 11 restantes são modo 4, layout ainda em aberto); todas
  reconhecíveis (Sphinx, Partenon, Big Ben, Ópera de Sydney etc.)

### Cores compartilhadas

Todas as 30 cidades compartilham os índices 0, 1 e 2:

| índice | 6-bit | 8-bit |
|---|---|---|
| 0 | `00 00 00` | `#000000` |
| 1 | `10 10 10` | `#404040` |
| 2 | `28 28 28` | `#a0a0a0` |

Os demais índices variam por cidade (céu, terra, vegetação, pedra). Cairo e
Atenas, por exemplo:

**Cairo (106), registro 10601:**

| # | 6-bit | 8-bit |
|---|---|---|
| 0 | 00 00 00 | `#000000` |
| 1 | 10 10 10 | `#404040` |
| 2 | 28 28 28 | `#a0a0a0` |
| 3 | 38 28 24 | `#e0a090` |
| 4 | 14 18 38 | `#5060e0` |
| 5 | 14 08 08 | `#502020` |
| 6 | 24 10 0c | `#904030` |
| 7 | 28 18 14 | `#a06050` |
| 8 | 30 20 1c | `#c08070` |
| 9 | 34 2c 2c | `#d0b0b0` |
| 10 | 28 14 0c | `#a05030` |
| 11 | 28 1c 18 | `#a07060` |
| 12 | 34 28 1c | `#d0a070` |
| 13 | 20 14 10 | `#805040` |
| 14 | 3c 34 30 | `#f0d0c0` |
| 15 | 3f 3f 3f | `#fcfcfc` |

**Atenas (100), registro 10001:**

| # | 6-bit | 8-bit |
|---|---|---|
| 0 | 00 00 00 | `#000000` |
| 1 | 10 10 10 | `#404040` |
| 2 | 28 28 28 | `#a0a0a0` |
| 3 | 38 28 24 | `#e0a090` |
| 4 | 18 1c 3c | `#6070f0` |
| 5 | 0c 0c 0c | `#303030` |
| 6 | 14 14 14 | `#505050` |
| 7 | 20 20 20 | `#808080` |
| 8 | 2c 2c 2c | `#b0b0b0` |
| 9 | 04 14 00 | `#105000` |
| 10 | 08 1c 00 | `#207000` |
| 11 | 08 24 00 | `#209000` |
| 12 | 20 00 00 | `#800000` |
| 13 | 3c 18 18 | `#f06060` |
| 14 | 3f 3f 3f | `#fcfcfc` |
| 15 | 1f 1f 1f | `#7c7c7c` |

A paleta é independente do codec: as cidades de modo 3 (`0xB300`, já fechadas)
e as de modo 4 (`0xB400`, layout em aberto) usam o mesmo registro 1, o mesmo
4 bpp e a mesma ordem de nibble. Fechar o layout do modo 4 não muda esta
paleta.

### 1.3 Bytes 52..98

Os ~47 bytes finais do registro 1 não são lidos pelo renderizador de paleta
(`+3`, 48 bytes por grupo). Têm valores >63, então não são RGB de 6 bits; são
provavelmente outra tabela do registro (remap/dither ou metadado de mapa).
Ficam registrados como pendência, sem efeito na renderização atual.

## 2. Placeholders de texto `0x80`–`0x83`

### 2.1 No 1986

`FUN_1000_5399` (linear `0x15399`) varre `'@' + dígito`; índice =
`dígito - 0x2f` (então `@0` → 1). A tabela em `0xf63e` é:

```
03 00 "He" 00 "he" 00 "his" 00
03 00 "She" 00 "she" 00 "her" 00
```

Logo: `@0` = He/She, `@1` = he/she, `@2` = his/her.

### 2.2 No 1990

O encoding mudou para **um byte por token**: `0x80 + N` substitui `@N` (os
espaços que cercavam `@N` foram embutidos na string de substituição).

Os templates de 1990 começam direto no verbo (`said`, `wanted`, `changed`,
`left`…), sem o sujeito nominal: o jogo prefixa uma frase de abertura do EXE,
como “A suspicious person was here and” (`0x1ab82`) ou “All I know is that”
(`0x1ab6f`). Por isso `0x81` é pronome (he/she), não o nome do personagem.

- Parser: `FUN_1000_3e03` (linear `0x13e03`). Para cada byte `b >= 0x80`,
  índice = `b - 0x80`, e o texto é substituído in-place pela string `index` da
  tabela (via `FUN_1000_43cb`, `0x143cb`). Bytes < 0x80 passam intactos.
- Chamador: `FUN_1000_2b42` (linear `0x12b42`, em `0x12d2a..0x12d4a`) monta a
  tela de conexões; escolhe a tabela pelo gênero do suspeito
  (`[0x3996]*14 + 0x1ce8`): `0x0000` → masculino, não-zero → feminino.
- Tabela (linear **`0x1bd70`**, DS:`0x2680`):

```
"She " 00 " she " 00 " her " 00 " her " 00 00
"He "  00 " he "  00 " his " 00 " him " 00
```

Ou seja:

| byte | índice | feminino | masculino | função |
|---|---|---|---|---|
| `0x80` | 0 | `She ` | `He ` | sujeito maiúsculo (início de frase) |
| `0x81` | 1 | ` she ` | ` he ` | sujeito |
| `0x82` | 2 | ` her ` | ` his ` | possessivo |
| `0x83` | 3 | ` her ` | ` him ` | objeto |

As strings já incluem os espaços à esquerda/direita (por isso `0x81` aparece
colado nas palavras no dado bruto). `0x80` não ocorre nos textos de cidade
analisados.

### 2.3 Amostras e contagem

Varredura de todos os registros 3, 4 e 11..22 das 30 cidades:

| byte | ocorrências | papel |
|---|---|---|
| `0x81` | 207 | sujeito (he/she) |
| `0x82` | 60 | possessivo (his/her) |
| `0x83` | 3 | objeto (him/her) |
| `0x80` | 0 | — |

Exemplos (Cairo 106, registro 10611 e 10612):

- `changed\x82money to pounds` → “changed **his** money to pounds” /
  “changed **her** money to pounds”.
- `said\x81planned to photograph the pyramids` → “said **he** planned …”.

Atenas (100):

- `changed\x82money to drachmas` → “changed his/her money to drachmas”.
- `had a Greek dictionary in\x82pocket` → “… in **his/her** pocket”.
- `said\x81wanted to measure the Parthenon` → “said **he/she** wanted …”.

As três ocorrências de `0x83` (objeto):

- Baghdad 10116: `said\x81had a job waiting for\x83at an oil field`
  → “… waiting for **him/her** at an oil field”.
- Colombo 10713: `said serendipity had led\x83to a study of Serendip culture`
  → “… had led **him/her** to a study …”.
- Montreal 11420: `said an astrologer told\x83to invest in lead`
  → “… told **him/her** to invest …”.

O 1986 não tinha `@3`; os textos de 1990 foram reescritos com construções de
objeto e por isso o índice 3 foi acrescentado à tabela.

### 2.4 Observação de espaçamento

Duas ocorrências de `0x81` já vêm seguidas de espaço no dado:
Lima 11122 (`said\x81 had been invited…`) e Moscow 11612
(`said\x81 had always wanted…`). Como a substituição é `" she "`, o resultado
literal teria dois espaços; o renderizador de texto quebra/collapsa espaços na
montagem da linha. Não é um token diferente.

## 3. O que deve ser mesclado no README principal

1. §3 (imagem): acrescentar que a paleta da ilustração é o registro
   `cidade*100+1` (`u16 count=1`, `u8 colors=0x10`, 48 bytes RGB de 6 bits em
   `payload+4`), carregada por `FUN_0000_ea0e` → `FUN_1000_395f` →
   `FUN_0000_db68` → `FUN_0000_7f14` → `FUN_0000_88fd`, com `v<<2` para 8 bits.
2. §3: fixar a ordem dos pixels — **nibble alto = pixel par**, ilustração em
   `(4,46)` na tela 320×200, validada pixel a pixel em 13 telas BMP de cidade
   (12 com 100% e Kigali com 99,98%).
3. §2 (texto): trocar “a substituição ainda não foi fechada” pelo mapeamento
   `0x80..0x83` = `@0..@3` (sujeito maiúsculo, sujeito, possessivo, objeto),
   tabela em `0x1bd70` e parser `FUN_1000_3e03`.
4. §5: remover “fechar a paleta” e “mapear placeholders” dos próximos passos;
   resta só a tabela de 47 bytes do fim do registro 1 e o layout do modo 4.
