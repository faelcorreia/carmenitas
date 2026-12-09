# Deluxe 1992 — inventário técnico dos dados e do binário

> Documento de pesquisa, sem assets. Nada aqui contém imagens, amostras de
> áudio, binários ou trechos de texto do jogo; só nomes de arquivo, tamanhos,
> hashes, offsets, contagens, estrutura de formato e endereços de código. Os
> artefatos derivados ficam em `build/` e não são versionados.

Este documento complementa `reference/1992/README.md`. Ele registra o que foi
**provado** na primeira passada de 07/12/2026 e o que continua **inferido** ou
**lacuna**.

## 1. Fonte e método

### 1.1 Arquivos de entrada

Cópia do usuário em `assets/originals/1992/` (16 arquivos de jogo + manifest),
conferida por SHA-256 contra `assets/originals/1992/manifest.json`.

Imagem descompactada usada na análise:

| Item | Valor |
|---|---|
| arquivo | `build/deluxe-1992/CARMEN_UNPACKED.BIN` |
| tamanho | 142.671 bytes (`0x22D4F`) |
| SHA-256 | `b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c` |
| origem | `tools/unpack_carmen_deluxe.py` a partir de `CARMEN.EXE` (142.895 bytes, SHA-256 `9484b8db80135e6a645fabf40f229eee33aa8219ffc37421f1c4c5863ff2d6b4`) |
| packer | stub próprio no fim do arquivo, header privado em módulo `0x21F60`, assinatura `0x4252` |

O descompactador confere a imagem contra o hash documentado. A imagem é
estática, base 0; a tabela de relocação do packer não é aplicada.

### 1.2 Ferramentas e endereçamento

O provider Ghidra do REA não estava disponível nesta máquina (REA espera
Ghidra 12.1.x e o ambiente tem 12.2). O trabalho usou:

1. `objdump -D -b binary -m i8086 -M intel` sobre a imagem flat;
2. Ghidra headless direto:
   `/opt/ghidra/support/analyzeHeadless ... -import build/rea/deluxe_wrapped.exe`
   (wrapper MZ de 512 bytes, sem relocações, imagem no módulo);
3. os artefatos existentes em `build/rea/` (`inspect.json`, `deluxe_snapshot.json`,
   `flight_filtered.json`) para conferir a convenção de endereços.

O Ghidra reconheceu 662 funções e quatro blocos: `CODE_0`
(linear `0x10000..0x1D3E8`), `CODE_1` (linear `0x1D3E8..0x32D4F`), `DATA`
(linear `0x32D4F..0x42D4F`, BSS) e `HEADER` (512 bytes).

Convenção usada neste documento:

- **overlay de jogo**: bytes em `0x0000..0xD3DF` da imagem. É analisado com base
  0; um endereço de imagem `A` aparece no Ghidra como linear `0x10000 + A`
  (`FUN_1000_...`). O segmento de carga real do overlay não foi determinado,
  porque o gerenciador de overlays não foi seguido.
- **runtime C**: bytes em `0xD3E0..0x1D3DF` da imagem, carregados no segmento
  `0xD3E`. Aqui offset de runtime e offset de arquivo coincidem: um endereço
  `O` do segmento `0xD3E` fica no arquivo em `0xD3E0 + O`, que é o mesmo
  `linear` que o Ghidra mostra (p.ex. `0xD3E:0x046E` = linear/arquivo
  `0xD84E`).
- **DGROUP**: os dados inicializados ficam em `0x20CB0..0x22D47` (segmento
  `0x20CB`); o BSS vai além, até `DS:0x33F4`. Um offset `DS:O` de dado
  inicializado está no arquivo em `0x20CB0 + O`.
- **overlays do runtime**: a chamada `call 0x9666` dentro do runtime não foi
  mapeada para um offset de arquivo inequívoco; o runtime pode ser composto por
  mais de um chunk. Isso afeta só o caminho exato da semente (ver §5.3).

### 1.3 Reprodutibilidade

```sh
python3 -I tools/unpack_carmen_deluxe.py \
  --source assets/originals/1992/CARMEN.EXE \
  --out build/deluxe-1992/CARMEN_UNPACKED.BIN

python3 -I tools/decode_1992_dat.py verify \
  assets/originals/1992/AUDIO.DAT assets/originals/1992/CARMEN.DAT \
  assets/originals/1992/COUNTRY.DAT assets/originals/1992/DANGER.DAT \
  assets/originals/1992/DIGISND.DAT assets/originals/1992/ENDS.DAT \
  assets/originals/1992/HENCH.DAT assets/originals/1992/IBM_SND.DAT \
  assets/originals/1992/MIDISND.DAT assets/originals/1992/MT32SND.DAT
```

Saída esperada: 2576/2576 checksums OK (§2.3).

## 2. Container agrupado

### 2.1 Formato

```text
header:
  u32 trailer_offset
  u16 trailer_length

trailer (em trailer_offset, tamanho trailer_length):
  u16 n_groups
  n_groups x { tag[4], u16 group_offset }   # group_offset relativo ao trailer

grupo (em trailer + group_offset):
  u16 count
  count x record de 11 bytes:
    u16 id
    u32 offset        # absoluto no arquivo
    u16 length
    u16 type
    u8  pad

payload:
  bytes[offset : offset+length]
  +1 byte de checksum

checksum:
  (sum(payload) + checksum_byte) & 0xFF == 0xFF
```

Observações provadas:

- `trailer_offset + trailer_length == size` em 10/10 containers.
- O checksum vale em 2576/2576 registros dos 10 containers.
- Todos os payloads começam com **2 bytes de prefixo**; o manifest chama isso
  de `base=2`. A semântica do prefixo varia por grupo (texto, MIDI, shape) e
  não foi fechada. Em `MIDISND`/`MT32SND`, `MThd` começa em `offset+2`.
- O campo `type` observado só assume `0`, `32`, `64` e `96`. Não foi provado se
  é codec, handler ou flag; é registrado cru.
- As tags são bytes ASCII invertidos em relação ao mnemônico: `LLIV` lê-se
  `VILL`, `PAHS` lê-se `SHAP`, `LRTS` lê-se `STRL`, `OFNI` lê-se `INFO`,
  `TNOF` lê-se `FONT`, `SRUC` lê-se `CURS`, `4TXT` lê-se `TXT4`, `DNS` lê-se
  `SND`, `RCS` lê-se `SCR`, `LPHS` lê-se `SHPL`, `LSP` lê-se `PSL`. A inversão
  é observada em todas as tags; o significado dos mnemônicos é inferência
  forte, não prova funcional.

### 2.2 Tamanhos, trailers e grupos

| Arquivo | Tamanho | trailer | tlen | grupos | registros |
|---|---:|---:|---:|---:|---:|
| `AUDIO.DAT` | 159.105 | `0x25F05` | 3.708 | 4 | 334 |
| `CARMEN.DAT` | 1.161.849 | `0x119EE9` | 7.056 | 10 | 634 |
| `COUNTRY.DAT` | 1.973.665 | `0x1E0DC5` | 4.060 | 4 | 366 |
| `DANGER.DAT` | 228.686 | `0x372E7` | 2.663 | 4 | 239 |
| `DIGISND.DAT` | 1.153.217 | `0x1190CF` | 2.034 | 1 | 184 |
| `ENDS.DAT` | 349.196 | `0x546F0` | 3.356 | 4 | 302 |
| `HENCH.DAT` | 377.913 | `0x5B620` | 3.609 | 4 | 325 |
| `IBM_SND.DAT` | 17.970 | `0x4260` | 978 | 1 | 88 |
| `MIDISND.DAT` | 52.617 | `0xCB9B` | 494 | 1 | 44 |
| `MT32SND.DAT` | 12.881 | `0x2FB3` | 670 | 1 | 60 |
| **total** | | | | | **2.576** |

`CONFIG.DAT` (28 bytes) e `SETUP.DAT` (28 bytes) não seguem o container.

### 2.3 Grupos por arquivo

Offset do grupo é relativo ao início do trailer.

| Arquivo | grupo | invertido | n | offset | ids | types | len |
|---|---|---|---:|---:|---|---|---|
| `AUDIO.DAT` | `LSP` | `PSL` | 69 | `0x001A` | 20000..21300 | 0 | 4..14 |
| | `RCS` | `SCR` | 69 | `0x0313` | 20000..21300 | 0 | 80..1.407 |
| | `PAHS` | `SHAP` | 186 | `0x060C` | 20001..21305 | 64 | 18..3.978 |
| | `LPHS` | `SHPL` | 10 | `0x0E0C` | 20000..21300 | 0 | 55 |
| `CARMEN.DAT` | `(zeros)` | — | 2 | `0x003E` | 1..2 | 0 | 161, 2.049 |
| | `RCS` | `SCR` | 22 | `0x0056` | 6000..21150 | 0 | 118..566 |
| | `DNS` | `SND` | 1 | `0x014A` | 65535 | 64 | 21.120 |
| | `SRUC` | `CURS` | 1 | `0x0157` | 1 | 0 | 68 |
| | `TNOF` | `FONT` | 2 | `0x0164` | 1..2 | 0 | 3.599, 5.159 |
| | `PAHS` | `SHAP` | 301 | `0x017C` | 11..21158 | 64 | 18..48.005 |
| | `LPHS` | `SHPL` | 168 | `0x0E6D` | 10..21150 | 0 | 55 ou 57 |
| | `LRTS` | `STRL` | 115 | `0x15A7` | 7010..9900 | 32/64/96 | 7..3.314 |
| | `4TXT` | `TXT4` | 2 | `0x1A9A` | 9500..9501 | 64 | 122, 1.469 |
| | `LLIV` | `VILL` | 20 | `0x1AB2` | 9020..9039 | 0 | 23..39 |
| `COUNTRY.DAT` | `OFNI` | `INFO` | 46 | `0x001A` | 1000..5500 | 0 | 12..104 |
| | `PAHS` | `SHAP` | 46 | `0x0216` | 1007..5507 | 64 | 21.264..53.512 |
| | `LPHS` | `SHPL` | 46 | `0x0412` | 1006..5506 | 0 | 55 |
| | `LRTS` | `STRL` | 228 | `0x060E` | 1000..5405 | 64 | 52..2.487 |
| `DANGER.DAT` | `LSP` | `PSL` | 18 | `0x001A` | 24000..24800 | 0 | 4..14 |
| | `RCS` | `SCR` | 18 | `0x00E2` | 24000..24800 | 0 | 343..2.840 |
| | `PAHS` | `SHAP` | 194 | `0x01AA` | 24001..24816 | 64 | 10..5.765 |
| | `LPHS` | `SHPL` | 9 | `0x0A02` | 24000..24800 | 0 | 55 |
| `DIGISND.DAT` | `DNS` | `SND` | 184 | `0x0008` | 0..19030 | 32/64 | 238..57.768 |
| `ENDS.DAT` | `LSP` | `PSL` | 17 | `0x001A` | 40..19004 | 0 | 2..24 |
| | `RCS` | `SCR` | 17 | `0x00D7` | 40..19004 | 0 | 256..1.593 |
| | `PAHS` | `SHAP` | 257 | `0x0194` | 41..19088 | 64 | 10..23.394 |
| | `LPHS` | `SHPL` | 11 | `0x0CA1` | 40..19000 | 0 | 55 |
| `HENCH.DAT` | `LSP` | `PSL` | 15 | `0x001A` | 22000..23100 | 0 | 2..10 |
| | `RCS` | `SCR` | 15 | `0x00C1` | 22000..23100 | 0 | 408..3.000 |
| | `PAHS` | `SHAP` | 283 | `0x0168` | 22001..23114 | 64 | 18..5.013 |
| | `LPHS` | `SHPL` | 12 | `0x0D93` | 22000..23100 | 0 | 55 |
| `IBM_SND.DAT` | `DNS` | `SND` | 88 | `0x0008` | 0..20042 | 32/64 | 5..1.112 |
| `MIDISND.DAT` | `DNS` | `SND` | 44 | `0x0008` | 100..20042 | 64 | 190..10.252 |
| `MT32SND.DAT` | `DNS` | `SND` | 60 | `0x0008` | 0..18020 | 32/64 | 76..1.164 |

As faixas de `ids` são mínimo/máximo; a ordem do trailer não é ordenada.

## 3. Modelo de dados

### 3.1 `COUNTRY.DAT`: 45 países + ACME HQ

Os ids de país `c00..c07` avançam de 100 em 100 (`c = 10..55`) e cobrem
**46 locais**:

- `c = 10..54`: 45 países jogáveis, id base `c * 100`;
- `c = 55`: nó raiz **ACME HQ** (`5500`), sem bancos de texto `5501..5505`.

Além dos ids por país, o grupo `LRTS` tem três bancos globais `1000/1100/1200`
(§ abaixo).

O grupo `LRTS` (texto) tem 228 registros:

- três bancos globais:
  - `id 1000`: 46 capitais/cidades na ordem dos ids `c = 10..55` (a última é
    `ACME HQ`);
  - `id 1100`: 46 nomes de local na mesma ordem (o último é a cidade do
    ACME HQ);
  - `id 1200`: 45 nomes de país em ordem alfabética (só os países jogáveis).
  O índice `c - 10` de `1000`/`1100` é o local do país `c`.
- Para cada país `c = 10..54`, cinco bancos:
  - `c01`: descrição do país (5 parágrafos);
  - `c02`: pistas de atributo/fuga do suspeito (linhas com um índice 0..4);
  - `c03`: pistas de objeto/fonte (linhas com categoria e item);
  - `c04`: relatos de testemunha/agente;
  - `c05`: lista de tesouros do país.

O papel de `c05` é **provado** pelo código (`FUN_1000_A64A` consulta o banco
`id + 5` para sortear o tesouro); os papéis de `c01..c04` são **inferidos**
pelo conteúdo.

Isso substitui o modelo de 30 cidades do 1986/1990: o **local jogável é o
par país + capital**, e o grafo de viagem tem 45 nós de país mais o nó raiz
ACME HQ.

Os grupos gráficos acompanham os mesmos ids:

- `OFNI` (`INFO`) `c00`: dados de mapa/grafo do país, carregados em
  `FUN_1000_8EF7`;
- `LPHS` (`SHPL`) `c06`: 55 bytes = 7 bytes de cabeçalho + 16 triplas RGB de
  6 bits (paleta do mapa do país);
- `PAHS` (`SHAP`) `c07`: shape grande do mapa do país (21–53 KB).

O layout interno de `OFNI` não foi fechado. Ele é carregado por país em um nó
de 21 bytes (§6.1), mas o parser que transforma os bytes em contagem/lista de
vizinhos não foi isolado; a predição geométrica de adjacência é `[unk]`.

### 3.2 `CARMEN.DAT`: vilões (`LLIV`) e textos (`LRTS`)

`LLIV` (`VILL`) tem 20 registros, ids `9020..9039`. Cada payload tem
**13 bytes de cabeçalho + nome NUL-terminado**:

| offset | campo | observação |
|---:|---|---|
| +0 | byte desconhecido | 0x07..0xEE; função não provada |
| +1 | sexo | 1/2; correlaciona com feminino/masculino nos 20 nomes (inferido) |
| +2..+7 | 6 atributos | valores 1..4; ordem provável cabelo, olhos, hobby, comida, marca, veículo |
| +8..+9 | u16 big-endian | 74..350; provável coordenada X ou largura |
| +10..+11 | u16 big-endian | 201..250; provável coordenada Y ou altura |
| +12 | 0 | constante |
| +13.. | nome | NUL-terminado |

A correlação do primeiro atributo com sexo é 20/20 nos nomes (1 = feminino,
2 = masculino), mas a ordem dos outros seis é **inferida** pela ordem dos
bancos de texto `9001..9006` e pelas frases `8010..8060`; não foi provada por
um caminho de código.

Bancos de texto relevantes em `CARMEN.DAT`/`LRTS` (115 registros, ids
`7010..9900`), sem reproduzir o conteúdo:

- `7xxx`: verbos de UI, nomes de testemunhas, ranks, menu, mensagens de voo;
- `7900..7918`: respostas de testemunha e textos de objetos de pista;
- `8000/8005`: dias da semana e AM/PM;
- `8010..8013`, `8020..8023`, `8030..8033`, `8040..8043`, `8050..8053`,
  `8060..8063`: quatro variantes de frase para cada atributo (cabelo, olhos,
  hobby, comida, marca, veículo);
- `8070`: tabela de frases de pista por atributo;
- `8090/8091`: pronomes;
- `9000..9006`: rótulos de valor (sexo 2; seis atributos 4 cada);
- `9010`, `9400`, `9405`, `9410`, `9420`, `9425`: rótulos de mandado,
  dossiê e lista de nomes;
- `9200..9219`: descrições de veículos/personagens;
- `9600..9629`: profissão/local de testemunha;
- `9900`: diretório telefônico.

A tela de mandado não foi isolada; a estrutura de atributos do suspeito é a
mesma que alimenta as pistas e o mandado, e `FUN_1000_B740`/`B8A2`/`BF2C` usam
esses bytes.

### 3.3 `CARMEN.DAT`: outros grupos

| grupo | n | uso provável |
|---|---:|---|
| `RCS` | 22 | telas/scripts de 344 bytes (maioria) ids 6000..21150; mapa tela→recurso `[unk]` |
| `PAHS` | 301 | shapes de UI/personagens/veículos; ids 11..21158 |
| `LPHS` | 168 | paletas/listas de shape de 55/57 bytes; ids 10..21150 |
| `DNS` | 1 | uma música MIDI (id 65535) |
| `SRUC` | 1 | cursor de 68 bytes |
| `TNOF` | 2 | duas fontes |
| `4TXT` | 2 | dois blocos de texto (ids 9500/9501; codificação não decodificada) |
| `(zeros)` | 2 | ids 1/2; 161 e 2.049 bytes; função `[unk]` |

### 3.4 `ENDS`, `HENCH`, `DANGER`, `AUDIO`

Os quatro usam o mesmo par `LSP/RCS/PAHS/LPHS` (paleta, tela, shapes, lista de
shapes), com ids por cena:

| arquivo | registros LSP/RCS | ids | leitura |
|---|---:|---|---|
| `ENDS.DAT` | 17 | 40..19004 | 17 desfechos/ranks; seleção `[unk]` |
| `HENCH.DAT` | 15 | 22000..23100 | 15 capangas; animações de perseguição |
| `DANGER.DAT` | 18 | 24000..24800 | 18 cenas de perigo |
| `AUDIO.DAT` | 69 | 20000..21300 | 69 pistas de áudio animadas |

`HENCH` tem 15 registros contra 20 vilões em `LLIV`: nem todo vilão tem
capanga próprio. A relação exata (qual id de `LLIV` usa qual cena) é `[unk]`.

### 3.5 Áudio

`DIGISND.DAT` (184 chunks), `IBM_SND.DAT` (88), `MIDISND.DAT` (44) e
`MT32SND.DAT` (60) já são decodificados por `tools/carmen_audio_1992.py` e
`godot/assets/generated/audio-1992`. Este documento não altera esse trabalho;
só registra que o container e os checksums dos quatro arquivos conferem.

## 4. Mapa de segmentos e função de RNG

### 4.1 RNG de 32 bits

Função: **runtime `0xD3E:0x046E`**, linear/arquivo `0xD84E`. Estado em
`DS:0x214C` (low) e `DS:0x214E` (high), no BSS do DGROUP.

Sequência provada:

```asm
; 0xD877
mov  ax, 0x43FD
mov  dx, 0x0003
push dx
push ax
push WORD PTR ds:0x214E
push WORD PTR ds:0x214C
call 0x96FE              ; multiplicação 32x32 -> 32
add  ax, 0x9EC3
adc  dx, 0x0026
mov  ds:0x214C, ax
mov  ds:0x214E, dx

; retorno: word alto % (n+1)
mov  ax, [bp+6]
inc  ax
cwd
push dx
push ax
mov  ax, ds:0x214E
sub  dx, dx
push dx
push ax
call 0x9730              ; divisão 32/32
```

Equivalente:

```text
state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
rand(n) = high16(state) % (n + 1)
```

Isso confirma a **mesma família LCG32 do 1990** (`0x343FD`/`0x269EC3`), agora
com a sequência de instruções e o retorno provados. O `rand(0)` é usado em
pontos de controle (avança o estado e devolve 0).

### 4.2 Semente, save e restore

- Primeira chamada: `DS:0x14EA == 0`; a função chama `0xD3E:0x9666` com um
  ponteiro para o estado; depois marca `DS:0x14EA = 1`.
- O alvo `0x9666` é um offset do **runtime**; o corpo não foi localizado de
  forma inequívoca no arquivo porque o runtime é composto por mais de um
  chunk/overlay. Portanto o caminho exato até o BIOS é **inferência forte**,
  não prova.
- O wrapper de biostime em **linear/arquivo `0x19666`** (runtime offset
  `0xC286`; `INT 1A` em `0x19670`/`0x1968E`) é o candidato natural para a
  semente: `AH=0` lê o tick count para um par `dx:cx`; `AH=1` grava. Há outras
  instruções `INT 1A` no runtime (`0x1C12C`, `0x1D334`, ...), mas nenhuma foi
  ligada à semente.
- Restore de save: em `0x3623`, o código chama `rand(0)` (garante a semente),
  lê um seed salvo via runtime `0xBD4E`/`0xC31E` e escreve `0x214C/0x214E`.
- Restore alternativo: em `0x42DF`, copia `DS:0x210C/0x210E` para o estado.
- Save: `FUN_1000_9047` (imagem `0x9047`, linear `0x19047`) copia o estado
  para `DS:0x210C/0x210E` antes de reconstruir o grafo.
- O jogo inicializa `DS:0x2100 = rand(3)+7` e `DS:0x20FE = rand(4)` logo depois
  de carregar os vilões (`FUN_1000_004E`/`0293`).

### 4.3 Chamadas ao RNG

Há 51 chamadas far `0xD3E:0x046E` no overlay, concentradas em:

- `FUN_1000_0293` (imagem `0x0293`): duas chamadas de inicialização;
- `FUN_1000_35E5` (imagem `0x35E5`): loop de caso;
- `FUN_1000_3709`, `3782`, `78AA`, `8A28`, `90A8`;
- `FUN_1000_99F3`, `A186`, `A53C`, `A5BD`, `A64A`, `A882`;
- `FUN_1000_B09C`, `B8A2`, `B9CB`, `BCA8`, `BE73`, `BF2C`.

A lista completa com os 51 endereços está no inventário gerado em
`build/1992/inventory.json` (ignorado).

## 5. Lógica de caso: funções e estado

### 5.1 Grafo de viagem (45 países + raiz)

`FUN_1000_8EF7` (imagem `0x8EF7`, linear `0x18EF7`) constrói o grafo:

- aloca um nó raiz de 21 bytes em `DS:0x33D2`; `node+2 = 5500` (ACME HQ);
- aloca 45 nós de 21 bytes em lista circular; `DS:0x33C6` é a cabeça;
  `node+2 = 1000, 1100, ..., 5400`;
- para cada nó, carrega o `OFNI` do país com
  `func_0x0000fc44(id, 'OF', 'NI')` e guarda o ponteiro em `node+0x11/+0x13`;
- `node+0` = próximo; `node+4` = contagem (inclui a raiz); `node+5` = raiz;
  `node+7, +9, ...` = vizinhos reais (até 6).

`FUN_1000_99F3` (imagem `0x99F3`) escolhe o local:

- se o nó atual é a raiz (`DS:0x33D2`), sorteia `rand(0x2C)+1` e caminha a
  lista `DS:0x33C6` (1..45); é a escolha do **país inicial**;
- senão, sorteia `rand(count-2)` e lê `node + 7 + 2*i`; como `count` inclui a
  raiz, há `count-1` vizinhos reais e `rand(count-2)` cobre 0..count-2; é a
  escolha do **próximo país vizinho**;
- grava o nó em `DS:0x245E`, `DS:0x235A` e `DS:0x2154`.

`FUN_1000_99C0` (imagem `0x99C0`) chama `9047` para reiniciar/construir as
arestas, aponta o nó atual para a raiz e chama `99F3` para escolher o primeiro
país. `FUN_1000_9047` (imagem `0x9047`) zera a contagem para 1, aponta o
vizinho `+5` para a raiz e guarda o estado do RNG em `DS:0x210C/0x210E`.
`FUN_1000_90DC`/`908F` adicionam arestas: sorteiam um nó com `rand(0x2B)` e
testam a adjacência com `FUN_1000_91D1` (imagem `0x91D1`), até o limite de 6
vizinhos. `91D1` é um alcance recursivo de até 3 arestas, provado na
decompilação. A aresta ainda passa por `FUN_1000_93CA`, que lê o `OFNI` do
país (`+0x2108*4`, retângulo de ±3) e depende do layout não decodificado. Por
isso a topologia final do grafo ainda não é reproduzível: a lacuna agora é o
**layout de `OFNI`**, não o `91D1`.

### 5.2 Suspeito, tesouro e caso

| função | imagem | o que faz | confiança |
|---|---:|---|---|
| `FUN_1000_99C0` | `0x99C0` | inicializa o caso: `0x2108 = a53c(0,3,4)`, reconstrói o grafo (`9047`), aponta o atual para a raiz e chama `99F3` | provado |
| `FUN_1000_A53C` | `0xA53C` | seletor sem repetição: `a53c(flags,n,slot)` devolve 0..n-1, marca o bit em `DS:0x212B+2*slot` e reinicia o slot quando os `n` bits acabam | provado |
| `FUN_1000_A882` | `0xA882` | escolhe suspeito entre 20; usa flags `DS:0x2110`; `rand(0x12)+1` (1..19); com `(DS:0x33EE & 0xF) == 6`, `DS:0x33EF < DS:0x0264` sorteia 0..19 (Carmen pode sair) e `>=` força Carmen; as 20 flags esgotadas zeram os flags; grava `DS:0x20FC = índice+1` | provado |
| `FUN_1000_B740` | `0xB740` | carrega o registro do vilão (`DS:0x287E + 2*índice`) e valida atributos do mandado; usa `DS:0x20F8`, `DS:0x20F6` | provado (estrutura), semântica fina `[unk]` |
| `FUN_1000_A64A` | `0xA64A` | monta o estado do caso: `0x2104 = (rand(3)+7+0x2100)%0x18`, `0x2102 = (carry+0x20FE+6)%7`, `0x2106 = rand(3)+0x97`, `0x20F0 = rand(count(texto c05)-1)`, `0x20F8 = (0x33EE & 0xF)+3`, chama `A882`/`BCA8` | provado no cálculo; semântica de `0x2102/0x2104/0x2106` `[unk]` |
| `FUN_1000_BCA8` | `0xBCA8` | número do caso: `rand(9999)` + `rand(0x19)`, formata em `DS:0x2137` | provado |
| `FUN_1000_A186` | `0xA186` | gera as **3 localizações de pista** (pares x,y em `0x16E/0x174`, sem repetição) e sorteia índices de texto (`0x184`, `0x188`, `0x17C`, `0x180`, `0x182/0x17E`, `0x186`) com retry por largura/duplicata | provado no controle; tabelas `[unk]` |
| `FUN_1000_BE73` | `0xBE73` | escolhe um item de uma tabela de pista, evitando repetição | provado |
| `FUN_1000_BF2C` | `0xBF2C` | apresenta a pista; usa os atributos `suspeito+1..+7` e as tabelas `0x127E..0x1320` | provado no acesso; mapeamento de tabelas `[unk]` |
| `FUN_1000_B9CB` | `0xB9CB` | despacha pista por tipo (0/1/2/3) e chama `B8A2`/`B09C`/`3EE2` | provado no despacho |
| `FUN_1000_B2BE` | `0xB2BE` | monta o texto de testemunha; usa `0x235A`, `0x2FB4`, atributos do suspeito | provado no acesso |

Tesouro: `DS:0x20F0` é o índice (0-based) no banco `c05` do país atual; a
fórmula em `A64A` usa `node+2` (id do país) + 5. É o achado mais direto do
modelo de caso.

### 5.3 Viagem e relógio

`FUN_1000_9A6A` (imagem `0x9A6A`, já analisada pelo REA) é a condição de
`flight`:

- `dx = p1.x - p2.x`, `dy = p1.y - p2.y`;
- distância = `dx*dx + dy*dy` (32 bits, euclidiana), não Manhattan;
- limites inferior/superior em `[DS:0x1F98]`/`[DS:0x1F9A]`, words
  `ES:[BX+0x3C/0x3E]` e `0x48/0x4A`, com `BX = [DS:0x2108]*4`;
- `DS:0x2108` é escolhido em `FUN_1000_99C0` por `a53c(0,3,4)` (0..2, sem
  repetição); é o índice da tabela de limiares, mas a semântica
  (variante/dificuldade) é `[unk]`;
- resultado `local = 0/1/2`; cue `local + 0x1E` (30/31/32).

O que **não** foi fechado: quais pontos o chamador passa e onde o custo em
horas/relógio é debitado. O 1992 tem textos de dia/AM-PM (`8000`/`8005`) e um
contador de turnos, mas a variável do relógio não foi provada. **Lacuna.**

### 5.4 Mandado e desfecho

- O mandado usa os sete atributos do `LLIV` (`+1..+7`); os rótulos estão nos
  bancos `9010`/`9400`/`9000..9006`. A rotina que desenha a tela do mandado
  não foi isolada; `B740`/`B8A2`/`BF2C` provam o acesso aos atributos, não a
  geometria da tela. **Lacuna parcial.**
- Os desfechos estão em `ENDS.DAT` (17 registros). O arquivo é aberto no
  startup, mas a seleção do desfecho (sucesso/promoção/Carmen/falha) e o
  mapeamento id→texto/tela não foram seguidos. **Lacuna.**

## 6. UI e telas

- Não há BMPs externos como no 1990: a arte está nos grupos `RCS` (telas),
  `PAHS` (shapes) e `LPHS` (paletas) de `CARMEN`/`COUNTRY`/`ENDS`/`HENCH`/
  `DANGER`/`AUDIO`.
- `CARMEN.DAT` tem 22 `RCS`, 301 `PAHS`, 168 `LPHS`, 2 fontes e 1 cursor.
- O mapa tela→recurso não foi decodificado. A resolução 320×200 é a da família
  1986/1990, mas não foi provada para o 1992; os u16 de `LLIV` e as coordenadas
  de `OFNI` sugerem um mapa virtual maior (até ~350×250), possivelmente
  escalado. **Lacuna.**
- O formato dos shapes (`PAHS`) não foi decodificado: o payload começa com um
  cabeçalho de 6 bytes e o campo `type=64`; a codificação (RLE/vetor) é
  `[unk]`. Sem isso, as telas não podem ser renderizadas com fidelidade.

## 7. O que está provado, inferido e em falta

### Provado

- Container agrupado, header/trailer, 11-byte records, checksums 2576/2576.
- 10 containers, grupos, contagens, ids e tamanhos da §2.
- `COUNTRY.DAT`: 45 países + ACME HQ; três bancos globais (capitais, nomes
  por id e nomes alfabéticos); bancos `c01..c05` por país; ids
  `c*100 + banco`.
- `CARMEN.DAT`/`LLIV`: 20 registros; cabeçalho de 13 bytes + nome; sete bytes
  1..4; o primeiro correlaciona com sexo 1/2.
- RNG LCG32 `0x343FD`/`0x269EC3`, estado `DS:0x214C/0x214E`, retorno
  `high16 % (n+1)`; save/restore do estado.
- Grafo: 45 nós + raiz, estrutura de 21 bytes, escolha inicial/por vizinho.
- Suspeito: 20, flags, Carmen na dificuldade 6 (sorteio 0..19 ou forçada pelo limite `DS:0x0264`).
- Seletor sem repetição `a53c` (0..n-1 com bitmask por slot).
- Tesouro: índice no banco `c05` do país atual.
- Pistas: 3 localizações e índices de texto com retry.
- Voo: distância euclidiana e 3 buckets.

### Inferido

- Tags invertidas como mnemônicos (`LLIV` = `VILL` etc.).
- Ordem dos seis atributos do `LLIV` (cabelo, olhos, hobby, comida, marca,
  veículo) pela ordem dos bancos `9001..9006`.
- Semente do RNG via `INT 1A` (wrapper provado; caminho até ele não).
- `LPHS` = paleta de 16 cores (7 bytes de header + 48 de RGB 6 bits) pela
  estrutura dos bytes.
- `OFNI` = dados de mapa/grafo do país (carregado no nó; layout não decodificado).

### Lacunas

- Layout de `OFNI` (coordenadas, bitmask de visibilidade e o teste `93CA`).
- Custo em horas/relógio e variável do relógio.
- Semântica de `type` (0/32/64/96) e do prefixo de 2 bytes.
- Decodificação de `PAHS` (shapes), `RCS` (telas) e `4TXT`.
- Mapa tela→recurso e geometria do mandado/desfecho.
- Seleção de `ENDS`/`HENCH`/`DANGER`/`AUDIO` por evento.
- Byte `+0` e os dois u16 de `LLIV`.
- Grupo de tag zerada de `CARMEN.DAT`.
- Semente exata do RNG (overlay do runtime).
- Topologia final do grafo em um caso real (precisa do layout de `OFNI` ou de
  um dump do DOSBox).

## 8. Comandos de análise

```sh
# inventário de grupos/registros (sem payload)
python3 -I tools/decode_1992_dat.py list assets/originals/1992/COUNTRY.DAT

# JSON de grupos/ids/tamanhos/tipos
python3 -I tools/decode_1992_dat.py list --json \
  assets/originals/1992/CARMEN.DAT

# checksums
python3 -I tools/decode_1992_dat.py verify \
  assets/originals/1992/COUNTRY.DAT

# desmontagem pontual do RNG
objdump -D -b binary -m i8086 -M intel \
  --start-address=0xD84E --stop-address=0xD8B8 \
  build/deluxe-1992/CARMEN_UNPACKED.BIN

# Ghidra headless (reproduz o projeto de análise)
/opt/ghidra/support/analyzeHeadless /tmp/ghidraproj deluxe \
  -import build/rea/deluxe_wrapped.exe -overwrite
```

## 9. Validação desta passada

- `tools/decode_1992_dat.py verify`: 2576/2576 checksums OK nos 10 containers.
- `tests/test_decode_1992_dat.py`: 11 testes sintéticos + integração opcional,
  todos OK.
- Hash da imagem descompactada confere com o documentado no descompactador.
- Nenhum asset, binário ou captura foi adicionado ao git.
