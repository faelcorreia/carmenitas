# Deluxe 1992 — mapa do terreno (primeira passada)

> Documento de pesquisa, sem assets. O 1992 **não é modo de jogo** e continua
> indisponível no menu até existir um modo jogável aprovado. Nada aqui autoriza
> ligar a opção no menu nem tocar no 1986/1990.
>
> Inventário detalhado de offsets, grupos e checksums:
> [`docs/1992-inventario.md`](../../docs/1992-inventario.md).

## 1. Visão geral

O Deluxe 1992 usa uma **geração de dados diferente** do 1986/1990:

- 10 containers agrupados (`CARMEN`, `COUNTRY`, `DANGER`, `ENDS`, `HENCH`,
  `AUDIO`, `DIGISND`, `IBM_SND`, `MIDISND`, `MT32SND`), 2.576 registros de
  11 bytes, checksum próprio;
- **45 países + ACME HQ** em vez de 30 cidades; cada país tem uma capital e
  cinco bancos de texto;
- **20 vilões** com sete atributos (sexo + seis traços), contra 10 suspeitos
  no 1986/1990;
- RNG **LCG32** da mesma família do 1990, agora com a sequência de instruções
  provada;
- viagem por um grafo de 45 nós construído em runtime, com uma condição de
  adjacência ainda não decodificada;
- três pistas por caso, sorteadas de tabelas por país, com localizações no
  mapa do país;
- arte toda dentro dos DATs (não há BMPs externos como no 1990).

O que já dá para afirmar com segurança: **o modelo de caso é irmão do
1986/1990, mas o conteúdo, o RNG e a viagem são próprios**. O que ainda falta:
a geometria do grafo, o relógio, a seleção de desfechos e o decodificador de
shapes/telas.

## 2. Método e endereçamento

- Imagem descompactada: `build/deluxe-1992/CARMEN_UNPACKED.BIN`, 142.671
  bytes, SHA-256 `b4dc24fd…3ed3c`, gerada por
  `tools/unpack_carmen_deluxe.py`.
- O REA não estava disponível com o provider Ghidra esperado (Ghidra 12.1.x);
  usei **Ghidra headless direto** em `/opt/ghidra/support/analyzeHeadless`
  sobre `build/rea/deluxe_wrapped.exe` e, como fallback,
  `objdump -D -b binary -m i8086 -M intel`.
- O Ghidra achou 662 funções e dividiu a imagem em `CODE_0`
  (`0x0000..0xD3E8`), `CODE_1` (`0xD3E8..0x22D4F`) e `DATA` (BSS).
- Convenção deste documento:
  - **overlay de jogo** (`0x0000..0xD3DF`): endereço de imagem; no Ghidra
    aparece como linear `0x10000 + endereço` (`FUN_1000_...`);
  - **runtime C** (`0xD3E0..0x1D3DF`): segmento `0xD3E`; offset de runtime =
    offset de arquivo (`0xD3E0 + O`), que é o linear do Ghidra;
  - **DGROUP**: dados em `0x20CB0 + O`.
- O segmento de carga real do overlay não foi determinado; o gerenciador de
  overlays não foi seguido. Por isso o caminho exato da semente do RNG fica
  como inferência (§4.2).

## 3. Formatos provados

### 3.1 Container

```text
header   u32 trailer_offset + u16 trailer_length
trailer  u16 n_groups + n_groups x { tag[4], u16 group_offset }
grupo    u16 count + count x { u16 id, u32 offset, u16 length, u16 type, u8 pad }
payload  bytes[offset:offset+length] + 1 byte de checksum
checksum (sum(payload) + byte) & 0xFF == 0xFF
```

Provado em 10/10 containers e 2.576/2.576 registros. Os payloads de **texto**
têm um prefixo de 2 bytes (`base=2` no manifest) cuja semântica não foi
fechada; o `LLIV` começa direto no cabeçalho de 13 bytes (§3.3). O campo `type`
só aparece como `0`, `32`, `64` e `96`; é registrado cru.

As tags são bytes invertidos: `LLIV`→`VILL`, `PAHS`→`SHAP`,
`LRTS`→`STRL`, `OFNI`→`INFO`, `TNOF`→`FONT`, `SRUC`→`CURS`,
`4TXT`→`TXT4`, `DNS`→`SND`, `RCS`→`SCR`, `LPHS`→`SHPL`, `LSP`→`PSL`.
A inversão é observada; o significado é inferência forte.

Leitor pronto: [`tools/decode_1992_dat.py`](../../tools/decode_1992_dat.py)
(`list`, `verify`, `extract`), com testes sintéticos em
[`tests/test_decode_1992_dat.py`](../../tests/test_decode_1992_dat.py).

### 3.2 `COUNTRY.DAT` — 45 países + ACME HQ

Os ids de país `c00..c07` avançam de 100 em 100 (`c=10..55`); além deles,
há os três bancos globais `1000`/`1100`/`1200`:

| id | papel |
|---|---|
| `c00` (`c=10..55`) | `OFNI` = dados de mapa/grafo do país (46 registros; layout `[unk]`) |
| `c06` | `LPHS` = 55 bytes (7 de header + 16 cores RGB de 6 bits) |
| `c07` | `PAHS` = shape do mapa do país |
| `1000` | 46 capitais/cidades na ordem dos ids `c=10..55` (a última é `ACME HQ`) |
| `1100` | 46 nomes de local na mesma ordem (o último é a cidade do ACME HQ) |
| `1200` | 45 nomes de país em ordem alfabética (só os países jogáveis) |
| `c01..c05` | textos do país: descrição, pistas de atributo, pistas de objeto, relatos de testemunha, tesouros |

`c = 10..54` são os 45 países jogáveis; `c = 55` é o nó raiz ACME HQ, sem
bancos `5501..5505`. A capital e o nome do país `c` são as entradas `c - 10`
de `1000`/`1100`. **O local jogável é o par país + capital**, não uma cidade
solta como no 1986/1990. O papel de `c05` é provado pelo código (`A64A`
consulta `id + 5` para o tesouro); os de `c01..c04` são inferidos pelo
conteúdo.

### 3.3 `CARMEN.DAT` — vilões e UI

`LLIV` (`VILL`) tem 20 registros (`9020..9039`). Cabeçalho de 13 bytes +
nome que ocupa o resto do payload (nos 20 registros reais não há NUL final; o
tamanho do registro fecha a string):

| offset | campo | leitura |
|---:|---|---|
| +0 | byte desconhecido | 0x07..0xEE; função `[unk]` |
| +1 | sexo | 1/2; correlação 20/20 com feminino/masculino (inferido) |
| +2..+7 | 6 atributos | 1..4; ordem provável cabelo, olhos, hobby, comida, marca, veículo |
| +8..+9 | u16 BE | 74..350; provável X/largura |
| +10..+11 | u16 BE | 201..250; provável Y/altura |
| +12 | 0 | constante |
| +13.. | nome | resto do payload; sem NUL nos 20 registros reais |

Os bancos de texto `9000..9006` dão 2/4 rótulos por atributo; `8010..8060` dão
quatro frases de pista por atributo; `9010`/`9400` são rótulos de
mandado/dossiê. O mandado usa os mesmos sete valores do suspeito. A ordem dos
seis traços é **inferida** pela ordem dos bancos, não provada por um caminho
de código.

Outros grupos de `CARMEN.DAT`: `RCS` 22 telas, `PAHS` 301 shapes, `LPHS` 168
paletas, `TNOF` 2 fontes, `SRUC` cursor, `4TXT` 2 blocos de texto, `DNS` 1
música, e um grupo de tag zerada com 2 registros (`[unk]`).

### 3.4 `ENDS`, `HENCH`, `DANGER`, `AUDIO`

Todos usam `LSP/RCS/PAHS/LPHS` por cena: 17 desfechos (`ENDS`, ids
40..19004), 15 capangas (`HENCH`, 22000..23100), 18 cenas de perigo
(`DANGER`, 24000..24800) e 69 pistas de áudio (`AUDIO`, 20000..21300). A
relação entre um vilão `LLIV` e uma cena `HENCH`/`DANGER`/`ENDS` não foi
provada.

## 4. RNG e semente

### 4.1 LCG32 (provado)

Função **runtime `0xD3E:0x046E`**, linear/arquivo `0xD84E`. Estado em
`DS:0x214C`/`DS:0x214E` (BSS).

```text
state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
rand(n) = high16(state) % (n + 1)
```

A sequência de instruções está em `0xD877` (`mov ax,0x43FD; mov dx,3; …;
add ax,0x9EC3; adc dx,0x26`) e o retorno é a divisão do word alto por `n+1`
em `0xD899`. É a **mesma família do 1990**, agora com a aritmética provada.
O `rand(0)` é usado como “avança o estado” em pontos de controle.

### 4.2 Semente (parcial)

- Na primeira chamada (`DS:0x14EA == 0`), a função chama o offset `0x9666`
  do runtime (segmento `0xD3E`) com um ponteiro para o estado e marca
  `0x14EA = 1`.
- O alvo `0x9666` é um offset do runtime; o runtime é composto por mais de um
  chunk/overlay e o corpo não foi localizado de forma inequívoca no arquivo.
  O caminho até o BIOS é **inferência forte**, não prova.
- O wrapper de biostime em **linear/arquivo `0x19666`** (runtime `0xC286`;
  `INT 1A` em `0x19670`/`0x1968E`) é o candidato natural para a semente:
  `AH=0` lê o tick count, `AH=1` grava. Há outras instruções `INT 1A` no
  runtime (`0x1C12C`, `0x1D334`, ...), mas nenhuma foi ligada à semente.
- Save/restore provados: `0x3623` lê um seed salvo e escreve o estado;
  `0x42DF` restaura de `DS:0x210C/0x210E`; `FUN_1000_9047` salva o estado
  nesses dois words antes de reconstruir o grafo.

### 4.3 Consequência para o port

Para reproduzir um caso, o port precisa **injetar a semente** (não usar o
relógio real) e reproduzir a ordem dos draws. O estado é 32 bits e o retorno é
`high16 % (n+1)`; um `lcg32` de 1992 pode ser separado do 1990 para não
acoplar os modos. A semente de um caso salvo está no próprio save; a de um
caso novo depende do offset `0x9666` do runtime (lacuna).

## 5. Modelo de caso proposto

O fluxo provado/inferido é:

1. **Startup** (`FUN_1000_004E`/`0293`, imagens `0x004E`/`0x0293`):
   abre os DATs, monta o grafo (`8EF7`), carrega os 20 vilões em
   `DS:0x2880`, garante a semente e sorteia `DS:0x2100 = rand(3)+7` e
   `DS:0x20FE = rand(4)`.
2. **Inicialização do caso** (`FUN_1000_99C0`, `0x99C0`): escolhe
   `DS:0x2108 = a53c(0,3,4)` (0..2, sem repetição), reconstrói o grafo
   (`9047`), aponta `0x2672` para a raiz e chama `99F3`.
3. **Local inicial** (`FUN_1000_99F3`, `0x99F3`): se o nó atual é a raiz,
   sorteia um dos 45 países; senão, sorteia um vizinho do grafo. Grava o nó
   em `DS:0x245E`/`0x235A`/`0x2154`. O fluxo chama `99F3` **duas vezes** por
   caso: `99C0` chama com `0x2672` na raiz e depois `A64A` chama de novo, ainda
   com `0x2672` na raiz, porque `99F3` não atualiza `0x2672`. O primeiro país
   sorteado é descartado e o segundo é o que vale; a implementação precisa
   consumir os dois `rand(0x2C)`.
4. **Suspeito** (`FUN_1000_A882`, `0xA882`): no caminho normal sorteia
   1..19 entre os vilões; com dificuldade `(DS:0x33EE & 0xF) == 6`, compara o
   byte com sinal `DS:0x33EF` com a word em `DS:0x0264`: se `<`, sorteia 0..19
   (Carmen pode sair); se `>=`, Carmen é forçada sem draw. Os flags
   `DS:0x2110..0x2123` evitam repetição e são zerados quando os 20 acabam.
   Grava `DS:0x20FC = índice+1`.
5. **Caso** (`FUN_1000_A64A`, `0xA64A`): calcula coordenadas/ids
   (`0x2102`, `0x2104`, `0x2106`), sorteia o tesouro no banco `c05` do país
   (`0x20F0`), define `0x20F8 = (0x33EE & 0xF)+3`, chama `A882` (suspeito) e
   `BCA8` (número do caso). `BCA8` consome `rand(9999)` (o valor não entra no
   número) e `rand(0x19)` para a letra; os dois dígitos vêm do contador de
   save.
6. **Pistas** (`FUN_1000_A186`, `0xA186`): escolhe **3 localizações** no
   mapa do país (sem repetição) e índices de texto para as pistas, com retry
   por largura/duplicata; grava os índices em `0x184`, `0x188`, `0x17C`,
   `0x180`, `0x182/0x17E`, `0x186`. `be73` usa `a53c(0,9,0)` para escolher um
   dos 9 slots, lê a contagem no vetor global `0x1FAC:0x017E`
   (`[2,2,2,1,4,2,3,1,1]`) e sorteia a sub-localização com a máscara de
   visibilidade `OFNI + 0x16` via `be3c`. Verbo e complemento vêm das STRL
   7010/7020/7030 e das frases do país.
7. **Mandado** (`FUN_1000_B740`, `0xB740`): carrega o registro do vilão e
   valida os atributos; a tela do mandado usa os sete valores de `LLIV`. A
   combinação do mandado vem da STRL 8070 (`0x1F86`); `da46` lê `payload[0]`
   = 23, mas o registro tem 64 strings iniciadas por 6 dígitos e `B740` lê 3
   desses dígitos. O recorte exato ainda é inferência, e a tabela não está no
   pack.
8. **Pistas na tela** (`FUN_1000_BF2C`/`B9CB`/`B2BE`): apresentam a pista
   conforme o tipo (testemunha, telefone, registros etc.), usando as tabelas
   de texto e os atributos do suspeito.
9. **Viagem** (`FUN_1000_9A6A`, `0x9A6A`): animação de voo com distância
   euclidiana e três buckets; `0x2108` (0..2, escolhido em `99C0`) indexa os
   limiares; o custo em horas/relógio ainda é lacuna.
10. **Desfecho**: `ENDS.DAT` (17 registros); a seleção do desfecho e o
    mapeamento id→texto/tela são lacuna.

O seletor **sem repetição** `FUN_1000_A53C` (imagem `0xA53C`) é usado em todo
o caso: `a53c(flags, n, slot)` devolve 0..n-1 e marca o bit escolhido no
bitmask `DS:0x212B + 2*slot`; se todos os `n` bits já estiverem usados, o slot
reinicia com `flags`. `a53c(0,3,4)` em `99C0` é o parâmetro de caso
`DS:0x2108`; `a53c` também aparece na escolha de pistas e de variantes de
texto.

### Estado principal (DS)

| endereço | papel | confiança |
|---|---|---|
| `0x214C/0x214E` | estado do LCG32 | provado |
| `0x210C/0x210E` | cópia do RNG para save/load | provado |
| `0x33C6` | cabeça da lista de 45 países | provado |
| `0x33D2` | nó raiz ACME HQ (5500) | provado |
| `0x245E`/`0x235A`/`0x2154` | nó do local atual | provado |
| `0x2672` | ponteiro da tela/nó atual | provado |
| `0x20FC` | índice do suspeito + 1 | provado |
| `0x20F0` | índice do tesouro no banco `c05` | provado |
| `0x20F6` | sorteio derivado de `0x20F8` | provado no cálculo |
| `0x20F8` | `(0x33EE & 0xF)+3` (3..18) | provado no cálculo |
| `0x20FE`/`0x2100` | sorteios iniciais 0..4 / 7..10 | provado |
| `0x2102`/`0x2104`/`0x2106` | coordenadas/ids de mapa | cálculo provado; semântica `[unk]` |
| `0x210A` | contador de pista | provado |
| `0x2108` | parâmetro de caso 0..2 (`a53c(0,3,4)`); índice da tabela de voo | provado no cálculo; semântica `[unk]` |
| `0x212B..` | bitmasks do seletor sem repetição (`a53c`) | provado |
| `0x2110..0x2123` | flags dos 20 vilões usados | provado |
| `0x287E/0x2880` | ponteiros dos 20 vilões | provado |
| `0x33EE` | dificuldade (nibble baixo) | provado no uso |
| `0x33F0`/`0x33F2` | ação pendente / resultado de entrada | provado no uso |

### Grafo (estrutura de 21 bytes)

```text
+0  próximo (2)
+2  id do país (2)          # 1000..5400; 5500 na raiz
+4  contagem de vizinhos (1) # inclui a raiz
+5  raiz (2)
+7  vizinhos reais (2 cada, até 6)
+0x11/0x13  far pointer para o OFNI do país
```

`FUN_1000_8EF7` monta os 45 nós + raiz; `FUN_1000_9047` reinicia a contagem
para 1 (vizinho = raiz) e reconstrói o grafo a cada caso. Para cada grau alvo
`i = 2..6`, cada nó com grau menor que `i` sorteia `rand(0x2B)` e escolhe um nó
de partida; a varredura tenta ligar o candidato a um nó com grau < 6 que não
esteja a até 3 arestas (`FUN_1000_91D1`, alcance recursivo provado) e cuja
geometria passe em `FUN_1000_93CA`. A aresta é aceita só se os dois extremos
passarem; senão é desfeita. `93CA` lê `OFNI + 0x2108*4`, monta um retângulo de
±3 e chama `0x10734` e o laço `9425`/`9436`; `be3c` lê um bitmask em
`OFNI + 0x16`. O layout de `OFNI` continua `[unk]`, então a topologia de um
caso real ainda não é reproduzível; a lacuna agora é **o layout de `OFNI`**,
não o `91D1`.

## 6. UI e telas

- Sem BMPs externos: a arte está nos DATs (`RCS` telas, `PAHS` shapes,
  `LPHS` paletas; `TNOF` fontes; `SRUC` cursor).
- `CARMEN.DAT` tem 22 `RCS`, 301 `PAHS`, 168 `LPHS`; `COUNTRY.DAT` tem 46
  shapes/paletas de mapa; `ENDS`/`HENCH`/`DANGER`/`AUDIO` têm as cenas.
- O mapa tela→recurso e o formato dos shapes (`PAHS`, cabeçalho de 6 bytes,
  `type=64`) não foram decodificados. Sem isso não há render fiel.
- A resolução 320×200 é a da família 1986/1990, mas não foi provada para o
  1992; as coordenadas de `LLIV`/`OFNI` sugerem um mapa virtual maior.
- Telas que precisam existir no primeiro modo: sign-on, caso (país/capital),
  três locais de pista, viagem, mandado, desfecho. A geometria de cada uma é
  lacuna; o port começa com placeholders declarados.

## 7. Lacunas e inferências

**Provado:** container, grupos, 45 países + ACME HQ, três bancos globais
(capitais, nomes por id, nomes alfabéticos), bancos `c01..c05`, `LLIV` (20,
13 bytes + nome, sete valores 1..4), LCG32, save/restore, grafo de 45 nós,
escolha de país/suspeito, tesouro, 3 pistas, voo euclidiano, o seletor
sem repetição `a53c` e o alcance `91D1` (até 3 arestas). O rebuild do grafo
(`9047`), a escolha da combinação do mandado (STRL 8070) e o duplo sorteio de
país (`99C0` e `A64A`) também estão lidos na decompilação.

**Inferido:** tags invertidas; ordem dos seis atributos; papéis dos bancos
`c01..c04`; semente via `INT 1A`; `LPHS` como paleta; `OFNI` como mapa/grafo;
semântica dos três dígitos da STRL 8070.

**Lacunas:** layout de `OFNI` (coordenadas, bitmask de visibilidade e o teste
`93CA`); relógio/horas; `type` e prefixo de 2 bytes; decodificação de
`PAHS`/`RCS`/`4TXT`; mapa tela→recurso; geometria do mandado/desfecho; seleção
de `ENDS`/`HENCH`/`DANGER`/`AUDIO`; byte `+0` e u16 de `LLIV`; grupo de tag
zerada; semente exata; topologia do grafo em um caso real.

## 8. Plano de fatias para o primeiro modo jogável

O 1992 só entra no menu depois de aprovado. Até lá, cada fatia é isolada e
não altera 1986/1990 nem o menu.

### Fatia 0 — pack + modelo (implementada)

- `tools/build_resource_pack_1992.py` lendo `COUNTRY`, `CARMEN`, `ENDS`,
  `HENCH`, `DANGER` e `AUDIO` com `decode_1992_dat`:
  - 45 locais: id do país, capital e nome (bancos `1000`/`1100`), descrição,
    tesouros, bancos de pista, blob de `OFNI`, paleta de `LPHS` decodificada e
    `PAHS` indexado por `record_id`/tamanho/hash;
  - lista alfabética de 45 países (banco `1200`);
  - 20 vilões: id, sexo, seis traços, u16 BE e nome;
  - metadados de 17 desfechos, 15 capangas, 18 perigos e 69 pistas de áudio;
  - saída em `build/1992/pack/pack.json` + `manifest.json` (ou `data/1992/`),
    ignorada pelo git, sem binário e sem ligar o menu.
- `tests/test_build_resource_pack_1992.py` com fixture sintética completa e
  teste de integração opcional (pula sem a cópia).
- [`reference/1992/lcg-vectors.md`](lcg-vectors.md) com vetores **de fórmula**
  (não de DOSBox): estados do LCG32 e valores de `rand(n)`.
- Critério de aceite: o pack reproduz as contagens e os ids (45/45/20, 17/15/18/
  69), os checksums fecham em 2.200/2.200 registros e nenhum asset entra no
  git. **`[unk]` no pack:** o layout do `OFNI`, os shapes `PAHS` (só índice),
  o prefixo de 2 bytes dos textos e a relação vilão↔cena continuam em aberto.

### Fatia 1: núcleo headless (iniciada)

- `godot/src/core/lcg32_1992.gd`: LCG32 próprio, com
  `rand(n) = high16 % (n+1)` e injeção de semente. Vetores de fórmula em
  [`lcg-vectors.md`](lcg-vectors.md).
- `godot/src/core/case_engine_1992.gd`: partes provadas e independentes do
  `OFNI`: startup (`0x2100`, `0x20FE`), seletor sem repetição `a53c`, país
  inicial (duas chamadas, a primeira descartada), data do caso, tesouro,
  suspeito (incluindo Carmen), bônus e letra do número do caso. Testes no
  runner headless.
- **Ainda fora:** o rebuild do grafo (`9047`), as pistas (`A186`/`be73`) e a
  combinação do mandado (`B740`/STRL 8070) consomem o LCG antes dos draws
  seguintes e dependem do layout de `OFNI` ou da tabela do mandado. Sem isso,
  um `start_case` completo seria uma inferência, não uma reprodução; o núcleo
  expõe os passos e aceita `set_rng_state` para continuar de um dump.
- Próximo passo: decodificar o layout de `OFNI` (coordenadas, bitmask de
  visibilidade e o teste `93CA`), que destrava grafo, pistas e a
  geometria do mapa de uma vez.

### Fatia 2 — UI scaffold isolada

- `game_screen_1992.gd` **não ligado ao menu**: sign-on, caso, três locais,
  viagem, mandado, desfecho, com placeholders e sem arte original.
- Só entra no menu quando o usuário aprovar a fatia.

### Fatia 3 — gráficos

- Decodificar `PAHS`/`LPHS`/`RCS` e mapear tela→recurso; então substituir os
  placeholders por arte fiel (gerada da cópia do usuário, nunca versionada).

### Fatia 4 — desfechos e animações

- Seleção de `ENDS`/`HENCH`/`DANGER`/`AUDIO` por evento; relógio/horas;
  geometria do mandado e do desfecho.

### Fatia 5 — fidelidade e aprovação

- Capturas do DOSBox, vetores dourados reais, comparação de estado/tela;
  só então o 1992 vira opção do menu.

## 9. Comandos

```sh
# estrutura dos containers
python3 -I tools/decode_1992_dat.py list assets/originals/1992/COUNTRY.DAT

# checksums
python3 -I tools/decode_1992_dat.py verify assets/originals/1992/CARMEN.DAT

# pack de modelo da Fatia 0 (JSON, ignorado)
python3 -I tools/build_resource_pack_1992.py \
  --source assets/originals/1992 --out build/1992/pack

# testes do leitor e do pack
python3 -I tests/test_decode_1992_dat.py
python3 -I tests/test_build_resource_pack_1992.py

# descompactar e desmontar o RNG
python3 -I tools/unpack_carmen_deluxe.py \
  --source assets/originals/1992/CARMEN.EXE \
  --out build/deluxe-1992/CARMEN_UNPACKED.BIN
objdump -D -b binary -m i8086 -M intel \
  --start-address=0xD84E --stop-address=0xD8B8 \
  build/deluxe-1992/CARMEN_UNPACKED.BIN
```

## 10. Veredito da passada

O 1992 deixou de ser “caixa-preta”: o container, o modelo de 45 países, os
20 vilões, o LCG32, o grafo de 45 nós e a escolha de país/suspeito/tesouro/
pistas estão mapeados com endereço e confiança. A Fatia 0 entrega o pack de
modelo; a Fatia 1 já entrega o LCG32, o seletor sem repetição e os draws de
caso que não dependem do `OFNI`. O que impede um modo jogável agora é o
**layout de `OFNI`** (que trava o grafo, as pistas e o mapa), o **relógio**, a
**seleção de desfechos** e o **decodificador de shapes/telas**. O próximo
trabalho é o layout de `OFNI`; ele não toca no menu nem no 1986/1990.
