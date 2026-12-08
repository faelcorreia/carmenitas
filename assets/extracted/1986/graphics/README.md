# Gráficos — Carmen Sandiego (DOS, 1986)

> **Uso interno / pesquisa.** Arte extraída do jogo original apenas para
> engenharia reversa e referência de layout. Não redistribuir nem publicar.

Este diretório é gerado por:

```bash
python3 -I tools/decode_graphics.py            # 1:1
python3 -I tools/decode_graphics.py --scale 2  # ampliado, para inspeção
```

Saída:

```
assets/extracted/1986/graphics/
├── manifest.json
├── cities/*.png          # 30 ilustrações de cidade (registro 2 dos .CIT)
└── resources/*.png       # 73 recursos de CARMEN.DAT (ids 101..3016)
```

**Fonte:** `assets/originals/1986/` (versão 1986, EXE de 27.059 bytes). O diretório
`/mnt/Media/Downloads/cmworldd/` é a **Deluxe Edition** (CARMEN.DAT de
1,1 MB, com AUDIO.DAT/DIGISND.DAT/MIDISND.DAT) e não é a referência deste
projeto.

## Técnica usada: sprites raster retangulares (não é tile/vector)

Toda a arte do jogo é **bitmap raster retangular de 4 cores** no modo CGA
4 (320×200, 2 bits por pixel, paleta 1). Não há sprites de hardware, tiles,
vetores nem planos de bits escondidos. O que existe é:

1. **Imagens retangulares** com cabeçalho de 6 bytes e pixels crus ou
   comprimidos por RLE.
2. **Blit retangular com clipping** direto para a memória de vídeo.
3. **Blit com OR** (usado para texto, molduras e padrões de hachura).
4. **Cópia de retângulo tela→tela** (usada para rolagem/animação), com
   preenchimento de uma cor nas linhas fora da origem.
5. **Fonte bitmap** desenhada pelo mesmo pipeline (glyph → máscara 2bpp →
   OR/AND no framebuffer).

Não há canal alfa nem máscara de transparência armazenada. Os sprites
dependem do fundo preto (índice 0) das cenas; quando precisam aparecer
sobre outra coisa, o retângulo inteiro é redesenhado/coberto.

## Formato de imagem

Cabeçalho de 6 bytes, little endian:

| Offset | Campo | Significado |
|---|---|---|
| +0 | `u16 rows` | altura em linhas |
| +2 | `u16 width_units` | largura em **unidades lógicas** (1 unidade = 2 px) |
| +4 | `u16 stride` | bytes por linha; sempre `width_units / 2` |
| +6 | pixels | `rows * stride` bytes após descompressão |

- **Largura física** = `4 * stride` = `2 * width_units` pixels.
- Cada byte contém **4 pixels de 2 bits**, do mais significativo para o
  menos significativo: bits 7-6, 5-4, 3-2, 1-0.
- O tamanho descomprimido é `rows * stride`; o registrador de carga
  (`0x129f2`) aloca `rows*stride + 6`, copia o cabeçalho e descomprime o
  resto.
- O **checksum** de 1 byte (soma dos bytes & 0xFF) fica depois do payload
  e não faz parte da imagem.

### Compressão (RLE, variante PackBits)

Byte de controle lido como **sinal**:

```
n >= 0 : copia n+1 bytes literais
n <  0 : repete o próximo byte -n vezes
```

O laço para quando a saída atinge `rows * stride`. O decodificador original
está em `0x139f7`; o wrapper de carga em `0x129f2`.

Alguns recursos são gravados **sem compressão** (payload do tamanho exato
`rows*stride`). O decodificador detecta pelo tamanho: igual → cru; menor →
RLE. É o que acontece, por exemplo, com os 12 "landmarks" (ids 101–112) e
com boa parte dos sprites pequenos.

### Paleta

CGA modo 4, paleta 1. Valores confirmados pixel a pixel contra uma captura
do DOSBox:

| Índice | Cor | RGB |
|---|---|---|
| 0 | preto | `#000000` |
| 1 | ciano | `#00AAAA` |
| 2 | magenta | `#AA00AA` |
| 3 | branco | `#AAAAAA` |

## Sistema de coordenadas e vídeo

- Modo 1 no descritor de vídeo = **CGA 320×200**. A tabela de offsets de
  linha usa banco alternado a cada linha: linhas pares em `B800:0000 + 80*n`,
  ímpares em `B800:2000 + 80*n` (`stride` = 0x50 = 80 bytes).
- Modo 2 = **Hercules 720×348** monocromático, com 4 bancos de 0x2000 e
  90 bytes por linha (offset inicial +5).
- Modo 0 = buffer offscreen com a mesma geometria lógica.
- O descritor fica em `[0x84]`/`[0xFF66]` e tem: offset base, segmento,
  modo, origem Y, origem X, limite Y, limite X, tabela de offsets por linha
  a partir de `+0x10`.
- O jogo usa coordenadas lógicas de **160×200**: cada unidade X vale 2 px
  físicos. Por isso o blit faz `(x - origem_x) / 2` para achar o byte.
  A imagem de cidade, por exemplo, tem `width_units = 68`, ou seja, 68
  unidades = 34 bytes = **136 px**.

## Como a tela é montada

Rotinas principais (endereços lineares na imagem descompactada):

| Endereço | Papel |
|---|---|
| `0x12a28` | monta o descritor de vídeo e a tabela de offsets por modo |
| `0x12d33` | preenche retângulo (cor 0/5/10/15 duplicada nos dois nibbles) |
| `0x12f8c` | copia sprite retangular com clipping |
| `0x12e92` | blit com OR (texto/padrões) |
| `0x13003` | wrapper: blit de imagem com cabeçalho de 6 bytes |
| `0x13066` | copia retângulo tela→tela (rolagem/animação) |
| `0x12b4d` | carimba máscara 2bpp (texto/molduras) |
| `0x13133` | layout de texto com quebra de linha e alinhamento |
| `0x135bf` / `0x135a9` | widgets de texto multilinha |

O retângulo da imagem de cidade fica em **(20, 32)** na tela de 160×200
unidades (medido por correlação exata contra captura do DOSBox: 84,7% dos
pixels ciano/magenta batem pixel a pixel, o restante fica sob as caixas de
UI desenhadas por cima). As ilustrações têm 136×164 px e são recortadas
pelo widget.

## Inventário dos recursos de `CARMEN.DAT`

73 entradas; alguns ids são **aliases** do mesmo offset (ex.: 2001 = 1001,
3007–3016 = 2003–2012). Todos os recursos deste arquivo decodificam como
imagem válida.

| Ids | Tamanho | Conteúdo |
|---|---|---|
| 101–112 | 40×22 | 12 silhuetas de prédios/monumentos (landmarks) |
| 1001 (=2001) | 136×164 | terminal/teclado — moldura do computador de mandados |
| 1002 | 264×95 | mapa-múndi da tela de viagem |
| 1003 | 32×22 | retrato pequeno (rosto com chapéu) |
| 1004 | 36×35 | retrato pequeno (rosto com chapéu) |
| 1005–1012 | 40×12 | 8 tiras de um rosto/perfil (animação/fragmentos) |
| 1013–1015 | 36×17 / 44×17 | personagem armado |
| 1017 | 28×7 | arma |
| 2002 | 36×42 | personagem em pé (sobretudo/chapéu) |
| 2003–2007 | 52×13 | pernas — 5 quadros de caminhada |
| 2008–2012 | 80×68 | detetive armado — 5 quadros |
| 2013 | 56×32 | personagem mirando |
| 2014 | 32×32 | personagem |
| 2015–2019 | 36×16 | pernas — 5 quadros |
| 2020 | 40×48 | personagem em pé (maior) |
| 2021–2025 | 52×13 | pernas — 5 quadros |
| 2026 | 100×125 | cela com placa "JAIL" |
| 2027 | 52×27 | grades/close da cela |
| 2028 | 52×13 | pernas |
| 3001 | 104×36 | logotipo "Broderbund Software Presents" |
| 3002 | 252×147 | rua + fachada da ACME Detective Agency |
| 3003 | 280×52 | cenário largo (asa/visão de voo — a confirmar) |
| 3004 | 152×40 | veículo/animal (tubarão ou aeronave — a confirmar) |
| 3005 | 272×63 | logotipo-título "Where in the World is Carmen Sandiego?" |
| 3006 | 52×41 | Carmen Sandiego (retrato) |

As ilustrações de cidade (registro 2 dos `.CIT`) têm todas o mesmo
cabeçalho `164, 68, 34` e 5576 bytes descomprimidos.

## O que falta confirmar

- Empacotamento exato dos bits dos glifos da fonte em `DS:0x573`
  (primeiro char `0x20`, último `0x7E`, 95 ponteiros; cada glifo tem
  altura, largura, avanço e linhas de bitmap). A localização e a estrutura
  já estão identificadas; falta fechar a interpretação bit a bit.
- Semântica dos recursos 3003/3004 e das tiras 1005–1012.
- Mapa completo id → tela: o código carrega 3001–3016 em uma tabela
  (`0x10211`) e 101–112 em outra, mas nem todos os usos foram seguidos.
