# Telas de 1986 — coordenadas e proveniência (F10a)

**Referência interna do projeto, sem assets.** Este arquivo é documentação
versionada; as capturas que ele cita ficam em `assets/extracted/1986/captures/`
(ignoradas pelo git). Nenhum texto, imagem ou binário do original é versionado;
não redistribua os arquivos extraídos.

**Escopo:** geometria exata das telas de título, sign-on, atribuição e cidade
do original de 1986, para uso das fatias F10b/F10c. Não aplica geometria, não
altera fluxo, regras, áudio ou saves, e não toca em `godot/`.

**Capturas canônicas:** `assets/extracted/1986/captures/` (ver `manifest.json`).
Medições feitas sobre os PNGs nativos do DOSBox, framebuffer 320×200, paleta CGA
de 4 cores:

| cor | RGB |
| --- | --- |
| preto | (0, 0, 0) |
| branco | (170, 170, 170) |
| ciano | (0, 170, 170) |
| magenta | (170, 0, 170) |

## Convenções

- Coordenadas em pixels do framebuffer 320×200, origem no canto superior
  esquerdo, `x` para a direita, `y` para baixo.
- Intervalos são inclusivos: `(x0,y0)-(x1,y1)` inclui as duas pontas.
- "Tinta" = pixels não-pretos (texto branco) ou pretos sobre caixa branca,
  conforme indicado.
- "Origem da linha" = `y` em que o renderizador começa a linha. Nesta fonte
  todo glifo tem tinta na linha 0 do glifo quando é caixa-alta, dígito,
  ascendente ou ponto de `i`; todas as linhas medidas contêm ao menos um
  desses glifos, então o topo da tinta da linha coincide com a origem
  (verificado contra `program.json`: `H`, `M`, `T`, `D`, `N` etc. têm
  `first_ink_row = 0`).

Legenda de proveniência por linha:

- `[cap]` — medido diretamente na captura canônica.
- `[dec]` — derivado da descompilação em `assets/extracted/1986/ghidra-named/` /
  `assets/extracted/1986/carmen-dos-decompiled/`.
- `[med]` — medição mais simulação com as métricas de fonte extraídas
  (`godot/assets/generated/data/program.json`).
- `[unk]` — não comprovado; ver a seção final.

## Como reproduzir

Comando exato (da raiz do repositório):

```
python3 tools/capture_dosbox_1986.py --runs 2
```

O script sobe o próprio Xvfb (`:97`, 640×400×24), roda o DOSBox 0.74-3 com a
configuração abaixo, injeta as teclas via XTEST (sem `xdotool`) e salva
capturas nativas do DOSBox (`Ctrl+F5`). `--runs 2` repete o fluxo inteiro em
duas instâncias novas e compara SHA-256; `--keep-native` preserva o diretório
temporário de diagnóstico.

Configuração do DOSBox usada:

```
[sdl]
fullscreen=false
windowresolution=original
output=surface
autolock=false
waitonerror=false
[dosbox]
machine=cga
captures=<diretório temporário>/native
memsize=16
[render]
frameskip=0
aspect=false
scaler=none
[cpu]
core=normal
cycles=fixed 1000
[mixer]
nosound=true
[autoexec]
mount c <raiz do repositório>/assets/originals/1986
c:
CARMEN.EXE
```

Sequência determinística de entradas (a mesma registrada em
`manifest.json`):

1. aguardar a tela de título/creditos ficar estável (nenhuma tecla);
2. `Espaço` → sign-on;
3. digitar o nome (`T`, `E`, `S`, `T`; o jogo ecoa `test`);
4. `Enter` → confirmação do nome;
5. `Enter` → primeira página do FLASH;
6. `Espaço` até a tela de cidade (3 pressões no run documentado);
7. `Enter` → sobreposição de conexões;
8. `Enter` → fecha conexões;
9. `Seta para baixo` → seleciona "Depart by plane";
10. `Enter` → mapa de viagem;
11. `Seta para baixo` ×3 → 4º destino;
12. `Enter` → cidade de destino.

Versões das ferramentas (idênticas às do `manifest.json`):

| ferramenta | versão |
| --- | --- |
| DOSBox | 0.74-3 (pacote `dosbox 0.74.3-4`) |
| Xvfb | `xorg-server-xvfb 21.1.24-1` |
| ImageMagick | 7.1.2-32 (pacote `imagemagick 7.1.2.32-1`) |
| Python | 3.14.7 |
| Pillow | 12.3.0 |
| numpy | 2.5.3 |
| libX11 / libXtst | `libX11.so.6` / `libXtst.so.6` |

SHA-256 do run de validação (duas execuções completas, 8/8 idênticos):

| arquivo | SHA-256 |
| --- | --- |
| `title.png` | `031c7138b496e8bb9901bbdc556a853636324368ea6c449424c445377dadbe4a` |
| `signon.png` | `2e4179dddaba9d49a27f67d5f302c5705f0f794b9c761fdb6a98bcdfe9f5bb15` |
| `signon_typed.png` | `a02df7ff44e4aa2d0ab47b15606d42ae908965b11f9254c304c000ab17d6d143` |
| `signon_identified.png` | `ebe24079424bdbbd7b02325fcc4ceb1d689549a4fc767660ceaaca38685d5cfa` |
| `assignment.png` | `52f6d110394de71358c4c3e1382d54de26918697d892aeb94483f366ba16a152` |
| `city.png` | `81508601da8a75829fd1fd02e94c7e0f69c8afce0428e3f6b985e15c10505b7f` |
| `city_connections.png` | `b6ebef58e85a908c0f8a463527bf0cab59e1d3281bfaea860673a500ff837204` |
| `city_destination4.png` | `0b79adfd3e4b524e2f8b92d836f4bcc5f7a0dd7f15c641048f8242b4c0f45fef` |

Determinismo: as duas execuções produziram os mesmos 8 hashes. A ressalva é a
mesma do `manifest.json`: o caso inicial e o grafo de viagem dependem do RNG
semeado pela leitura do contador PIT na inicialização. No ambiente documentado
(mesmo DOSBox, `cycles=fixed 1000`, mesma sequência) a reprodução é estável;
em outro host/compilação o caso pode mudar e as telas dependentes de RNG
(cidade, conexões, destino) podem diferir. A geometria dos painéis não depende
do caso.

O antigo `assets/extracted/1986/captures/carmen_000.png` (proveniência desconhecida) foi
removido; as capturas acima o substituem.

---

## 1. Chrome compartilhado (sign-on, atribuição, cidade)

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| caixa externa não-preta da tela | `(16,0)-(303,199)` | `[cap]` (`city.png`, `signon.png`) |
| borda externa branca, superior | linhas `y=0..3`, `x=16..303` | `[cap]` |
| borda externa branca, inferior | linhas `y=196..199`, `x=16..303` | `[cap]` |
| borda externa branca, esquerda | colunas `x=16..19`, `y=0..199` | `[cap]` |
| borda externa branca, direita | colunas `x=300..303`, `y=0..199` | `[cap]` |
| cantos arredondados externos | raio ≈ 4 px (arcos em `y=4..7`) | `[cap]`; raio exato `[unk]` |
| divisor vertical central | colunas `x=156..159`, altura `y=0..199` | `[cap]` |
| divisor horizontal do cabeçalho esquerdo | linhas `y=28..31`, `x=16..159` | `[cap]` |
| divisor horizontal do painel direito | linhas `y=146..149`, `x=156..303` | `[cap]` |
| painel P1 (cabeçalho esquerdo), externo | `(16,0)-(159,31)` | `[cap]` |
| painel P2 (corpo esquerdo), externo | `(16,28)-(159,199)` | `[cap]` |
| painel P3 (direita superior), externo | `(156,0)-(303,149)` | `[cap]` |
| painel P4 (direita inferior), externo | `(156,146)-(303,199)` | `[cap]` |
| interior P1 (dentro da borda de 4 px) | `(20,4)-(155,27)` | `[cap]` |
| interior P2 | `(20,32)-(155,195)` | `[cap]` |
| interior P3 | `(160,4)-(299,145)` | `[cap]` |
| interior P4 | `(160,150)-(299,195)` | `[cap]` |

Evidência de captura: `city.png` linha 1 branca em `x=16..303`; linha 198
idem; coluna 17 branca em `y=0..199`; coluna 301 idem; coluna 157 branca em
`y=0..199`; linha 29 branca em `x=16..159`; linha 147 branca em `x=156..303`.

## 2. Tela de título (`title.png`)

Sem painéis/bordas. Fundo preto.

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| caixa não-preta total | `(22,0)-(298,199)` | `[cap]` |
| logo: caixa não-preta | `(24,0)-(294,59)` | `[cap]` |
| logo: componente branco | `(24,0)-(287,30)` | `[cap]` |
| logo: componente magenta | `(28,18)-(294,57)` | `[cap]` |
| logo: topo | toca `y=0`; topo pretendido fora da tela | `[cap]`; altura real `[unk]` |
| créditos, linha 1 (`by`) | tinta `(120,60)-(132,68)`, largura 13 | `[cap]` |
| créditos, linha 2 | tinta `(120,70)-(190,78)`, largura 71 | `[cap]` |
| créditos, linha 3 | tinta `(120,80)-(207,86)`, largura 88 | `[cap]` |
| créditos, linha 4 | tinta `(120,90)-(197,96)`, largura 78 | `[cap]` |
| créditos, linha 5 | tinta `(120,100)-(210,108)`, largura 91 | `[cap]` |
| créditos: alinhamento/origem | esquerda em `x=120`; origens `y=60,70,80,90,100` (passo 10) | `[cap]` |
| copyright | tinta `(30,120)-(288,128)`, largura 259 | `[cap]` |
| copyright: centro | centro da tinta em `x=159`; o desenho centraliza por avanço, provável `x=160` | `[cap]`; centro por avanço `[unk]` ±1 |
| globo: caixa não-preta | `(22,148)-(298,199)` | `[cap]` |
| globo: ápice | linha `y=148`, `x=143..178` | `[cap]` |
| globo: componente magenta | `(28,148)-(298,199)` | `[cap]` |
| globo: componente ciano | `(22,148)-(297,199)` | `[cap]` |
| globo: base | cortada em `y=199` | `[cap]`; altura real `[unk]` |

O logo e o globo são cortados pela borda do framebuffer; a captura não contém
overscan, então a extensão pretendida não é recuperável.

### 2.1 Teclas e toques no título (F23)

Provas: captura DOSBox do original (`build/f23/probe_title_keys.py`, uma
instância nova por tecla; reusa `tools/capture_dosbox_1986.py`; saídas em
`build/f23/shots/title_<tecla>.png`) comparada com `assets/extracted/1986/captures/signon.png`;
e REA 6.7.0 sobre `build/rea/1986_wrapped.exe` com `build/rea/1986_snapshot.json`.
Endereços REA = endereço do `assets/extracted/1986/ghidra-named` + `0x10000` (ex.:
`poll_keyboard` `0x127ee` no named = `0x227ee` no REA).

| Tecla / toque | Efeito no original | Prova |
| --- | --- | --- |
| `space` | sign-on | [cap]: 0 px contra `signon.png` |
| `Return` | sign-on | [cap]: 0 px contra `signon.png` |
| `Escape` | sign-on | [cap]: 0 px contra `signon.png` |
| `F2` | sign-on, idêntico a `space` (F2 == space, 0 px) | [cap]: 0 px contra `signon.png`; [asm] `dos_key_available` `0x239dc` devolve `AX=0x3C00` para tecla estendida, sem ramo próprio no título |
| qualquer outra tecla | sign-on pelo mesmo caminho (`poll_keyboard` `0x227ee`: com `[0x74]<0` chama `run_game_session`) | [asm]; [unk]: não capturada tecla a tecla; o estado `[0x74]` no título é inferido do sign-on de `space`/`Return`/`Escape`/`F2` |
| `Ctrl-Q` (`0x11`) | encerra o programa (`decode_key_event` `0x227dd` chama o desligamento) | [asm]; não capturado |
| `Ctrl-R` (`0x12`) | seta `[0x7c]=0xFFFF` e volta a `run_game_session` | [asm]; efeito visual em `[0x7c]` [unk] |
| clique / toque no canto 20×20 (x=300..319, y=179..199) | sem equivalente: o original não usa mouse; a imagem descompactada não contém `CD 33` (`INT 33h`) | [asm/bytes]: 0 ocorrências de `CD 33` em `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN`; clique em DOSBox não capturado |
| toque/clique em qualquer outro ponto | o port trata como "qualquer tecla" (adaptação F5/F15, não é comportamento do original) | adaptação, fora da F23 |

Ghidra (`assets/extracted/1986/ghidra-named`) para `dos_key_available`/`poll_keyboard` é
pseudocódigo com ramo morto (`bVar4` constante): para a leitura do teclado usar
o assembly do REA, não o `.c` nomeado.

**Mudança no port (F23):** o gatilho `F2` e o alvo de toque 20×20 saíram do
caminho clássico. Em `godot/src/app/game_screen.gd`, `F2` no título avança para
o sign-on como `space`; a tela de opções continua no código, sem acesso, e
`_open_options` é chamada interna de teste até a F9. Testes: `_test_f23_title_original_keys`
e ajustes em `_test_f15_mouse_and_touch_pointer` e no bloco F14.

## 3. Tela de sign-on (`signon.png`)

Chrome e cabeçalho da seção 1.

### Cabeçalho (comum a sign-on/atribuição/cidade)

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| linha 1, origem | `y=7` | `[cap]` |
| linha 2, origem | `y=18` (passo 11) | `[cap]` |
| centralização horizontal | centro `x=87.5` (centro do interior `20..155`) | `[cap]` |
| sign-on/atribuição, linha 1 (`HEADQUARTERS`) | tinta `(47,7)-(127,13)`, largura 81 | `[cap]` |
| sign-on/atribuição, linha 2 (dia/hora) | tinta `(46,18)-(129,26)`, largura 84 | `[cap]` |
| cidade, linha 1 (nome da cidade) | tinta `(55,7)-(120,13)`, largura 66 | `[cap]` |
| cidade, linha 2 (dia/hora) | tinta `(46,18)-(129,26)`, largura 84 | `[cap]` |

### Prompt

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| retângulo branco do prompt | `(28,103)-(147,153)` = 120×51 (inclui a linha de entrada) | `[cap]` |
| texto do prompt: origem | `x=30` (inset 2 px da borda esquerda) | `[cap]` |
| texto: origens das linhas | `y=114, 124, 134` (passo 10) | `[cap]` |
| linha 1 (`Detective at`) | tinta `(30,114)-(102,120)`, largura 73 → avanço 74 | `[cap]` |
| linha 2 (`keyboard, please`) | tinta `(30,124)-(130,132)`, largura 101 → avanço 102 | `[cap]` |
| linha 3 (`identify yourself:`) | tinta `(30,134)-(132,142)`, largura 103 → avanço 104 | `[cap]` |
| linha de entrada (cursor) | cursor `(30,144)-(37,153)`; I-beam com hastes `x=30..31`/`36..37` e barra central `x=33..34` em `y=146..153`; nome digitado com origem `(31,144)` | `[cap]` (`signon.png`, `signon_typed.png`) |
| largura de quebra do prompt | **desconhecida, limitada a 105..138** (par: 106..138); 116 é consistente com inset de 2 px, mas não comprovado | `[med]` + `[unk]` |
| sobreposição com o teclado | retângulo do prompt termina em `y=153`; teclado visível começa em `y=151` nos cantos (`x=22..27`, `148..154`, fora do retângulo) e o corpo em `y=154`; **sem sobreposição de tinta** | `[cap]` |

Após digitar o nome (`signon_typed.png`), o nome ecoado aparece como mais uma
linha dentro/na borda inferior da caixa; essa variante é documentada pela
captura, mas as coordenadas do enunciado acima são as do prompt vazio.

### Teclado gráfico

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| caixa não-preta do teclado | `(20,151)-(155,194)` (cantos em `y=151`; corpo a partir de `y=154`) | `[cap]` |
| recorte | cortado pelas bordas do interior P2 (`x=20` e `x=155`, fundo `y=195`) | `[cap]` |
| posições internas das teclas | não medidas | `[unk]` — a camada de teclado de toque continua adaptada (F10b) |

O mesmo teclado aparece na atribuição, nas mesmas coordenadas
(`assignment.png` reproduz `(20,151)-(155,194)`).

**Correção (01/11/2026):** a medição inicial registrava `(20,144)-(155,194)`;
o topo em `y=144` era a linha do cursor das caixas brancas, não o teclado. As
linhas de caixa foram conferidas pixel a pixel em `signon.png` e
`assignment.png`; o teclado só tem tinta própria a partir de `y=151` (cantos)
e `y=154` (corpo).

## 4. Tela de atribuição (`assignment.png`)

Chrome e cabeçalho da seção 1.

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| caixa branca do FLASH | `(28,33)-(147,153)` = 120×121 | `[cap]` |
| título `*** FLASH ***` | tinta preta `(30,34)-(123,40)`, largura 94; origem `y=34`, `x=30` | `[cap]` |
| corpo: origem horizontal | `x=30` | `[cap]` |
| parágrafo 1, linha 1 | tinta `(30,54)-(75,60)`, largura 46; origem `y=54` | `[cap]` |
| parágrafo 1, linha 2 | tinta `(30,64)-(124,70)`, largura 95; origem `y=64` | `[cap]` |
| parágrafo 1, linha 3 | tinta `(30,74)-(129,80)`, largura 100; origem `y=74` | `[cap]` |
| linha em branco | `y=84` (sem tinta) | `[cap]` |
| parágrafo 2, linha 1 | tinta `(30,94)-(108,100)`, largura 79; origem `y=94` | `[cap]` |
| parágrafo 2, linha 2 | tinta `(30,104)-(81,110)`, largura 52; origem `y=104` | `[cap]` |
| parágrafo 2, linha 3 | tinta `(30,114)-(120,120)`, largura 91; origem `y=114` | `[cap]` |
| parágrafo 2, linha 4 | tinta `(30,124)-(104,132)`, largura 75; origem `y=124` | `[cap]` |
| parágrafo 2, linha 5 | tinta `(30,134)-(108,140)`, largura 79; origem `y=134` | `[cap]` |
| passo entre linhas do corpo | 10 px | `[cap]` |
| linha do cursor (vazia) | cursor `(30,144)-(37,153)`, mesmo I-beam do sign-on; o corpo termina em `y=140` | `[cap]` |
| **largura de quebra do corpo** | **exatamente 104 px** | `[med]` + `[dec]` (ver §7) |

A caixa inclui uma linha de cursor vazia em `y=144..153`, abaixo do último
parágrafo; é ela que estende a caixa até `y=153`. A medição inicial parava em
`y=143` e registrava 120×111.

### Mensagem do painel direito inferior

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| linha 1 (`Press any key`) | tinta branca `(188,163)-(271,171)`, largura 84; origem `y=163` | `[cap]` |
| linha 2 (`to continue.`) | tinta branca `(195,173)-(264,179)`, largura 70; origem `y=173` | `[cap]` |
| centralização | centro `x=229.5` (centro do interior P4 `160..299`) | `[cap]` |
| passo | 10 px | `[cap]` |

O texto do FLASH é gerado pelo caso (não é fixo); as quebras acima valem para
o caso documentado. A largura 104 px é propriedade do renderizador, não do
texto.

## 5. Tela de cidade (`city.png`)

Chrome e cabeçalho da seção 1.

### Descrição (painel P3)

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| origem do texto | `(164,12)` | `[cap]` |
| origem horizontal | `x=164` (inset 4 px do interior P3 `160..299`) | `[cap]` |
| passo entre linhas | 10 px | `[cap]` |
| **largura de quebra** | **exatamente 128 px** | `[med]` + `[dec]` (ver §7) |
| linha 1 | tinta `(164,12)-(277,20)`, largura 114; origem `y=12` | `[cap]` |
| linha 2 | tinta `(164,22)-(246,29)`, largura 83; origem `y=22` | `[cap]` |
| linha 3 | tinta `(164,32)-(278,40)`, largura 115; origem `y=32` | `[cap]` |
| linha 4 | tinta `(164,42)-(276,49)`, largura 113; origem `y=42` | `[cap]` |
| linha 5 | tinta `(164,52)-(268,60)`, largura 105; origem `y=52` | `[cap]` |
| linha 6 | tinta `(164,62)-(286,69)`, largura 123; origem `y=62` | `[cap]` |
| linha 7 | tinta `(164,72)-(276,80)`, largura 113; origem `y=72` | `[cap]` |
| linha 8 | tinta `(164,82)-(220,90)`, largura 57; origem `y=82` | `[cap]` |

### Ilustração (painel P2)

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| área da ilustração | preenche o interior P2: `(20,32)-(155,195)` | `[cap]` |
| recorte | cortada pelas bordas do painel | `[cap]` |
| conteúdo interno | varia por cidade; não medido | — |

### Menu (painel P4)

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| barra de destaque (item selecionado) | `x=168..291` (124 px), `y=151..161` (11 px), branca | `[cap]` |
| itens | 4 itens; passo vertical 11 px | `[cap]` |
| origem vertical do item `i` (texto) | `y=152+11·(i−1)`, `i=1..4` | `[cap]` |
| centralização horizontal | centro `x=229.5` | `[cap]` |
| item 1 (selecionado): tinta | preta sobre branco `(182,152)-(277,158)`, largura 96 | `[cap]` |
| item 2: tinta | branca `(183,163)-(275,171)`, largura 93 | `[cap]` |
| item 3: tinta | branca `(196,174)-(263,182)`, largura 68 | `[cap]` |
| item 4: tinta | branca `(191,185)-(268,193)`, largura 78 | `[cap]` |

No run documentado o item 1 é "See connections" (destacado), item 2
"Depart by plane", item 3 "Investigate", item 4 "Visit Interpol".

## 6. Sobreposição de conexões (`city_connections.png`)

Painel **preto com moldura branca** de 4 px sobre a área da ilustração (não é
caixa branca preenchida).

| elemento | coordenadas | proveniência |
| --- | --- | --- |
| moldura externa | `(32,33)-(143,86)` = 112×54 | `[cap]` |
| interior preto | `(36,37)-(139,82)` = 104×46 | `[cap]` |
| linhas de destino, origem | `y=39, 50, 61, 72` (passo 11) | `[cap]` |
| centralização | centro `x=87.5` | `[cap]` |
| destino 1 | tinta `(60,39)-(115,47)`, largura 56 | `[cap]` |
| destino 2 | tinta `(46,50)-(128,56)`, largura 83 | `[cap]` |
| destino 3 | tinta `(64,61)-(111,69)`, largura 48 | `[cap]` |
| destino 4 | tinta `(64,72)-(111,80)`, largura 48 | `[cap]` |

A quantidade e o texto dos destinos vêm do grafo de viagem (RNG); a geometria
acima foi medida para o caso documentado, que tem 4 destinos. Altura/moldura
para 2 ou 3 destinos não foram medidas (`[unk]`).

## 7. Larguras de quebra — evidência

Método: quebra gulosa por palavra com os avanços de glifo extraídos em
`program.json` (`advance` por código; espaço = 4), largura de tinta =
soma dos avanços − 1. A condição do original é quebrar quando a soma
acumulada atinge a largura (`wrap_line`, `0x12e1a`: `cmp [bp+4],ax; jae`), e
`draw_wrapped_text` (`0x13133`) calcula a largura como `2*(w3−w1)`, sempre
**par** (`[dec]`).

### Descrição da cidade: 128 px

Texto do primeiro caso documentado (cidade inicial):

```
The Republic of San Marino, with a population of about 23,000 and an area of
only 24 square miles, is the smallest and oldest republic in Europe.
```

Quebras observadas (8 linhas, avanços): `115, 84, 116, 114, 106, 124, 114, 58`.
A simulação reproduz exatamente essas quebras para `W ∈ {125,126,127,128}`.

Segundo caso (4º destino documentado):

```
Welcome to Baghdad, the capital of Iraq. This ancient city was founded by
Arabs in the eighth century.
```

Quebras observadas (5 linhas, avanços): `123, 114, 126, 119, 116`. A simulação
reproduz para `W=127` e acima (testado até 136) e falha em `W=126` (gera 6
linhas; larguras de tinta `122,113,98,92,113,50`).

Interseção: `W ∈ {127,128}`. Como `draw_wrapped_text` produz largura par
(`[dec]`), **W = 128**. `W=132` (o "~132 px" antes suposto) está descartado:
no primeiro texto ele manteria "of" na linha 4 (tinta 130 em vez de 113).

### Corpo da atribuição: 104 px

Quebras observadas (larguras de tinta): parágrafo 1 `46,95,100`; parágrafo 2
`79,52,91,75,79`. A simulação reproduz o parágrafo 1 para `W ∈ {102..106}` e o
parágrafo 2 para `W ∈ {98..105}`; interseção `{102,103,104,105}`. Com a largura
par de `draw_wrapped_text` (`[dec]`), **W = 104**.

### Prompt do sign-on: desconhecida (105..138)

Quebras observadas: `73,101,103` (3 linhas). A simulação reproduz para
`W ∈ {105..138}`; `W=104` gera 4 linhas e `W=139` gera outra quebra. Com a
restrição de largura par: `106..138`. O interior tem 120 px e o texto começa
em `x=30`; um inset de 2 px à direita daria 116, valor compatível mas **não
comprovado**. Não foi possível distinguir mais que isso com uma única amostra
de texto.

### Papel do terminal: 108 px (F29b)

Texto do terminal (mandado, mensagem sem mandado, epílogo, próximo caso) é impresso
por `print_string` (0x10588), que chama `print_wrapped_text` (0x106a2), único caller
de `wrap_line` (0x12e1a) fora de `draw_wrapped_text`. A largura por trecho é
`limite direito − x do cursor − largura do cursor`. Os valores são dados estáticos
da imagem, inicializados em `reset_text_screen` (0x1051e): `[0x523]=14` → x inicial
`(14+1)·2 = 30`; `[0x527]=74` → limite direito `(74−1)·2 = 146`; `[0x501]=8` →
cursor. Largura = `146 − 30 − 8 = 108`.

Prova de comportamento: a simulação da quebra com W ∈ [105, 112] reproduz as linhas
de `26_epilogue_11`; W ≤ 104 quebra "is:" e W ≥ 113 puxa "until" para a linha de
"Three cases". O port usa `WARRANT_WRAP_WIDTH = 108`. Os textos de widget
(descrição da cidade, 128; corpo da atribuição, 104) continuam por `draw_wrapped_text`
e não mudam.

**Hipótese do sign-on:** o prompt do sign-on passa pelo mesmo `print_string`
(0x116bb), então 116 deveria ser 108 pelo mesmo mecanismo. Só vale se a janela do
sign-on usar os mesmos `[0x523]/[0x527]`; não verificado, fora da F29b, e o port
mantém 116.

## 8. Desconhecidos e limites

1. **Largura de quebra do prompt do sign-on**: apenas limitada a 105..138
   (par 106..138); 116 é plausível, não provado. `[unk]`
2. **Topo do logo do título**: cortado em `y=0`; a arte completa não existe
   na captura. `[unk]`
3. **Base do globo do título**: cortada em `y=199`. `[unk]`
4. **Teclado gráfico**: a caixa visível corrigida é `(20,151)-(155,194)`;
   posições internas das teclas não foram recuperadas. A camada de teclado de
   toque do port continua adaptada, então F10b não precisa das teclas
   individuais, mas a caixa e a não-sobreposição com o prompt são obrigatórias.
   `[unk]` para as teclas.
5. **Sobreposição de conexões com 2 ou 3 destinos**: geometria não medida;
   a moldura pode mudar de altura. `[unk]`
6. **Dependência de RNG**: cidade inicial, descrições e destinos variam com a
   seed do PIT; os painéis e posições de texto não. Ver o bloco
   `determinism` do `manifest.json`.
7. **Centralização por avanço vs. tinta**: os centros aqui são os da tinta
   (87.5, 229.5, 159). O renderizador centraliza por largura de avanço; a
   diferença possível é ±1 px. Marcações `[cap]` com essa ressalva.
8. **Descritor estático da descrição**: `DS:0xfb64` contém `(12,82,138,0)` no
   arquivo, incompatível com a origem `(164,12)` e a largura 128 medidas; o
   mapeamento em tempo de execução não foi resolvido estaticamente. A tabela
   usa os valores medidos, não o descritor. `[dec]` parcial; `[unk]`.
9. **Cores da ilustração e do globo**: apenas as 4 cores CGA; a distribuição
   interna da arte não faz parte desta tabela.
10. **O prompt do port não pode sobrepor o teclado**: o original mantém o
    retângulo do prompt em `y=103..153` (inclui a linha de cursor em
    `y=144..153`) e o teclado visível em `y=151..194` (cantos; corpo a partir
    de `y=154`). Não há sobreposição de tinta. Esse é o dado que F10b deve usar
    para corrigir a sobreposição atual.

## 9. Fidelidade do port 1986 — divergências (F18)

**Escopo:** auditoria tela a tela do fluxo 1986 do port, com evidência original
e snapshot do port. Esta seção **não corrige nada** e não muda pixels. Os
snapshots do port estão em `build/f18/port/` (seed 1986), gerados com:

    xvfb-run -a godot --path godot --script res://tests/render_snapshot.gd \
      -- --seed 1986 --state <estado> --out build/f18/port/<estado>_seed1986.png

Estados: `title`, `sign_on`, `assignment`, `assignment_flash`, `city`,
`city_connections`, `map_message`, `warrant_message`, `travel`,
`investigate_blank`, `warrant_blank`, `warrant_result`, `outcome`,
`next_case`, `roster`. Medições: `python3 -I build/f18/measure.py` e
`python3 -I build/f18/measure_targets.py`.

**Limite de comparação:** o conteúdo de cidade, caso, nomes e textos de
descrição depende da seed (RNG). Por isso as capturas originais em
`build/f11/` (cidades Cairo/Londres/Buenos Aires, nome `test`) são comparadas
por **estrutura e geometria**, não por pixel de conteúdo. Os textos de caso
do port são avaliados só quando são texto fixo do original.

**Severidade:** *alta* = tela com estrutura, painel, arte ou texto fixo
diferente do original; *média* = texto/campo ou overflow pontual; *baixa* =
detalhe de seleção ou medição pendente; *nenhuma* = PASS na validação.

### 9.1 Tabela por tela

| Tela (estado) | Evidência original | Estado do port | Divergências | Severidade |
| --- | --- | --- | --- | --- |
| Título, sign-on, atribuição (FLASH), cidade, conexões (`title`, `sign_on`, `assignment`, `assignment_flash`, `city`, `city_connections`) | `assets/extracted/1986/captures/*.png`; `build/f11/` | F10c `PASS` (title, sign-on, atribuição, cidade); conexões fechadas em F16 | Nenhuma divergência fora das máscaras de conteúdo variável. | nenhuma |
| Viagem (`travel`) | `build/f11/warrant_shots/22_dest_newdelhi.png`, `22_dest_athens.png`, `22_dest_london.png` (Sydney): cabeçalho da cidade + hora; painel de descrição x160–300 y4–96; lista x20–150 y28–92 com barra de seleção; mapa-múndi y≈100–195 | `travel_seed1986.png`: cabeçalho cinza de largura total y0–17 com “Depart by plane  Monday, 9 a.m.”; moldura x18–301 y26–165; marcador `>` magenta; sem cabeçalho de cidade, sem descrição, sem mapa | (a) falta o chrome da cidade e o mapa (estrutura); (b) texto “(N hours)” após cada destino, não visto nas 3 capturas (3/3 só nomes); (c) cabeçalho cinza com o nome da ação no lugar da cidade/hora; (d) seleção por marcador `>` em vez de barra invertida | alta |
| Investigate vazio (`investigate_blank`) | `build/f11/inv_shots/01_inv_menu.png` (Cairo 9 a.m.): chrome completo; ilustração do local em P2; lista de locais com seleção no painel P4 | `investigate_blank_seed1986.png`: tela cheia; cabeçalho cinza “Investigate  Monday, 9 a.m.”; moldura x18–301 y26–143; lista numerada “1. Palace / 2. Foreign Ministry / 3. Sport Club” | (a) sem chrome, sem P2, sem P3, sem P4 (estrutura); (b) lista em moldura própria, numerada, em vez do painel P4 com seleção; (c) cabeçalho cinza. Os nomes dos locais variam com o caso (não contam como divergência) | alta |
| Investigate com resultado (`map_message`) | `build/f11/inv_shots/02_inv_result.png` (Cairo 11 a.m.) e `build/f11/warrant_shots/24_investigate_london.png`: chrome; texto do informante em P3; “Investigate” destacado em P4 | `map_message_seed1986.png` (Buenos Aires 11 a.m.): chrome; texto “Palace guard: …” em P3; “Investigate” destacado | Estrutura coerente com o original. Não medida pixel a pixel (texto varia com o caso); a posição interna da caixa de texto precisa de medição própria | baixa |
| Mandado vazio (`warrant_blank`) | `build/f11/warrant_shots/12_warrant_blank.png` (Cairo 9 a.m.): chrome; terminal à esquerda com “READY.” e teclado (caixa x≈20–155 y≈151–194); “CRIME COMPUTER” em P3; campos `SEX:`, `HOBBY:`, `HAIR:`, `FEATURE:`, `AUTO:` **sem** traço; seleção inversa em `SEX:`; `---COMPUTE---`; P4 com “Visit Interpol” destacado | `warrant_blank_seed1986.png`: tela cheia; cabeçalho cinza “Visit Interpol  Monday, 9 a.m.”; moldura x18–301 y26–121; campos `SEX: ---` etc.; marcador `>` magenta | (a) sem chrome, sem terminal/teclado, sem título “CRIME COMPUTER”, sem P4 (estrutura); (b) campos com `---` onde o original não tem traço (texto); (c) marcador `>` em vez de barra invertida | alta |
| Mandado computado (`warrant_result`) | `build/f11/warrant_shots/20_warrant_computed.png` (Cairo 12 p.m.): chrome; terminal com “READY. / Suspect: <nome> / You now have a warrant to arrest: <nome>”; CRIME COMPUTER com valores; P4 com “Visit Interpol” | `warrant_result_seed1986.png` (estado novo em F18): tela cheia; caixa superior “You now have a warrant to arrest: Scar Graynol” com campos; caixa inferior com o nome | (a) estrutura: sem chrome nem terminal (alta); (b) a frase “You now have a warrant to arrest:” bate com o original (ok); (c) **overflow medido**: a 1ª linha da caixa superior vai até x=313, a moldura termina em x=301 (média); (d) nome repetido em caixa separada, sem “READY.”/“Suspect:” do original (média) | alta |
| Mensagem sem mandado (`warrant_message`) | `build/f18/dosbox_nowarrant/02_interpol_compute_blank.png` (DOSBox, 2026-11-02, campos em `---`, COMPUTE): chrome; terminal mostra **“Suspects:”** com 10 nomes (Carmen Sandiego … Katherine Drib); após Return volta para “READY.” com campos vazios (`03_after_return.png`). **Não há** a frase “No warrant has been issued.” | `warrant_message_seed1986.png`: tela cheia; caixa com “No warrant has been issued. / Suspects:” e só 3 nomes (Carmen Sandiego, Mereg LaRoc, Dazzle Annie), o último cortado na borda inferior | (a) frase “No warrant has been issued.” **não comprovada** na origem (alta); (b) lista de suspeitos truncada de 10 para 3 nomes (média/alta); (c) estrutura full-screen (alta) | alta |
| Desfecho (`outcome`) | `build/f11/warrant_shots/25_outcome_0.png`: chrome, P2 com a cidade, P3 “There goes the suspect!”, P4 com menu; `26_epilogue_4.png`: P2 substituído pela arte de **JAIL**, P3 com o texto “Thanks to your help, the Cairo police have apprehended …” | `outcome_seed1986.png`: tela preta inteira; moldura x6–313 y6–188; texto “Thanks to your help, the Port Moresby police have apprehended …”; “Press any key” em y181–186 | (a) sem chrome nem P2/P4 (alta); (b) etapa “There goes the suspect!” (25) não aparece no snapshot (alta, fluxo a confirmar); (c) sem arte JAIL (alta) | alta |
| Epílogo (perseguição, prisão, promoção) (sem estado próprio) | `build/f11/warrant_shots/26_epilogue_0.png` (perseguição, arte de personagens em P2/P3); `26_epilogue_4.png` (JAIL); `26_epilogue_10.png` (JAIL, P3: “Good job, <nome>, you have earned a promotion. Your new rank is: Sleuth. Three cases until your next promotion.”, “Press any key to continue.”) | Não há snapshot de perseguição nem de promoção; o estado `outcome` mostra só a 1ª página de texto | (a) sem arte da perseguição e da prisão (alta); (b) página de promoção não coberta: verificar se `rank_promotion` (em `case_engine.gd`) sai em alguma página do port (alta, a confirmar); (c) cobertura incompleta do epílogo | alta |
| Próximo caso (`next_case`) | `build/f11/warrant_shots/26_epilogue_11.png`: chrome com arte JAIL em P3 (correção F29, §9.9): o texto **não** fica em P3, fica no papel: “Your new rank is: Sleuth. / Three cases until your next promotion. / Ready for your next case, <nome>? (Y/N)”; P4 com o menu sem destaque | `next_case_seed1986.png`: tela preta; caixa centralizada x26–293 y48–151; “Ready for your next case, DETECTIVE? (Y/N)”; botões Y e N em y≈120–139 | (a) estrutura: caixa modal em vez do painel P3 com chrome (alta); (b) texto de rank e promoção ausente (média); (c) “DETECTIVE” é o nome de entrada do snapshot, não divergência | alta |
| Roster do epílogo (`roster`, F30, §9.10) | `build/f11/warrant_shots/26_epilogue_9.png`: barra magenta “Acme Detective Roster” x32–287 y16–31; colunas `Name` / `Rank` / `Cases`; lista de detetives com contagem; “Press any key to continue.” | (antes da F30) `roster_seed1986.png`: moldura x6–313 y6–188; título **“INTERPOL ROSTER”**; linha “DETECTIVE - Sleuth (1)”; sem colunas, sem barra, sem “Press any key” | (a) título trocado: “INTERPOL ROSTER” em vez de “Acme Detective Roster” (alta, texto; origem do texto do port a confirmar no pacote); (b) tabela com colunas ausente (alta); (c) sem “Press any key to continue.” (média); (d) lista só com o detetive do snapshot; o original lista todos os registrados (média, depende do save) | **fechada em F30 (§9.10)**: (a)–(d) corrigidas, 0 px contra a captura; [unk]: contagem com 2 dígitos e roster com mais de 13 registros | fechada (F30) |

### 9.2 Lacunas de evidência

1. **Mensagem sem mandado no original**: agora capturada (`build/f18/dosbox_nowarrant/`). A frase “No warrant has been issued.” continua sem evidência; se o port precisar dela, é preciso provar o texto no pacote (`tools/extract_strings.py`) antes de manter.
2. **Epílogo de perseguição e de promoção**: há capturas (`26_epilogue_0`, `26_epilogue_10`), mas o port não tem snapshot delas. Fica em aberto até a fatia de desfecho.
3. **Origem do título “INTERPOL ROSTER”** (resolvida em F30, §9.10): o original mostra “Acme Detective Roster”, em 0x0E2AC do pacote descompactado (chave `roster_title`). “INTERPOL ROSTER” não existe no pacote nem no EXE: era texto do port e saiu.
4. **Hora do destino (“(N hours)”)**: as 3 capturas de viagem vistas não mostram horas. Capturar uma viagem a partir de Buenos Aires (seed 1986) para fechar o ponto.

### 9.3 Fatias de correção, em ordem de prioridade

Ordem: primeiro o que o jogador vê em todo caso (viagem, investigate,
mandado), depois o fechamento (desfecho, próximo caso, Hall da Fama). Cada
fatia é uma tela ou um grupo de telas; nenhuma começa antes da prova indicada.

1. **C1 — Viagem com chrome e mapa** (`travel`). Evidência: `22_dest_*`.
   Precondição: remover “(N hours)” só depois da captura da lacuna 4. Usa o
   mapa-múndi do pacote local, sem publicar a arte.
2. **C2 — Investigate com chrome** (`investigate_blank`, `map_message`).
   Evidência: `01_inv_menu`, `02_inv_result`, `24_investigate_london`. Painel
   P4 com seleção no lugar da lista numerada.
3. **C3 — Mandado com chrome e terminal** (`warrant_blank`, `warrant_result`).
   Evidência: `12_warrant_blank`, `20_warrant_computed`. Inclui o overflow de
   x=313 (moldura em x=301), os campos sem `---` e a barra inversa.
4. **C4 — Mensagem sem mandado** (`warrant_message`). Evidência:
   `build/f18/dosbox_nowarrant/02_interpol_compute_blank.png`. Precondição:
   retirar “No warrant has been issued.” ou provar o texto no pacote; mostrar
   a lista completa de suspeitos no terminal.
5. **C5 — Desfecho e epílogo com chrome e arte** (`outcome`). Evidência:
   `25_outcome_0`, `26_epilogue_0/4/10`. Inclui a etapa “There goes the
   suspect!” e a página de promoção. Usa a arte JAIL do pacote local.
6. **C6 — Próximo caso no painel P3** (`next_case`). Evidência: `26_epilogue_11`.
   Depende de C5 (mesmo chrome).
7. **C7 — Hall da Fama com tabela** (`roster`). Evidência: `26_epilogue_9`.
   Precondição: provar a origem de “INTERPOL ROSTER” (lacuna 3). Pode ser
   feita em paralelo a C1–C6.

Todas as fatias exigem a mesma regra: prova na origem antes de implementar;
captura de DOSBox com o mesmo roteiro, quando faltar; validação com o runner
headless e `build/f10c/compare_f10c.py` → `PASS`, sem regressão do 1986.

### 9.4 Viagem (F24) — geometria medida nas capturas `22_dest_*`

**Método:** medição por script (cor exata da paleta: preto (0,0,0), cinza
(170,170,170), magenta (170,0,170), ciano (0,170,170)) sobre as 4 capturas
originais de 320×200. Coordenadas 1×, origem no canto superior esquerdo.
Capturas: `22_dest_newdelhi.png` (cabeçalho CAIRO; lista New Delhi / Kathmandu /
Lima), `22_dest_athens.png` (cabeçalho NEW DELHI; lista Cairo / Athens /
Montreal / Budapest), `22_dest_london.png` (cabeçalho SYDNEY; lista London /
Tokyo / Athens), `22_dest_sydney.png` (cabeçalho ATHENS; lista Buenos Aires /
New Delhi / Sydney / Rio). Total: 14 destinos (3+4+3+4).

Nos 14 destinos das 4 capturas **nenhum** mostra "(N hours)". A captura de
Buenos Aires da lacuna 4 não existe; a decisão do usuário (02/11) remove o texto.

| Elemento | Medida (1×) | Prova |
| --- | --- | --- |
| Chrome externo branco | (16,0)–(303,199) | igual a §1 (todas as 4 capturas) |
| Cabeçalho da cidade | preto x20–155, y4–27; nome centrado em x=88, y=7; hora centrada em x=88, y=18 | igual à tela de cidade (§1); linhas 28–31 brancas (divisor) |
| Painel de descrição (P3) | preto x160–299, **y4–89**; o branco y90–93 é a borda superior da placa do mapa | colunas 160 e 290 e linhas 88–93 das 4 capturas |
| Texto da descrição | origem (164,12), passo 10 px (tops 12, 22, 32…), largura de quebra a confirmar | `desc ink` x164–298, tops 12/22/32/42/52/62/72 |
| Painel da lista (P2) | moldura branca 4 px, x32–143 (112 px); interior preto x36–139; **y33–75 com 3 destinos (43 px), y33–86 com 4 destinos (54 px)** | colunas 32/143 e linhas 33–36, 72–75 (3 destinos), 83–86 (4 destinos) |
| Barra de seleção (1º item) | cinza x40–135 (96 px), y38–48 (11 px); texto preto dentro | linhas 38–48 das 4 capturas |
| Linhas dos destinos | cap-top em y=39+11·i (39, 50, 61, 72); centro de tinta em x≈87.5 | bbox de tinta de New Delhi/Kathmandu/Lima/Buenos Aires/Sydney/Rio |
| Placa do mapa | branca x24–295, y90–192; preto x28–291, y94–188 | linhas 90–93 e 189–192; colunas 24–27 e 292–295 |
| Mapa-múndi | imagem `1002_world_map` (264×95) em (28,94), inclui a moldura preta; igual pixel a pixel ao pacote local **exceto** os marcadores | `diff` contra `godot/assets/generated/resources/1002_world_map.png.bin` |
| Marcador do mapa | quadrado preto ~5×4 px: (281–285,127–130) nas capturas CAIRO e NEW DELHI; (82–86,174–177) em SYDNEY; (236–240,119–122) em ATHENS | diff do mapa (16, 20, 18 e 13 px) |
| Rodapé preto | x26–299, y193–195; borda branca 196–199 | colunas 296–303 e linhas 193–199 |

**Altura da moldura da lista (provado):** `11·n + 10` px, com topo em y=33.
- Decompilação de `init_travel_menu` (0x1090c, `assets/extracted/1986/ghidra-named`):
  `*(0x52d) = *(0x541) * n + 2 + *(0x529)`. Na imagem 1986
  `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN` (offsets de DS = offsets da imagem,
  base 0), `*(0x541) = 11` e `*(0x529) = 37`, logo `*(0x52d) = 11·n + 39`.
- A borda inferior da moldura medida é `*(0x52d) + 3`: y=75 para n=3 (`72+3`)
  e y=86 para n=4 (`83+3`). Como o código usa a mesma expressão para todo n, a
  relação vale para n=2 (borda y=64, altura 32). Essa última parte é inferência
  de duas capturas, não captura direta de n=2.
- Contagem máxima: `build_travel_graph` (0x10a7c) cria no máximo uma aresta por
  cidade em cada passo `level` 1..4 e só quando a contagem está abaixo do passo;
  logo n ≤ 4 e 5+ não existe (provado pelo código).
- Contagem mínima: o código permite menos de 3. Varredura do grafo do port
  (`godot/src/core/travel_graph.gd`, 5000 seeds, 30 cidades; script temporário
  já removido) deu {4: 115000, 3: 30000, 2: 5000} vizinhos por cidade, ou seja,
  2 aparece. Uma captura DOSBox com 2 destinos não foi feita.

**Marcador do mapa (não provado; não desenhado):**
- Prova negativa: as capturas CAIRO (`22_dest_newdelhi`) e NEW DELHI
  (`22_dest_athens`) têm cabeçalhos de cidades diferentes e o marcador no mesmo
  ponto (281–285, 127–130). Como `init_travel_menu` usa a cidade atual
  (`*(0x4)`), o marcador não é função injetiva da cidade atual, então não é a
  cidade do cabeçalho.
- A rotina de desenho do marcador não foi localizada. `travel_menu` (0x106ef)
  anima entre os campos +0xf e +0x11 do registro da cidade atual e do destino,
  mas a fórmula de pixel desses campos não está provada e não foi estabelecida
  a relação com `map_a`/`map_b` de `data/cities/*.json`.
- Consequência: o port não desenha o marcador; a comparação mascara a região
  x279..287, y125..132 da captura de referência.

**Não medido / [unk]:**
- Arte da cidade em P2 (faixas x20–27 e x144–155): varia com a cidade; o
  comparador mascara essas faixas.
- Quebra de linhas da descrição de viagem: o port usa a mesma origem (164,12),
  passo 10 e largura 128 da descrição da cidade (F10c), mas as quebras de linha
  da captura de Cairo não foram comparadas (o texto é mascarado).
- Captura de Buenos Aires da lacuna 4 não existe; o "(N hours)" está removido
  pela decisão de 02/11 (nenhum dos 14 destinos das capturas mostra horas).

**Validação (F24):** `godot --headless --script res://tests/run_tests.gd` →
`650 passed, 0 failed` (inclui `_test_f24_travel_layout`);
`python3 -I build/f10c/compare_f10c.py` → `RESULT: PASS (0 falha(s))`, com
`travel: diff_fora_das_mascaras=0 px`.

**Correções ao texto da §9.1 e do item F24 no BACKLOG:** o painel de descrição
mede **y4–89** (não 4–96) e a lista mede **x32–143, y33–75/86** (não x20–150,
y28–92). A coordenada x20–155 é só a área da cidade (P2), não a lista.

### 9.4b Marcador do mapa (F24b) — o que é provado e o que fica [unk]

**Método:** REA (`rea function` com provider ghidra, endereço linear
`0x206ef` = offset de imagem `0x106ef` + `0x10000`, snapshot
`build/rea/1986_snapshot.json`; assembly em `build/rea/travel_fn_full.json`,
não versionado). Diff de pixel das capturas `22_dest_*` e `23_arrive_*` contra
`godot/assets/generated/resources/1002_world_map.png.bin` (264×95 em (28,94)).
Varredura da imagem `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN` por `imm16 0x553`.

**Provado (origem):**

1. **Sprite do marcador = 0x553.** O único `imm16 0x553` da imagem está em
   `0x10860` (`mov bx,0x553`), dentro de `travel_menu` (0x106ef). Os bytes em
   `DS:0x553` são 5 de largura e 4 de altura (campos `+0xa` = 5 e `+0x8` = 4;
   layout inferido, mas coincide com a medida 5×4 das capturas), com dados
   `ff c0` ×4. Nenhuma outra rotina referencia 0x553 (nem `mov cx/dx/ax`).
2. **Quem desenha é o voo de `travel_menu`.** Asm `0x20848`–`0x20863`: a cada
   passo do voo, `[0x80]=2`, `CX = 2·[W+4] + map_b(t)`, `DX = [W+2] + map_a(t)`,
   `BX = 0x553`, `CALL draw_text_widget` (0x12bf9). `map_a`/`map_b` são os campos
   `+0xf`/`+0x11` do registro da cidade (`load_city_list` 0x10fee copia 4 bytes do
   payload do registro 1, que são `map_a`, `map_b`). O voo interpola de
   `*(0x4)` (cidade atual, asm `0x20730`) até o destino, e termina com
   `*(0x4) = destino` (asm `0x208b4`). O sprite é desenhado também no passo final,
   no ponto do destino.
3. **Posição do marcador nas capturas.** Com `x = map_b + 28` e `y = map_a + 94`
   (origem do mapa, §9.4), o canto superior esquerdo do 5×4 cai exatamente na
   cidade:

| Captura (arquivo) | Cabeçalho (cidade atual) | Marcador (5×4, canto sup. esq.) | Cidade no ponto | Confere com cidade atual |
| --- | --- | --- | --- | --- |
| `22_dest_newdelhi` | CAIRO | (281,127) | New Delhi (map 33,253) | não |
| `22_dest_athens` | NEW DELHI | (281,127) | New Delhi | sim |
| `22_dest_sydney` | ATHENS | (236,119) | Athens (25,208) | sim |
| `22_dest_london` | SYDNEY | (82,174) | Sydney (80,54) | sim |

   Os cabeçalhos foram lidos visualmente e conferem com as descrições (Cairo:
   pirâmides; New Delhi: Red Fort; Athens; Sydney: Australia). A sequência de
   voos desta captura é Cairo → New Delhi → Athens → Sydney → London (probe
   `build/f11/probe_warrant_flow.py`), então em 3 de 4 travessias o marcador
   coincide com a cidade atual e com o último destino voado.

**Não provado (fica `[unk]`, não desenhado):**

- **Quando o marcador aparece no menu.** O menu (asm `0x20749`–`0x20775`) não
  desenha 0x553; o marcador só é desenhado dentro do voo. A persistência no menu
  (o marcador ficar na tela depois do voo) não tem rotina provada: o blit do mapa
  (`CALL 0x3003`, asm `0x2071c`/`0x20763`) não foi analisado. Por isso não há
  regra para o caso sem voo prévio.
- **Caso Cairo (primeira captura).** Não há voo antes desse menu no probe, e o
  marcador está em New Delhi, não em Cairo. Esse ponto contradiz "marcador =
  cidade atual" e não tem explicação provada. Não foi encontrada chamada a
  `travel_menu` além de `init_case_world` (0x10bc8), e a referência de REA
  (`0x20ce2` → `0x208b0`, meio de `travel_menu`) não é confiável como chamada
  (provável erro de fronteira de função); fica como evidência inconclusiva.
- **Posição durante o voo e no fim.** Não há captura de tela no meio do voo
  (o probe não captura frames do voo).
- **Captura DOSBox com 2 destinos:** não feita. Com o seed 1986 o probe só passa
  por menus com 3 e 4 destinos; obter n=2 exigiria outro seed/caso e um fluxo
  novo (fora do escopo desta fatia). Consequência: a quebra da descrição de
  viagem com 2 destinos não é comparada; o layout com n=2 segue só pela fórmula
  de §9.4 (`11·n+10`).
- **Quebra da descrição de viagem:** as capturas `22_dest_*` têm linhas em
  y=12, 22, 32… (passo 10) e tinta até x≤287 (dentro de 164..291). O snapshot do
  port (`build/f10c/port_travel_seed1986.png`) é de outra cidade (Buenos Aires),
  então a quebra não é comparável linha a linha sem um snapshot da mesma cidade.
  Fica `[unk]` e a máscara da descrição permanece no comparador.

**Consequência para o port:** nenhum marcador é desenhado. A forma (sprite
5×4, cor preta na paleta 1986) e a posição de voo estão provadas; a regra de
aparição no menu e o caso Cairo não. Desenhar agora seria inventar a regra.

### 9.5 Investigate (F25) — geometria medida nas capturas `01_inv_menu` e `24_investigate_london`

**Método:** mesma medição da §9.4 (cores exatas: preto (0,0,0), cinza
(170,170,170)), 320×200 a 1×, origem no canto superior esquerdo. Capturas:
`build/f11/inv_shots/01_inv_menu.png` (CAIRO, Monday 9 a.m.; locais
Marketplace / Stock Exchange / Airport, seleção em Marketplace) e
`build/f11/warrant_shots/24_investigate_london.png` (LONDON, Tuesday 6 p.m.;
locais Museum / Palace / Airport, seleção em Museum).

Correção ao item F25 do BACKLOG: a "ilustração do local" não é a arte do
topo. A arte de y32..89 é a mesma da cidade (`00_city.png`, Cairo, idêntica
fora dos cantos). O que muda é a caixa inferior de P2 com os ícones dos
locais.

| Elemento | Medida (1×) | Prova |
| --- | --- | --- |
| Arte da cidade (P2 superior) | x20..155, y32..89; cantos inferiores brancos | `01_inv_menu` = `00_city` em x20..155, y32..89, exceto os cantos |
| Cantos inferiores da arte | insets 6,3,2,1,1,1 px em y89..84, **brancos** (cromo) | y89 x20..25 e x150..155 brancos; y84 com inset 1 (x20 e x155 brancos; demais brancos são arte) |
| Faixa de separação | branca, x20..155, y90..93 | colunas 60 e linhas 90–93 das 2 capturas |
| Caixa da lista (P2 inferior) | preta com cantos arredondados, x20..155, y94..195 (cantos com os mesmos insets do P2) | colunas 20/155 e linhas 94/195 |
| Ícones dos locais | recursos 40×22 do pacote (`landmark`), na faixa y102..123, origem x = 24 + 44·i (i = 0, 1, 2) | igualdade pixel a pixel, ver tabela de ícones |
| Barra de seleção | cinza, x28..147 (120 px), y162 + 11·i, altura 11 | bbox (28,162,147,172) nas 2 capturas |
| Texto dos locais | cap-top em y163 + 11·i (centro de tinta x≈87) | 1ª linha dentro da barra: tinta preta y163..169/171; tops das linhas não selecionadas 174 e 185 |
| Centro horizontal dos nomes | x=87.5 (mesmo centro da lista de viagem §9.4) | "Marketplace" x51..123, "Stock Exchange" x42..133, "Airport" x66..108, "Museum" x65..109, "Palace" x69..105 |
| Painel P3 | descrição da cidade (igual à tela de cidade, origem (164,12), largura 128) | `01_inv_menu` x160..299, y4..95 |
| Painel P4 | menu normal, **sem barra de destaque** (nem em Investigate) | nenhuma linha branca de largura ≥100 px em x168..291 nas 2 capturas |

**Ícones (prova por comparação exata).** Cada ícone da captura foi comparado
com os recursos 1xx do pacote local (`godot/assets/generated/resources/`, por
`data/resources.json`), com janela de 41×24 px e fora do recurso exigido
preto. Resultado: todos os 6 ícones das duas capturas casam com zero
diferença, em x=24, 68 e 112 (ids abaixo). As 6 posições medidas coincidem
com a tabela de locais do pacote (`program.json`, `clue_tables.locations`).

| Local (nome no pacote) | Captura | Posição | Recurso (id) |
| --- | --- | --- | --- |
| Marketplace | Cairo (`01_inv_menu`) | 0 | 111 |
| Stock Exchange | Cairo | 1 | 110 |
| Airport | Cairo e London | 2 (Cairo) / 2 (London) | 106 |
| Museum | London (`24_investigate_london`) | 0 | 103 |
| Palace | London | 1 | 109 |

Os recursos 101..112 são os 12 locais na ordem da tabela do pacote (id =
100 + categoria, categoria = índice + 1). Isso **não** é provado para os
locais que nenhuma captura mostra (Bank, Hotel, Sport Club, Library, Harbor,
Riverfront, Foreign Ministry). Ficam [unk]: o port não desenha o ícone desses
locais (posição vazia). Para provar basta uma captura DOSBox com esses locais
(ou a decompilação da rotina que monta o ícone do menu, ainda não localizada
em `assets/extracted/1986/ghidra-named`).

**Não medido / [unk]:**
- Ícone dos locais não provados (ver acima): posição vazia no port.
- Ordem dos locais na lista: a captura mostra a ordem de cada caso; o port
  usa a ordem das pistas do caso. Não provada entre casos diferentes.
- Se a tela muda a arte ou o ícone conforme a seleção: as capturas mostram
  só a primeira linha selecionada (índice 0). Não provado.
- Mensagem da testemunha no P3 ao reabrir Investigate depois de um resultado:
  provada por `q03_reopen_inv` (§9.5b) e corrigida na F25c (§9.5c).

**Validação (F25):** `godot --headless --path godot --script res://tests/run_tests.gd`
→ `RESULT: 658 passed, 0 failed` (inclui `_test_f25_investigate_layout`, 8
checagens); `python3 -I build/f10c/compare_f10c.py` → `RESULT: PASS (0 falha(s))`
com `investigate: diff_fora_das_mascaras=12 px` (tolerância 32) e
`investigate_*` (barra, texto, linhas, ícones, cantos e separação) PASS nas 2
capturas. `map_message` (seed 1986) inalterado frente a `build/f18/port/`
(0 px de diferença).

### 9.5b Investigate (F25b) — ícones provados por captura DOSBox e lacunas

**Método:** recaptura DOSBox do 1986 (`build/f25b/probe_landmarks.py`, driver
temporário sobre `tools/capture_dosbox_1986.py`; capturas em `build/f25b/shots/`,
não versionadas). Cada slot de ícone (x = 24 + 44·i, y = 102, 40×22) foi
comparado pixel a pixel com os recursos 101..112 do pacote local
(`build/f25b/match_icons.py`): o recurso casa quando todos os pixels opacos
batem, com 0 diferença. Em todos os casos abaixo a segunda melhor casa tem
pelo menos 101 px de diferença, então o casamento é único.

**Capturas de lista (slot 0, 1, 2):**

| Captura | Local (cidade, hora na captura) | Slot 0 | Slot 1 | Slot 2 |
| --- | --- | --- | --- | --- |
| `c00_cairo_inv` | Cairo, Monday 9 a.m. | Marketplace 111 | Stock Exchange 110 | Airport 106 |
| `r00_cairo_inv` | Cairo (mesma lista de `c00`) | Marketplace 111 | Stock Exchange 110 | Airport 106 |
| `h01_inv` | New Delhi, Monday 12 p.m. | Sport Club 104 | Marketplace 111 | Hotel 102 |
| `h02_inv` | Cairo, Monday 3 p.m. | Library 105 | Bank 101 | Foreign Ministry 112 |
| `h03_inv` | New Delhi, Monday 6 p.m. | Marketplace 111 | Sport Club 104 | Foreign Ministry 112 |
| `h04_inv` | Cairo, Monday 9 p.m. | Hotel 102 | Sport Club 104 | Bank 101 |
| `h05_inv` | New Delhi, Tuesday 9 a.m. | Marketplace 111 | Museum 103 | Sport Club 104 |
| `h06_inv` | Cairo, Tuesday 12 p.m. | Palace 109 | Foreign Ministry 112 | Stock Exchange 110 |
| `v03_inv` | (cidade/hora não registradas) | Museum 103 | Library 105 | Sport Club 104 |
| `v04_inv` | (cidade/hora não registradas) | Palace 109 | Hotel 102 | Marketplace 111 |
| `v05_inv` | (cidade/hora não registradas) | Marketplace 111 | Hotel 102 | Palace 109 |
| `v06_inv` | (cidade/hora não registradas) | Sport Club 104 | Foreign Ministry 112 | Stock Exchange 110 |

`v01_inv` e `v02_inv` não são listas (tela Kathmandu, sem Investigate): um
casamento espúrio com Riverfront ali é descartado.

**Provas por local (F25b):**

| Recurso | Local | Provado em | Estado |
| --- | --- | --- | --- |
| 101 | Bank | `h02` slot 1, `h04` slot 2 | desenhado |
| 102 | Hotel | `h01` slot 2, `h04` slot 0, `v04` slot 1, `v05` slot 1 | desenhado |
| 104 | Sport Club | `h01` s0, `h03` s1, `h05` s2, `v03` s2, `v06` s0 | desenhado |
| 105 | Library | `h02` s0, `v03` s1 | desenhado |
| 112 | Foreign Ministry | `h02` s2, `h03` s2, `h06` s1, `v06` s1 | desenhado |
| 107 | Harbor | nenhuma captura | [unk], sem ícone |
| 108 | Riverfront | nenhuma captura (o casamento em `v01`/`v02` não é lista) | [unk], sem ícone |

Os recursos 101..112 seguem a tabela `clue_tables.locations` do pacote (índice
+ 101), já provada para os 5 locais da F25 e agora para os 5 da F25b. A
numeração dos 12 locais com o índice da tabela do pacote é a mesma; o mapa
passa a ter 10 entradas em `INVESTIGATE_LANDMARK_BY_LOCATION`.

**Seleção (prova de que mover a seleção não muda ícone nem arte):** capturas
`c00_cairo_inv` (barra em Marketplace), `c01_cairo_inv_sel1` (barra em Stock
Exchange) e `c02_cairo_inv_sel2` (barra em Airport), todas em Cairo 9 a.m.
Região da arte (x20..155, y32..89): 0 px de diferença entre as três. Diferença
total entre `c00` e `c01`, e entre `c00` e `c02`: 2640 px cada, que são duas
barras de 120×11 (1320 px cada). Os três ícones são os mesmos nas três
capturas. Conclusão: a seleção só move a barra invertida.

**Ordem dos locais (não provada):** a lista não é ordenada por id: Cairo 9 a.m.
mostra Marketplace/Stock Exchange/Airport, Cairo 3 p.m. mostra
Library/Bank/Foreign Ministry e Cairo 9 p.m. mostra Hotel/Sport Club/Bank. A
mesma cidade muda de lista conforme a hora ou o caso; o port segue a ordem das
pistas do caso. Não há captura que prove a regra completa de ordem entre
casos diferentes: fica [unk].

**Reabertura depois de um resultado** (`q00`..`q03`, Cairo, Monday 11 a.m.):
1. `q00_inv_first`: Investigate com a lista (ícones Marketplace, Stock Exchange, Airport).
2. `q01_result`: Return no slot 0 mostra a tela do resultado: P3 com o
   testemunho "Urchin: All I know is that she changed her money to rupees. She
   had brown hair." e P4 com "Investigate" destacado.
3. `q02_city_after_result`: depois de espaço, volta à cidade com o testemunho
   em P3 (não a descrição da cidade).
4. `q03_reopen_inv`: Investigate reaberto com a lista; a barra começa em
   Marketplace (slot 0). P3 continua com o testemunho.

Divergência corrigida na F25c (§9.5c): o port desenhava `flow.city_description`
em P3 ao reabrir Investigate; agora mantém o testemunho do último resultado.
Não provado: se a barra reabre sempre no slot 0 ou mantém o último
(em `q03` o último resultado também era Marketplace, slot 0).

**Validação (F25b):** `godot --headless --path godot --script res://tests/run_tests.gd`
→ `RESULT: 676 passed, 0 failed`; `python3 -I build/f10c/compare_f10c.py` →
`RESULT: PASS (0 falha(s))`, com `investigate: diff_fora_das_mascaras=0 px` e
`investigate_icone0..2` PASS nas 3 capturas (port, Cairo e London). O snapshot
do port (seed 1986, Buenos Aires, 9 a.m.) mostra Palace, Foreign Ministry e
Sport Club; `build/f10c/port_investigate_seed1986.png` foi regerado com
`render_snapshot.gd --state investigate_blank`.

### 9.5c Investigate (F25c) — testemunho em P3 ao reabrir

**Prova:** capturas `q00`..`q03` (Cairo, Monday 11 a.m., `build/f25b/shots/`,
§9.5b). Em `q02_city_after_result` a volta à cidade mostra a testemunha
"Urchin: All I know is that she changed her money to rupees. She had brown
hair." em P3 (x=164, y=12, quebra de 132 px, como o F21). Em `q03_reopen_inv`,
com o Investigate reaberto, o P3 mostra o mesmo texto no mesmo lugar e a barra
começa em Marketplace (slot 0). A lista (ícones e nomes) é a mesma de `q00`.

**Regra do port (F25c):** o P3 do Investigate usa `city_right_panel_text`
(`flow.map_message` se houver, senão `flow.city_description`), com a quebra de
`right_panel_wrap_width` (132 px com mensagem, 128 px sem). O mesmo helper
(`_draw_right_panel`) é usado pela tela de cidade (F21), então a regra é
uma só. A mensagem é limpa só por viagem (`travel_confirm`), como antes; o
Investigate, o Escape e o retorno à cidade não mudam o estado.

**Não mudou:** regras, fluxo, som, save, RNG, lista, barra e ícones. O modo de
desfecho (`outcome_mode`, F28) continua sem P3 de descrição.

**[unk] (não provado, inalterado):** slot da barra na reabertura (o port
reabre no slot 0); se a mensagem sobrevive a um salvamento e recarga (não
capturado); mensagem com "henchman" ou "suspect_fled" no P3 do Investigate
(a regra é a mesma, mas não há captura desses casos).

**Validação (F25c):** `godot --headless --path godot --script res://tests/run_tests.gd`
→ `RESULT: 692 passed, 0 failed` (16 checagens `F25c`, incluindo
`_test_f25c_investigate_testimony`); `python3 -I build/f10c/compare_f10c.py` →
`RESULT: PASS (0 falha(s))` com `city` e `investigate*` PASS. O compare não
ganhou caso novo: a captura `q03` não tem seed/caso registrado que o port
reproduza com o snapshot `seed1986` (que é Buenos Aires).

### 9.6 Mandado (F26) — geometria medida nas capturas `12_warrant_blank` e `20_warrant_computed`

**Método:** mesma medição das §9.4 e §9.5 (cores exatas: preto (0,0,0), cinza
(170,170,170), ciano (0,170,170), magenta (170,0,170)), 320×200 a 1×, origem no
canto superior esquerdo. Capturas: `build/f11/warrant_shots/12_warrant_blank.png`
(CAIRO, Monday 9 a.m., campos vazios, seleção em SEX), `13`–`18` (seleção em cada
campo e em `---COMPUTE---`, sem computar), `19_warrant_result` e
`20_warrant_computed` (CAIRO, Monday 12 p.m., resultado; idênticas entre si) e
`21_city_after_warrant.png` (volta à cidade, P4 com "Visit Interpol" destacado).
A sinalização de seleção foi medida por linhas com 124 px brancos contínuos em
x168..291, para não confundir com texto branco.

**Correção à §9.1:** na captura `12_warrant_blank` o P4 **não** tem destaque
(nenhuma linha branca contínua em x168..291, y150..195). O destaque de "Visit
Interpol" aparece só nos estados de resultado (19, 20, 21).

| Elemento | Medida (1×) | Prova |
| --- | --- | --- |
| Chrome e cabeçalho da cidade | igual a §1 e §5 (CAIRO / "Monday, 9 a.m." em x=88, y=7 e 18) | todas as 6 capturas |
| Terminal (P2) | textura de teclado/moldura `1001` (136×164) em (20,32); acima de y=151 é preta; a textura não tem papel | igual pixel a pixel à captura 12 fora do papel (x28..147, y123..153) |
| Papel branco | x28..147 (120 px), **topo = y da 1ª linha de texto − 11**, base y=153 | 12: 1 linha, topo 123; 20: 8 linhas, topo 53; sign-on (§3, 3 linhas) topo 103 |
| Linhas do papel | origem x=30; cap-top `134 − 10·(n−1−k)` (última linha em y=134, passo 10) | 12: "READY." em y134; 20: cap-tops 64,74,84,(94 em branco),104,114,124,134 |
| Linha de entrada | cursor preto em (30,144): topo x31..36 em y=144, laterais x30..31 e x36..37 em y=145..153, barra central x33..34 em y=146..153 (o mesmo cursor de §3, sem texto digitado) | 12 e 20 iguais nas linhas 144..153 em x30..37 |
| Título "CRIME COMPUTER" | texto branco, origem x=170 (ink), cap-top y=12; ocupa x170..263, y12..18 | 12 e 20 (bbox idêntica) |
| Campos em P3 | cap-top `45 + 11·i` para i=0..4 (SEX 45, HOBBY 56, HAIR 67, FEATURE 78, AUTO 89); origem x=170; sem `---` quando vazio | 12 (vazio) e 20 (com valores: "SEX: female", "HOBBY: mt. climbing", ...) |
| Linha 5 | em branco (y=100) | 12 e 20 |
| `---COMPUTE---` | linha 6: cap-top y=111, origem x=170 | 12, 18 e 20 |
| Barra de campo | 124×11 em x168..291, y=44+11·i (campo) e y=110 (COMPUTE); texto preto dentro | 13–18 (barra em cada linha, uma por vez); 12 (SEX em y44..54) |
| Sem barra de campo com resultado | P3 sem linha branca contínua depois de computar | 19, 20 |
| P4 | menu normal (§5); "Visit Interpol" com barra 168..291 × 184..194 **só** depois de computar | 12–18 sem barra; 19, 20, 21 com barra |

**Textos (proveniência):** "READY." (`warrant_ready`, offset 0x04B3 = 1203 da
imagem `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN`, seguido de "Suspect:" em 0x04BB);
"CRIME COMPUTER" (`warrant_title`, offset 0x02E4 = 740, junto com "SEX: " e
"HOBBY: "); "Suspect:" (`warrant_suspect`); "You now have a warrant to arrest:"
(`warrant_issued`); "---COMPUTE---" (`menu_compute`). Os offsets foram achados
por busca de bytes na imagem sem relocação (base 0, §9.4), não por decompilação;
a pergunta era de texto, não de lógica.

**Quebra do papel:** a captura 20 quebra "You now have a / warrant to / arrest:"
e "Katherine Drib" fica numa linha. Com a largura de quebra do port
(`WARRANT_WRAP_WIDTH`, regra gulosa de F10a §7: a linha quebra quando o candidato
atinge a largura), a prova dá 90 ≤ W < 115 px: "You now have a" tem 90 px e
"warrant to arrest:" tem ≥ 115 px. O port usa 104, dentro desse intervalo.
O valor exato é [unk].

**Não medido / [unk]:**
- Quantas linhas o papel aceita antes de rolar: só há 1 linha (captura 12) e 8
  linhas (captura 20). O port desenha até 10 linhas (topo y=33) e descarta as
  mais antigas acima disso; a rolagem real não está provada.
- Nome do suspeito com mais de 104 px (quebra em 2 linhas): não há captura.
- Mensagem sem mandado (`warrant_none`/`warrant_suspects`) e mensagem de
  eliminação: não entram nesta fatia. No port elas aparecem no papel como
  linhas do fluxo; com 10 nomes o cabeçalho "Suspects:" sai pelo topo. A
  correção é da F27 (`build/f18/dosbox_nowarrant/`).
- O marcador do P4 quando o resultado é a mensagem sem mandado: não medido.
- Sinalização de seleção de campo com o foco no P4: não há captura com o foco
  nos dois ao mesmo tempo; o port mostra a barra só durante a edição.

**Validação (F26):** `godot --headless --path godot --script res://tests/run_tests.gd`
→ `RESULT: 666 passed, 0 failed` (inclui `_test_f26_warrant_layout`, 8
checagens); `python3 -I build/f10c/compare_f10c.py` → `RESULT: PASS (0 falha(s))`
com `warrant_blank: diff_fora_das_mascaras=14 px` e `warrant_result: 19 px`
(tolerância 32), e as checagens `warrant_*` (título, papel, overflow, marcador,
barras e P4) PASS nas duas capturas. Os demais casos (`title`, `sign_on`,
`assignment`, `city`, `travel`, `investigate`) mantêm os números anteriores.

### 9.7 Mensagem sem mandado (F27): ramos do COMPUTE e papel com 11 linhas

**Método:** decompilação REA da rotina do computador de mandados. Imagem
`assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN`, envelope `build/rea/1986_wrapped.exe`
gerado com `tools/mz_wrap.py --private-offset 0x6660`, snapshot
`build/rea/1986_snapshot.json`. Endereço de análise do REA = offset na imagem +
0x10000 (entrada `0x100d0` da imagem = `0x200d0` na análise). A rotina é `0x2034c`
(imagem `0x1034c`). Texto impresso por `0x20588` (imprime a string até NUL em BX);
fim de linha por `0x205f6`. Capturas: DOSBox
`build/f18/dosbox_nowarrant/02_interpol_compute_blank.png` (Cairo, 12 p.m., campos
vazios, 10 suspeitos) e `03_after_return.png`. O ramo depende do número de
suspeitos que batem, como em `compute_warrant` do port: 0 → resultado 1,
1 → resultado 2, 2 ou mais → resultado 3.

| Ramo (imagem) | Texto impresso (string na imagem) | Prova |
| --- | --- | --- |
| 0 suspeitos (`0x104d8`, `MOV BX,0x457`) | "The information provided eliminates all possible suspects!" (0x0457); depois `JMP` ao fim | asm `0x204d8`–`0x204de`; sem captura |
| 1 suspeito (`0x104b3`–`0x104d3`) | "Suspect:" (0x04BB), nome, `\r` (0x04DB = "\rYou now have a warrant to arrest:\r"), nome | F26 §9.6 (captura 20) |
| 2 ou mais (`0x104e0`–`0x104fb`) | "Wait...\r" + código `0xB8` (0x04D1), "Suspects:" (0x04C6), um nome por linha | asm `0x204e0`–`0x204e9` e `0x204ec`–`0x204f9`; captura 02 |

- **"No warrant has been issued." (0x0495) não tem referência na imagem:** a busca
  dos bytes `95 04` em todo o `CARMEN_UNPACKED.BIN` não acha nenhuma ocorrência.
  Nenhum ramo imprime essa frase. Ela sai do port.
- "Wait..." fica antes de "Suspects:" no papel. A captura 02 mostra 11 linhas
  (cap-top 34, 44, ..., 134). Com "READY." e "Wait..." (13 linhas) as duas primeiras
  saem pelo topo. O papel encosta na moldura de P2 (y=32, preta), e a tinta de
  topo fica em y=33: o papel comporta 11 linhas, não 10 como estava em F26.
- "READY." não é impresso dentro do ramo: é a primeira linha do papel, a mesma
  das capturas 12 e 20. Por isso aparece antes da mensagem no port e sai pelo topo
  quando há 12 ou mais linhas.
- O código `0xB8` (dentro de "Wait...\r\xb8" e de outros registros) é tratado pela
  rotina de impressão como controle, não como glifo. O port não o desenha e não
  emula a pausa; o timing não foi medido ([unk]).

**Geometria (captura 02, 1×):** moldura de P2 preta em y=32; papel cinza de y=33
a y=153 (x=28..147); cap-tops 34, 44, ..., 134 (11 linhas, passo 10, x=30); cursor
de entrada em y=144..153 (mesma posição da §9.6; não é linha de texto); P4 com
"Visit Interpol" destacado (barra 184..194); P3 sem barra de campo com resultado.

**Nome do sexto suspeito (corrigido na F27):** a captura 02 mostra "Scar Graynolt"
(13 caracteres). A causa estava no descompactador (`tools/unpack_carmen.py`, cópia
de literais). O stub (`assets/originals/1986/CARMEN.EXE`, código
em `0x6860+`, trecho `0x7c`–`0x96`) lê o cabeçalho de cópia com DF=1: `rep movs` a
partir de `si-3`, de modo que o bloco é `[si-2-count, si-3]` e o byte `x = si-3`
entra na imagem. O descompactador usava `[si-3-count, si-4]`. As duas leituras
decodificam o fluxo inteiro (65 comandos, termina em `0xffff`), então a prova veio
de outras medidas (abaixo). A correção muda 64 bytes da imagem de 80431. Dois deles
são o `0xb0` (cabeçalho de fill) que sobrava na fronteira do bloco em `0x1b1`,
`0x2e0`, `0x89`, `0x3a2` e `0x520`, e o `0xb0` em `0x100cf`, que deveria ser
padding. Mudam também `0x13a22` (`00` → `c3`, RET no código) e outros bytes de dados entre
`0x75a` e `0xd7e` (quais glifos eles tocam não foi medido). Provas:
- **Experimento de byte (DOSBox):** a cópia de `build/f11/packed_probe_warrant`
  com o byte bruto `0x429` (x do nome) trocado de `t` para `Q` mostra `Scar
  GraynolQ` na tela (`build/f27/dump/out_q/02_interpol_compute_blank.png`). Logo o
  13º caractere da tela sai do byte `x` do stub, no endereço de imagem `0x2c1`.
- **Alinhamento:** com o bloco corrigido, `READY.` fica em 1203 (`0x4b3`),
  `Carmen Sandiego` em 468, `CRIME COMPUTER` em 740 e `Suspects:` em 1222, iguais
  aos endereços que o REA, o pacote e as capturas já usavam. O REA na imagem nova
  mantém as referências de §9.7 (`0x204b3`, `0x204c7`, `0x204d8`, `0x204e0`, `0x204e6`).
- **Verificação de relocação:** o descompactador exige que os alvos de relocação
  sejam zero; a imagem nova passa (`relocations=3 all-zero`).
- **Golden:** `godot/tests/run_tests.gd` tinha o SHA-256 da imagem anterior
  (`f2214cd8…`); agora é `ce7a94ab…`, com a explicação no próprio teste.

**Validação (F27, depois da correção):** runner `godot --headless --path godot --script
res://tests/run_tests.gd` → `RESULT: 670 passed, 0 failed` (inclui as checagens F27 do
papel de 11 linhas, do "Wait...", da ausência de "No warrant" e do sexto suspeito).
F10c `python3 -I build/f10c/compare_f10c.py` → `RESULT: PASS (0 falha(s))`. O caso
`warrant_message` passou de 59 px para **0 px**, com a máscara só no cabeçalho da
cidade (sem máscara nova). Os demais casos têm o mesmo número de antes: title 20,
sign_on 15, assignment 14, city 12, travel 0, investigate 12, warrant_blank 14,
warrant_result 19 px. Os 25 px de glifos em P2 e os 9 px em P4 vinham dos bytes de dados corrompidos
pela decodificação antiga; o efeito fechou em 0 px, e não foi preciso mudar desenho.

**Pendências (não bloqueiam F27):** o ramo de eliminação (0 suspeitos) não tem
captura própria, e a pausa do código `0xB8` (timing) não foi medida. Os unpackers
de 1990 e 1992 (`tools/unpack_carmen_enhanced.py`, `tools/unpack_carmen_deluxe.py`)
têm código próprio e não foram revisados quanto à mesma cópia com `si-3`; isso é
tarefa separada e não afeta o 1986.

### 9.8 Desfecho e epílogo (F28) — etapas, arte e geometria medidas nas capturas `25_*` e `26_*`

**Método:** (1) correspondência exata de pixel (paleta CGA) entre cada captura
e os recursos do pacote local (`godot/assets/generated/resources/`, por
`resources.json`): a JAIL e as figuras, a perseguição e os ícones. (2) Medição
de linhas de tinta por cor exata (cinza 170) no P3 e no papel. (3) Ordem das
etapas pela decompilação de `city_map_investigate` (0x11aaa, `assets/extracted/1986/ghidra-named`)
e de `case_success_epilogue` (0x1145f). Confirmação pelo REA:
`rea function build/rea/1986_wrapped.exe 0x21aaa --snapshot build/rea/1986_snapshot.json
--provider ghidra` (endereço observado pelo REA = referência + 0x10000; a busca
`rea search ... --kind procedures` deu `entry` em 0x200d0). O pseudocódigo do REA
usa nomes `FUN_`; confirmou as constantes `0x192` (suspeito do mandado), `0x1b0`
(suspeito real), `0x6c` (ponteiro do sprite da prisão) e `0x1c8` (Carmen), e a
ordem das chamadas.

**Ordem da prisão (provada por código e capturas):** em `city_map_investigate`,
ao chegar ao esconderijo: (a) limpa o P2 para a arte e chama `draw_text` com
"There goes the suspect!"; (b) `fill_rect` limpa o painel (quadros em branco);
(c) intro de perseguição (`play_intro_script`); (d) `decompress_sprite` +
`blit_widget` com o sprite de `0x6c` (JAIL). Os ramos de suspeito certo, errado
e sem mandado partem **depois** de (d); por isso a JAIL vale para todas as
prisões, não só para o sucesso. A rotina de timeout (0x11314) é outra e não
passa por (a)–(d).

**Mapa captura → etapa:**

| Captura | Etapa do original | Geometria e prova |
| --- | --- | --- |
| `25_arrest_outcome`, `25_outcome_0`, `25_outcome_1` | (a) "There goes the suspect!" em P3; P2 é o mapa do Investigate sem seleção; P4 é o menu normal sem destaque | frase em x=168, cap-tops **99** e **109** (“There goes the” / “suspect!”), quebra 128; P3 de y=4 a 145 (`_carve_panel` 160,4,140,142); P3 ~0 px de diferença com o port |
| `25_outcome_2` | (c) perseguição, quadro 1 | sprite **2008** (80×68) em **(160,78)**; os cantos inferiores de P3 (y140–145, insets 6,3,2,1,1,1) ficam brancos por cima do sprite (14 px, exatamente os insets) |
| `25_outcome_3`, `25_outcome_6` | P3 em branco entre quadros | [unk] tempo entre quadros; não é estado do port |
| `25_outcome_4`, `25_outcome_5`, `26_epilogue_0` | outros quadros da perseguição: 2013 (56×32) em (212,98) e (196,98), 2015 em (232,130), 2019 em (216,130), 2020 (40×48) em (168,85), 2021 (52×13) em (160,133) | [unk] ordem e tempo dos quadros; 25_4 tem sprite cortado na borda e não casa com nenhum recurso |
| `25_outcome_7`, `26_epilogue_1`, `26_epilogue_2` | (d) JAIL | arte **2026** (100×125) em **(180,12)**; figuras **2027** (52×37) em **(204,82)**; exato, exceto onde as figuras cobrem a arte |
| `26_epilogue_3` | transição JAIL → papel | [unk] (lado esquerdo sem a arte do P2; não medido) |
| `26_epilogue_4`, `26_epilogue_5`, `26_epilogue_6`, `26_epilogue_7`, `26_epilogue_8` | papel do epílogo: intro 1 ("Thanks to your help…"), intro 2 ("…had the loot…"), frase de Interpol + promoção; rolagem | papel com a regra de linhas abaixo; figura **2028** (52×16) em **(204,103)** sobre a 2027, presente em 26_4, 26_5, 26_6, 26_7, 26_8 e 26_10 e ausente em 25_7, 26_0, 26_2 e 26_3; `26_epilogue_6` (espera "Press any key") confere 0 px em P3 e P4 com o port |
| `26_epilogue_9` | Hall da Fama (roster) em tela cheia | F30 (fora de F28); o port ainda usa o quadro antigo para essa página |
| `26_epilogue_10` | promoção pós-roster: "Good job, <nome>, you have earned a promotion! Your new rank is: <rank>." + "Three cases until your next promotion."; caixa "Press any key / to continue." | P3/P4 0 px com o port; últimas linhas em cap-top 114, 124, 134 |
| `26_epilogue_11` | próximo caso (Y/N) | F29 (fora de F28) |

**Regra de linhas do papel do epílogo (provada pelas capturas):** cada `\r` fecha
uma linha; `¸` (espera) não gera linha; um `\r` sobre linha vazia gera uma
linha em branco; não há linha em branco no topo; a última linha tem cap-top
134 e o cursor fica em (30,144); o papel mostra no máximo 11 linhas (a mais
antiga sai); largura 104 px (mesma do mandado, F26). Provas: `26_6` tem linha
em branco entre "…apprehended Katherine Drib." e "Katherine Drib had the loot";
`26_7` tem linha em branco entre "…residents of Cairo." e "We here at Interpol";
`26_10` tem linha em branco entre "Sleuth." e "Three cases". O roster (limpa o
papel) separa as páginas antes e depois.

**Caixa de espera:** "Press any key" e "to continue." centradas em x=230 (P4),
cap-tops **163** e **173** (`26_6`, `26_10`; ink x188–271).

**Não provado / [unk]:**
1. **Quebra de "Your new rank is:": resolvido em F29b.** O papel do terminal usa
   `print_wrapped_text` com largura 108 (§7); a frase cabe em uma linha e "Three
   cases / until your next / promotion." quebra como na captura. **Resolvido em
   F32:** o cap-top 34 extra não era do refluxo, e sim do nome. A captura `26_10`
   foi feita com "test"; o snapshot `epilogue_promotion` usava "DETECTIVE", e o nome
   longo faz a frase ocupar 4 linhas e empurra o papel uma linha para cima (`[34, 44,
   54, 64, 84, 94, 114, 124, 134]`). Com "test" o papel tem 10 linhas, cap-tops
   `[44, 54, 64, 84, 94, 114, 124, 134]`, iguais à captura; o F10c checa esses
   cap-tops completos. Refluxo com nomes longos continua sem captura (fora da F32).
2. **Tempo e animação:** pausas (`wait_animation_done`, `0x24`, `0x168`), som,
   rolagem do papel e os quadros intermediários da perseguição não foram
   medidos. O port avança cada etapa com uma tecla; cada etapa é um quadro.
3. **Outros desfechos:** timeout (0x11314, sem captura), suspeito errado, sem
   mandado e Carmen usam a mesma prisão (JAIL comprovada no código), mas o texto
   do papel e a P3 desses ramos não têm captura. O port mostra a mesma tela para
   eles; a diferença fica [unk].
4. **Ramo sem promoção** (`rank_same`): o texto depois do roster não foi capturado.
   O port usa a mesma página (mensagem de rank + contagem); [unk].
5. **Semântica da figura 2028:** a presença é provada por pixel; o que ela
   representa no original não é.
6. **Ícones dos locais sem prova** (Bank, Hotel, Library…, F25): o P2 do desfecho
   mostra a lista sem ícone nesses locais, como já ocorre no Investigate.

**Diagnóstico F31 (562 px do P2, §9.10):** não reproduz. Três renderizações de
`outcome`, `outcome_chase` e `outcome_jail` (seed 1986, `render_snapshot.gd`, com
`xvfb-run -a` e no display `:1`) dão os mesmos hashes entre si e iguais aos
gravados em `build/f28` (0 px de diferença na região x29–146, y102–123 e no
quadro inteiro). Os ícones de P2 são os recursos 101 (Bank), 102 (Hotel) e 105
(Library), casados pixel a pixel com `build/f25b/match_icons.py` (0 px de erro;
segunda melhor casa com 103 px ou mais). Não houve regressão a corrigir: nenhum
arquivo foi regerado. Causa do 562 px antigo: [unk] (a observação de §9.10 não
tem hash nem ambiente registrados). A captura `25_outcome_*` é de Londres (outro
caso); o F10c mascara o P2 por isso, e a prova do ícone vale por casamento com
o recurso (Museum 103, Palace 109 e Airport 106 em `25_outcome_0`, 2 e 7).
Falta: captura do desfecho com os mesmos locais de seed 1986 (ou fixture de
Londres) para comparar o P2 inteiro; sem ela o P2 fica [unk] como comparação.

### 9.9 Próximo caso (F29) — pergunta no papel do terminal (`26_epilogue_11`)

**Método:** mesma medição da §9.8 (cores exatas: preto (0,0,0), branco (170,170,170)
no P3/P4; `build/f10c/compare_f10c.py` para as linhas do papel). Textos do pacote
(`godot/assets/generated/data/program.json`, `tools/build_resource_pack.py`):
`next_case_prefix` = `"\rReady for your next case, "`, `next_case_suffix` =
`"?\r\r(Y/N)\r"`. Ordem das chamadas (§9.8, decompilação de `case_success_epilogue`
0x1145f e `end_case_prompt` 0x11942): `show_roster_screen` → mensagem de rank e
contagem → `wait_press_any_key` → `end_case_prompt`, que imprime prefixo, nome e
sufixo **sem** `reset_text_screen`. Portanto a pergunta continua o papel do epílogo.
`prompt_yes_no` (0x11357) lê com `read_line` e aceita `Y`/`N` (maiúsculo ou
minúsculo); qualquer outra tecla chama `play_sound` + `erase_last_char`.

**Captura `26_epilogue_11` (Londres, terça 6 p.m.) — o que é provado:**

| Região | Medida | Prova |
| --- | --- | --- |
| P3 (x160–299, y4–145) | JAIL (2026) + figura 2028 presentes; **0 px** de diferença com `26_epilogue_10` | comparação de pixel |
| Cabeçalho (x20–156, y4–28) | “LONDON / Tuesday, 6 p.m.” | captura |
| Terminal (x0–159, y148–199) | 0 px de diferença com `26_epilogue_10` | comparação de pixel |
| P4 (x160–299, y150–195) | menu normal (“See connections / Depart by plane / Investigate / Visit Interpol”), **sem** destaque e **sem** a caixa “Press any key / to continue.”; barras brancas só nas bordas y146–149 e y196–199 | comparação com `26_epilogue_10` (996 px diferentes) |
| Papel (origem x=30, passo 10) | cap-tops **34** “Your new rank is:”, **44** “Sleuth.”, **54** em branco, **64** “Three cases”, **74** “until your next”, **84** “promotion.”, **94** em branco, **104** “Ready for your”, **114** “next case, <nome>?”, **124** em branco, **134** “(Y/N)” | `paper_cap_tops` (34…134) |
| Cursor de entrada | em (30,144), bandas y144–149, x30–37 | captura |
| Largura | tinta de x30 a x132 (99 px); cabe na largura 104 (F26) | medição |

**Regra do papel (§9.8) aplicada:** a pergunta entra como última página; o `\r`
inicial gera a linha em branco em 94 e o `\r\r` do sufixo gera a em branco em 124.
O papel mostra 11 linhas (34 a 134); as linhas anteriores já saíram pelo topo.
O nome muda a quebra: com “test” (nome da captura) a pergunta ocupa 2 linhas
(“next case, test?”); com “DETECTIVE” ocupa 3 linhas (“next case,” / “DETECTIVE?”)
e empurra o papel uma linha. O snapshot `next_case` usa “test” pelo mesmo motivo.

**Mudança no port (F29):** `_draw_next_case` reutiliza `_draw_outcome_transcript(true)`:
chrome, cabeçalho, terminal, papel de 11 linhas, JAIL com 2028 em P3 e P4 com o
menu sem destaque. A caixa modal x26–293 y48–151 e os botões Y/N desenhados saíram
(sem prova na origem). A entrada continua por tecla Y/N (sem eco nem som, como
antes; ver pré-requisitos abaixo).

**Não provado / [unk]:**
1. **Quebra de “Your new rank is:”: resolvido em F29b.** (Em F32, o cap-top 34 extra
   do epílogo de promoção foi atribuído ao nome "DETECTIVE" no snapshot, não ao refluxo;
   ver §9.8.) Com a largura 108 do papel
   (§7) a frase cabe em uma linha (tinta x30–132 em y34–40) e o papel tem cap-tops
   34, 44, 64, 74, 84, 104, 114, 134, iguais à captura. A decisão anterior de manter
   104 e mascarar y34–51 foi revogada; no F10c `next_case` não tem mais essa máscara.
2. **Eco da tecla e linha extra:** `read_line` (0x1062f) não foi provado (se Return
   é preciso e se a tecla aparece no papel). Enquanto isso o port não desenha eco.
3. **Tecla inválida:** beep e `erase_last_char` sem captura; o port não toca som nem
   muda a tela em tecla inválida, como antes.
4. **Toque:** os retângulos de toque Y/N ficam como estão (auditoria de entrada é
   F23/F9).
5. **Nomes com outras larguras:** não medidos; a quebra depende do nome.

### 9.10 Roster “Acme Detective Roster” (F30) — `26_epilogue_9`

**Método:** cores exatas por leitura de pixel da captura (preto (0,0,0), cinza
(170,170,170), magenta (170,0,170)); medidas em 1×, origem no canto superior
esquerdo. Textos: `assets/extracted/1986/strings/unpacked-strings.tsv` e pacote
(`tools/build_resource_pack.py`, chaves `roster_*`). Lógica: decompilação já
registrada em `assets/extracted/1986/ghidra-named/functions/` (refinação da F30, 03/11/2026).

**Origem (provado):**

- Título “Acme Detective Roster” em 0x0E2AC; rótulos “Name:” 0x0E287, “Rank:”
  0x0E2A6, “Cases:” 0x0E21E e “Press any key to continue.” 0x0E203 (todos na
  imagem descompactada). “INTERPOL ROSTER” não existe no pacote nem no EXE: era
  texto do port e saiu (lacuna 3 da §9.2 resolvida).
- `show_roster_screen` (0x119c5): zera 0x74, `widget_init`,
  `draw_detective_roster`, texto “Press any key to continue.”, espera uma tecla,
  `widget_commit_hide`.
- `draw_detective_roster` (0x111cf): quatro chamadas a `draw_roster_divider`
  (0x112f6) = título e três cabeçalhos sublinhados em magenta; depois, para cada
  detetive de `[0xde6a]`, na ordem do arquivo: nome, rank por `string_table_get`
  (pelos casos resolvidos) e casos por `itoa` + `draw_wrapped_text`; passo vertical
  `[0xdf9d]` = 11 px.
- Chamada em `case_success_epilogue` (0x1145f), **depois** de copiar o detetive
  para o slot do roster e de `save_roster_files`: a contagem já inclui o caso
  recém-resolvido. Só o desfecho com sucesso mostra esta página (a Carmen, 0x1138a, não).
- `DETECTIV.DAT` = 0x120 bytes = contador (2) + 13 registros de 0x16: no máximo 13
  linhas (derivado; 13 linhas terminam em y≈179).

**Geometria medida em `26_epilogue_9`:**

| Elemento | Medida | Prova |
| --- | --- | --- |
| Fundo | preto fora da moldura; interior preto x20–299, y4–195 | varredura por cor |
| Moldura | cinza: faixas y0–3 e y196–199 (x16–303); laterais x16–19 e x300–303 | varredura |
| Cantos | recorte por linha (esquerda; direita espelhada em x = 319 − x; topo e base espelhados em y): y4 x16–25; y5 x16–22; y6 x16–21; y7–9 x16–20; y10 em diante x16–19 | varredura |
| Título | “Acme Detective Roster”: origem x=92 (centro 160, advance 136), cap-top y=7 | banda y7–13 |
| Sublinhado do título | magenta, x92–227, y16–17 | varredura magenta |
| Cabeçalhos | “Name:” x=32, “Rank:” x=144, “Cases:” x=248; cap-top y=21 | banda y21–27 |
| Sublinhados dos cabeçalhos | magenta, y30–31: x32–67, x144–179, x248–287 (larguras 36, 36, 40; não seguem uma regra única com o advance, por isso são medidas fixas) | varredura magenta |
| Linhas | i = 0..12 (até 13 registros): cap-top 36 + 11·i; nome x=32; rank x=144; contagem x=265 (1 dígito, tinta x265–270) | bandas |
| Rodapé | “Press any key to continue.”: origem x=80 (centro 160, advance 160; tinta x80–238), cap-top y=183 | banda y183–191 |

**Fixture da captura** (`render_snapshot`, estado `roster`): 11 registros na
ordem do arquivo: nicholas (Rookie, 0), gregory (Sleuth, 1), em, slayerfan, Slayer,
1234, 123123, Latis, Rafal, est (Rookie, 0), test (Sleuth, 1). O detetive do caso é
“test”, último registro, com 0 casos antes do caso e 1 depois.

**Port (F30):** `OUTCOME_PAGE_ROSTER` é o marcador da página (sentinela não
imprimível em `outcome_pages`, sem texto), `get_roster_lines()` devolve registros
(nome, rank, casos) no máximo 13, e `_draw_roster_screen` desenha a tela cheia
(moldura por linha, textos do pacote). A ordem rank → roster → promoção não mudou.

**Validação:**

- `build/f30/roster_seed1986.png` × `26_epilogue_9.png`: **0 px** de diferença, sem máscara.
- F10c: caso `roster` `PASS` (0 px, cores CGA) e 14 verificações de geometria
  (faixas magenta y16/y30, sublinhados em x, cap-tops 7/21/36+11·i/183, colunas
  32/144/265, rodapé 80–238, moldura e cantos) `PASS`.
- Re-renderização de F28/F29 com o código novo: `epilogue_text`, `epilogue_promotion`
  e `next_case` iguais aos snapshots gravados (0 px).
- Runner: 711 passed, 0 failed (698 antes da F30; +13 testes da F30).

**[unk] (não entra no port além do provado):**

1. **Contagem com 2 ou mais dígitos:** só há captura com 1 dígito. O port usa x=265
   para qualquer contagem. Pré-requisito: captura de um detetive com ≥10 casos, ou
   decompilar `draw_wrapped_text` (0x13133) e os endereços 0xdfa3/0xdfbb/0xdfc3.
2. **Roster com mais de 13 registros** em `detective_sign_on` (0x116bb): não provado.
   O port só limita o desenho a 13 linhas; sign-on e save não mudam.
3. **Hall da Fama** (0x11a00, “Interpol Detective Hall of Fame”, duas colunas por
   `draw_hall_of_fame`, 0x11281; “The Hall of Fame is empty.” se vazio): tela
   diferente do roster, sem captura. Fora da F30 (candidata a F30b). As teclas de
   função que abrem roster e Hall da Fama no `city_loop` (`poll_keyboard`, 0x127ee)
   também não estão provadas.
4. **Menu de exclusão** (CTRL-D, `detective_roster_menu` 0x110dc): fora de escopo.
5. **Nomes longos:** a largura do nome não foi medida; o port não trunca.
6. **Saves antigos:** um desfecho salvo antes da F30 com o texto “INTERPOL ROSTER”
   na lista de páginas não é convertido; o texto aparece como papel comum.

**Observação fora da F30 (não corrigida):** os snapshots gravados
`build/f28/outcome_seed1986.png`, `outcome_chase_seed1986.png` e
`outcome_jail_seed1986.png` diferem em 562 px de uma re-renderização com o código
atual, na região x29–146, y102–123 (ícones de local em P2). A mesma re-renderização
com o código anterior à F30 (cópia temporária) dá o mesmo resultado, e trocar o
pacote também não muda nada; a diferença já existia antes da F30. O F10c não
compara P2 nesses casos (máscara), por isso segue `PASS`.

### 9.11 Teclas do roster, Hall da Fama e menu CTRL-D (F30b-1)

**Método:** (a) REA 6.7.0 sobre `build/rea/1986_wrapped.exe` com
`build/rea/1986_snapshot.json`, endereços REA = named + `0x10000`; só assembly
(`normalized_result.assembly`), sem pseudocódigo. (b) Captura DOSBox 0.74-3 com
`tools/capture_roster_1986.py` (reusa o driver de `tools/capture_dosbox_1986.py`):
cada cena roda numa instância nova sobre uma **cópia** de `assets/originals/1986/` no diretório
temporário; `assets/originals/1986/` do repositório não é escrito (hashes iguais antes e depois,
campo `wiwics_unchanged` do manifest). (c) Medidas por leitura de pixel
(`build/f30b1/measure.py`); cores exatas preto, cinza 170 e magenta (170,0,170).
Saídas: `assets/extracted/1986/captures/roster/` (ignorado) com `manifest.json` (SHA-256 em
duas execuções). Quatro fixtures alteram só a cópia (`HALLFAME.DAT` ou
`DETECTIV.DAT`), descritos no campo `fixture` do manifest.

**Origem das teclas (provado):**

| Tecla | Código (AL) | Efeito | Prova |
| --- | --- | --- | --- |
| Ctrl-D | `0x04` | `detective_roster_menu` (0x210dc) | [asm] `poll_keyboard` 0x227ee; [cap] `ctrl_d_menu` |
| Ctrl-F | `0x06` | `show_hall_of_fame_screen` (0x21a00) | [asm] 0x227ee; [cap] `hall_empty`, `hall_names` |
| Ctrl-L | `0x0C` | `show_roster_screen` (0x219c5) | [asm] 0x227ee; [cap] `roster_current`, `roster_two_digits`, `roster_long_name` |
| Ctrl-Q | `0x11` | encerra (já em §2.1) | [asm] `decode_key_event` 0x227dd |
| Ctrl-R | `0x12` | volta a `run_game_session` (já em §2.1) | [asm] |
| Tab `0x09`, Ctrl-S `0x13`, Ctrl-V `0x16` | — | ramos em `poll_keyboard` (0x22838, 0x2285c, 0x22833); não tratados aqui | [asm]; fora da F30b-1 |

Condição: `poll_keyboard` só despacha essas teclas com `[0x74] > 0` (a cidade);
com `[0x74] < 0` (sign-on/título) a tecla vai a `run_game_session`, e com `[0x74] = 0`
é ignorada [asm 0x227f9–0x22800]. Todas as capturas de Ctrl-F/L/D foram feitas na
cidade. Ctrl-F/L/D no título: [asm] apenas.

**Telas (provado):**

- Hall (0x21a00): zera `[0x74]`; desenha título e sublinhado (0x21281, texto em
  0xE24C); se `[0xdfd1] == 0`, desenha “The Hall of Fame is empty.” (0xE26C); depois
  “Press any key to continue.” (0xE203) e espera **qualquer tecla** (0x28A8 até
  `AX≠0`). Entradas: nomes de 20 bytes a partir de `[0xdfd3]`, `[0xdfd1]` = contagem;
  coluna esquerda e direita; linha `i>>1` com passo 11 px [asm 0x21281].
- Roster (0x219c5 → desenho 0x211cf): zera `[0x74]`; título “Acme Detective Roster”
  e 4 sublinhados magenta; uma linha por registro, na ordem do arquivo; nome em
  x=`[0xdfbb]`, rank em x=`[0xdfc3]` (tabela por casos), contagem em x=`[0xdfa3]`
  (`itoa` + `draw_wrapped_text`); passo `[0xdf9d]` = 11 px; rodapé e tecla
  qualquer [asm 0x219c5].
- Menu CTRL-D (0x210dc, linear; REA 17/11/2026): sem registros, desenha o roster,
  a mensagem 0xE28D "No detectives to delete!" centrada na página (rect `0x22`) e o
  rodapé 0xE203; qualquer tecla sai (0x28a8). Com registros: desenha o roster,
  rodapé 0xE225 “Use (ENTER) to delete, (ESC) to abort.”, força a seleção em 1 e
  destaca a 1ª linha (`0x2115c`–`0x21161`). `ESC` (0x1B) sai [asm 0x2116B]. A
  seleção é `0x234dc` (IP 0x34dc): ENTER 0x0D confirma (índice 1-based),
  ↑/←/`<` (0x3C) sobem, ↓/→/`>` (0x3E)/espaço (0x20) descem, setas por AH
  48/4B/4D/50, wrap circular, pula registros com `'~'`; `<`/`>` vêm do mouse
  (`0x228e1`). O destaque
  é `0x23548` → `0x2358e` → `0x232b1` (XOR 0x0F): barra y35..45, x28..291
  (DS:0xdf99 = {35,14,11,132}, x×2), sem redesenho do roster. `0x225b4` **só
  pisca** (6 ciclos); a remoção é inline em `0x210dc` (`0x21180`–`0x211a4`):
  count−1, `REP MOVSB`, redesenha e grava `DETECTIV.DAT` + `HALLFAME.DAT` na hora
  (`0x2198e`), sem repor o destaque. Mouse e KP-Enter ficam `[unk]`.

**Limite de registros e sign-on (provado):**

- `DETECTIV.DAT` tem 288 bytes = 2 + 13 × 0x16; o sign-on (0x216bb) recusa um
  14º registro: `CMP SI,0x0D / JC` (0x2178F) e, com 13, mostra a mensagem 0xE7C0 e
  volta ao prompt (0x16C7). [asm] + [cap] `signon_roster_full` (fixture: contagem
  13). Logo **não existe roster com 14+ registros pelo fluxo do jogo**; a lacuna 2 da
  §9.10 fica fechada pela recusa, e a captura de “14+” é impossível.
- Nome já presente na Hall: o sign-on (0x21736) recusa com a mensagem 0xE444
  e volta ao prompt [asm] + [cap] `signon_hall_name` (fixture: `test` na Hall).
- Nome novo: o prompt “Are you new here? (Y/N)” (0xE53D) aceita `Y` (digitado
  como Shift+y; `y` minúsculo não foi testado); `Y`+Return cria o registro [cap] `city_prompt_new`, `roster_long_name`. `N` (0xE58C) não
  capturado.
- Linha de edição (0x2062F): AX=0x13 (19) como teto no sign-on (0x216CD), mas
  cada caractere é aceito só se `x + avanço ≤ [0x51F]` (margem direita). Com as
  letras `abcdefghijklmnopqrs` digitadas, o original guardou `abcdefghijklmnop`
  (16): o limite efetivo é geométrico [cap] `roster_long_name` + [asm].

**Geometria medida (1×, origem canto superior esquerdo; cap = captura):**

| Tela | Elemento | Medida | Captura |
| --- | --- | --- | --- |
| Hall (2 entradas por linha) | título + sublinhado magenta | y4–17, x68–251 | `hall_names` |
| Hall | coluna esquerda | origem x=28; linha 0 y22–30; linha 1 y33–41 | `hall_names` |
| Hall | coluna direita | origem x=160; linha 0 y22–30 | `hall_names` |
| Hall vazio | mensagem “The Hall of Fame is empty.” | y95–103, x84–234 (centro ≈159) | `hall_empty` |
| Hall / roster / menu | rodapé “Press any key…” (ou footer) | y183–195, x80–238 | `hall_empty`, `roster_current` |
| Roster | contagem 1 dígito (0, 1) | x265–270 | `roster_current` |
| Roster | contagem 2 dígitos (10, 12) | **x261–273** (centro ≈267); 1 dígito centrado ≈267.5 | `roster_two_digits` |
| Roster | nome de 16 letras | x32–133 (cabe antes do Rank em x144); 12ª linha y157–165 | `roster_long_name` |
| Menu CTRL-D | linha selecionada (fundo cinza, texto preto) | y35–45, x28–291 | `ctrl_d_menu` |
| Menu CTRL-D | rodapé ENTER/ESC | y183–195, x49–269 | `ctrl_d_menu` |

Comparação: `roster_current` difere de `build/f11/warrant_shots/26_epilogue_9.png`
em **133 px**, todos em y146–152, x144–270 (linha 11, `test`: rank e contagem). O
arquivo atual tem `test` com 0 casos; a captura de 26_epilogue_9 tinha 1 (§9.10).
É diferença de dado, não de desenho.

**Textos fixos (proveniência):** títulos e rótulos pelo endereço de
`assets/extracted/1986/strings/unpacked-strings.tsv` (0xE24C, 0xE26C, 0xE203, 0xE225, 0xE7C0,
0xE444, 0xE53D, 0xE28D, 0xE58C); o texto de 0xE28D e de 0xE58C não foi capturado.
A mensagem 0xE7C0 aparece na captura com o início fora da janela de texto (rolagem
do papel [unk]); o trecho visível cita “delete (use CTRL-D)”.

**Hashes (SHA-256, duas execuções idênticas; manifest completo em
`assets/extracted/1986/captures/roster/manifest.json`):**

| Arquivo | SHA-256 (início) | Cena |
| --- | --- | --- |
| `hall_empty.png` | a418aab751d6d14e | Hall vazio (real) |
| `hall_names.png` | b81a5981cd2599ea | Hall com 3 nomes (fixture) |
| `roster_current.png` | e620cf2865f5463b | roster 11 registros (real) |
| `roster_two_digits.png` | 0c70a8491a8836b1 | roster, 10 e 12 casos (fixture) |
| `roster_long_name.png` | 632be06bfc7e2350 | roster com nome de 16 letras |
| `ctrl_d_menu.png` | 4e52ca26a10f2e61 | menu CTRL-D |
| `signon_hall_name.png` | 392b9d6448bc9843 | sign-on, nome na Hall (fixture) |
| `signon_roster_full.png` | 5ad39ffe9058e9b3 | sign-on, 14º registro recusado (fixture) |
| `city_prompt_new.png` | 8645be2832c1cc61 | prompt “Are you new here?” |
| `refusal_prompt_new.png` | 7a944d2123a909d9 | prompt com `Y` antes do Return |
| `signon_created.png` | bbd41a5196aac5bb | confirmação de registro novo |

**[unk] (mantidos, não implementar):**

1. **Mecanismo do centro da contagem** (x≈267 para 1 e 2 dígitos): geometria
   [cap]; a causa em `draw_wrapped_text` (0x13133) não foi decompilada. Casos
   possíveis (0–13): 11 e 13 não capturados individualmente.
2. **Largura por caractere do nome:** o teto efetivo com estas letras é 16;
   letras largas não medidas.
3. **Menu CTRL-D:** ENTER (apagar, 0x25b4), setas (0x34dc) e ESC (asm) sem captura;
   menu vazio (0xE28D) sem captura.
4. **Resposta `N`** ao prompt “Are you new here?” (0xE58C): sem captura.
5. **Tecla específica dentro de Hall e roster:** a tela pede “qualquer tecla”
   [asm 0x28A8]; não testada uma a uma, e o retorno à cidade não foi capturado.
6. **Hall com entradas reais do jogo:** a Hall real está vazia; as capturas com
   nomes usam fixture. O formato de entrada (20 bytes, 28 posições) vem de
   `HALLFAME.DAT` (562 bytes = 2 + 28 × 20) e do assembly.
7. **Ctrl-F/L/D no título** (`[0x74] < 0`): só [asm] (cai em `run_game_session`).
8. **Tab, Ctrl-S, Ctrl-V:** [asm] apenas, fora da F30b-1.

**Port (F7, fatia 5a do item 5 do backlog):** Hall da Fama por Ctrl-F, só no
menu principal da cidade (`[0x74] > 0`, capturas `hall_*`). Implementado:
moldura do roster, título com sublinhado medido pela largura do texto,
entradas em duas colunas (x28/x160, linhas de 11 px a partir de y=22), frase
de vazio em y=95, rodapé em y=183, e qualquer tecla fecha (0x28A8) sem
redesenhar a cidade (`widget_commit_hide` e restauração de `[0x74]`, asm
0x21a00). Prova: `build/f18/compare_f18.py`, telas `hall_empty` (real) e
`hall_names` (fixture em memória): 0 px. Não portado (fora da fatia): Ctrl-D,
recusas do sign-on (14º registro e nome repetido), Ctrl-F em outras
telas da cidade, clip de nome que passa da coluna, e os `[unk]` acima.

**Port (F30b, fatia 5b do item 5 do backlog):** roster por Ctrl-L (0x0C, asm
0x227ee), só no menu principal da cidade (`[0x74] > 0`, capturas `roster_*`).
Sobreposição transitória que reusa o desenho F30 (`_draw_roster_screen`):
moldura, título, cabeçalhos, 13 linhas e rodapé 0xE203 em y=183; qualquer tecla
fecha (0x28A8) e devolve o menu da cidade como estava. A contagem é centrada em
x=268: 1 dígito em x265 e 2 dígitos em x261 (geometria das capturas; o mecanismo
no original segue `[unk]`). Prova: `build/f18/compare_f18.py`, telas
`roster_current`, `roster_two_digits` e `roster_long_name`: 0 px. Não portado:
Ctrl-D, recusas do sign-on, Ctrl-L fora do menu principal e os `[unk]` acima.
