# Modo 4 (LZSS em colunas) — layout fechado

> Documento interno de pesquisa. Não publicar nem redistribuir com assets do
> jogo. Contém offsets, algoritmos e estrutura de formato; não contém imagens
> nem textos do original.

Complementa `reference/1990/README.md` §3. Este arquivo existe para não
conflitar com a edição principal; a seção "O que mesclar no README" no fim
traz o texto sugerido.

## Resultado

As 11 ilustrações de cidade com flags `0xB400` decodificam para o raster
packed 4 bpp normal, sem listras, e ficam reconhecíveis:

| id | cidade | assunto visível |
|---|---|---|
| 101 | Baghdad | cúpula e minarete de mesquita |
| 102 | Bamako | mesquita de terra (estilo Djenné) |
| 105 | Buenos Aires | gaúcho a cavalo |
| 110 | Kigali | colinas e casas |
| 114 | Montreal | basílica de Notre-Dame |
| 116 | Moscow | catedral de São Basílio |
| 118 | New York | Estátua da Liberdade |
| 120 | Paris | Torre Eiffel |
| 121 | Peking | Grande Muralha |
| 124 | Rio de Janeiro | Cristo Redentor |
| 125 | Rome | Coliseu |

Total: 30/30 ilustrações (19 de modo 3 + 11 de modo 4), todas 149×138,
4 bpp, stride 69, 10.281 bytes.

## Causa raiz

O layout **já estava implementado** em `lzss_decode(strided=True)` e bate
exatamente com a função original. O que faltava era:

1. `decode_image` recusava o modo 4 com `FormatError`, então
   `extract_cities` gravava `graphic_error` e as cidades nunca entravam no
   JSON;
2. as tentativas visuais anteriores aplicaram um transpose ingênuo sobre a
   saída linear (ou transposição de pixels), que não é o que o binário faz e
   produz as listras.

Não há deinterleave, planar nem interleave extra. O buffer de saída do codec
já é o raster packed 4 bpp final. As funções de pós-processamento não mudam
o layout (ver abaixo).

## Evidência no código original

Coordenadas de módulo (base 0 do
`assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin`). O "segmento" das
chamadas far é `0xE4:0x....` porque `0xE4 * 16 = 0xE40`; por exemplo
`0xE4:0x79E1` = `0x8821`.

### 1. O header é mutado: flags vira stride

`FUN_0000_7B58` (0x7B58):

- `les bx,[bp+0x8]` lê o header `{u16 height, u16 width, u16 flags}`;
- chama `FUN_0000_7D98` com o header e grava o retorno de volta em
  `header+4`:

  ```asm
  7b97: push es
  7b98: push word ptr [bp+0x8]
  7b9b: push cs
  7b9c: call 0x7d98
  7b9f: les bx,[bp+0x8]
  7ba2: mov word ptr es:[bx+4],ax   ; header[2] = stride
  ```

- `FUN_0000_7D98` (0x7D98) devolve
  `ceil(width * (((flags >> 12) & 7) + 1) / 8)`; para a cidade é 69;
- depois monta a chamada do codec (`0x7C2C`–`0x7C4B`):

  ```asm
  7c2f: mov si,[bx]        ; si = flags originais (para o modo)
  7c37: push [bp+0xa]      ; segmento do header/fonte
  7c3a: push [bp+0x8]      ; offset do header/fonte
  7c3d: push [bp-0x12]     ; length = stride*height + 6
  7c40: mov ax,si
  7c42: shr ax,8
  7c46: and ax,0xf         ; mode = (flags >> 8) & 0xf
  7c49: push ax
  7c4b: call 0x75f8
  ```

Consequência: o segundo argumento que chega a `FUN_0000_8821` é o **stride
(69)**, não as flags `0xB400`. Isso explica a confusão da decompilação, que
mostra `param_2` como "flags".

### 2. `FUN_0000_8821` escreve em colunas

Prologue e loop (`0x8854`–`0x889A`):

```asm
8854: mov cx,word ptr [bp+0x6]   ; cx = height (149)
8859: lds si,dword ptr [bp+0xc]  ; si = fonte (stream comprimido)
885c: les di,dword ptr [bp+0x10] ; di = destino (pixels)
8862: mov ax,word ptr [bp+0xa]   ; ax = total (10281)
8865: dec ax
8866: mov word ptr [bp-0x6],ax   ; [bp-6] = total - 1
...
887c: lodsb                      ; literal
887d: mov es:[di],al
8880: add di,word ptr [bp+0x8]   ; di += stride
8883: dec cx
8884: jne 0x888c
8886: sub di,word ptr [bp-0x6]   ; fim da coluna: di -= total - 1
8889: mov cx,word ptr [bp+0x6]   ; recarrega height
```

O caminho de match (`0x88D2`–`0x88DE`) repete exatamente os mesmos três
passos (`es:[di]`, `di += stride`, wrap `di -= total-1`). O ring de 0x400
fica em `SS`, começa em `0x3BE` e é escrito em ordem de stream, independente
do destino.

Logo, para o byte `n = coluna*height + linha` do stream, o destino é
`linha*stride + coluna`. O stream é uma sequência de `stride` colunas de
`height` bytes; o raster final é `reshape(stream, (stride, height)).T` no
plano de bytes. É exatamente a implementação de `lzss_decode` com
`strided=True`:

```python
buffer[position] = value
position += stride
column += 1
if column == height:
    position -= out_len - 1   # out_len == total
    column = 0
```

### 3. Nada depois muda o layout

`FUN_0000_7B58` pós-processa quando `flags & 0x7000 == 0x3000` (bpp 4; vale
para modo 3 e 4):

- `ds:0x2ACD == 3` → `FUN_0000_8400` (`0xE4:0x75C0`): expansão 4 bpp → 4
  planos VGA (para o driver EGA);
- `ds:0x2ACD == 4` → `FUN_0000_84F3` (`0xE4:0x76B3`): só remapeia cada byte
  por uma tabela de 256 cores, alternando duas tabelas por linha. Não move
  pixel;
- `ds:0x2ACD == 5` → `FUN_0000_85AA` via `FUN_0000_7E9E` (outro driver).

Ou seja, no caminho VGA o buffer decodificado é o raster packed final; a
expansão planar de `FUN_0000_8400` é etapa de desenho, não de formato.

## Mudança em Python

`tools/decode_1990.py`:

- `decode_image` não tem mais o gate `allow_mode4`; modo 4 chama
  `lzss_decode(data, total, strided=True, height=height, stride=stride)`;
- o modo 3 continua `lzss_decode(data, total)` (linear), intocado;
- `self_test` agora exige as 30 ilustrações e reporta os modos.

`tests/test_decode_1990.py`:

- `test_mode3_stays_linear` fixa o comportamento linear;
- `test_mode4_writes_columns` usa um caso sintético (2×8, stride 4) e exige
  `1,3,5,7,2,4,6,8`;
- o teste de integração exige 30 gráficos, 11 de modo 4, sem
  `graphic_error`, com `len(pixels) == 2*stride*height`.

Validação executada:

```sh
python3 -I tests/test_decode_1990.py
python3 -I tools/decode_1990.py --self-test \
    --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin
```

Resultado: 10 testes OK; `cities=30 graphics_ok=30 modes={3: 19, 4: 11}`.

Artefatos de prova visual (ignorados): `build/1990/mode4/`
(`contact_mode4.png`, `contact_all.png` e os 11 PNGs `NNN_cidade.png`).

## O que mesclar no README principal

Substituir o parágrafo **Status** de `reference/1990/README.md` §3 por algo
equivalente a:

> **Status:** modos 3 e 4 fechados. São 19 cidades de flags `0xB300`
> (LZSS linear) e 11 de flags `0xB400` (LZSS com stride 69):
> 101 Baghdad, 102 Bamako, 105 Buenos Aires, 110 Kigali, 114 Montreal,
> 116 Moscow, 118 New York, 120 Paris, 121 Peking, 124 Rio de Janeiro e
> 125 Rome. As 30 decodificam para 149×138, 4 bpp, sem listras.
>
> O modo 4 não é um transpose de pixels: `FUN_0000_7B58` grava o stride
> calculado por `FUN_0000_7D98` por cima do campo `flags` do header antes de
> chamar o codec; `FUN_0000_8821` então escreve `destino[linha*stride +
> coluna]` (avança `di += stride`, e a cada `height` bytes faz
> `di -= total - 1`). O stream é `stride` colunas de `height` bytes; o
> raster final é `reshape(stream, (stride, height)).T`. Não há
> deinterleave/planar adicional: `FUN_0000_84F3` só remapeia a paleta e
> `FUN_0000_8400` é a expansão planar de desenho no driver EGA.

Também vale remover a ressalva "Não implementar o modo 4 no port antes de
fechar isso" e a menção a 12 cidades `0xB400` (são 11; o total é 30).
