# Enhanced 1990 (VGA) — descompactação confirmada

Fonte: `assets/originals/1990/CARMEN.EXE`
(73.709 bytes, SHA-256 `b6c90177e91c0014d0a156808c51699b3a39a7c676ed823a29c608867247d92c`).

Este diretório guarda apenas artefatos internos de análise. Nada aqui deve ser
publicado ou redistribuído.

Extrator determinístico: `tools/unpack_carmen_enhanced.py`. Ele reproduz as
duas camadas do EXE em Python puro, **sem executar o binário** e sem
Unicorn/DOSBox. Comando de reprodução:

```sh
python tools/unpack_carmen_enhanced.py assets/originals/1990/CARMEN.EXE
```

O comando grava, neste diretório:

| Arquivo | Conteúdo |
|---|---|
| `CARMEN_ENHANCED_UNPACKED.bin` | imagem final, `0x1CA9F` bytes, SHA-256 `028a74eafd89de97a88d46c5f7aae299968bfdf15c99abfa0dc4cf47901c28d9` |
| `metadata.json` | hashes, header MZ, stub/core PKLITE, footer, header privado, decisões e pendências |
| `relocations.json` | tabela de relocação interna: formato, alvos, validação e alternativas testadas |

A execução é estável: duas execuções seguidas produzem o mesmo SHA-256.

## Camada externa (PKLITE 1.x)

O arquivo é um MZ com header de 7 parágrafos (`e_cparhdr = 7`), sem entradas
de relocação clássicas (`e_crlc = 0`), empacotado com PKLITE 1.x
(`PKLITE Copr. 1990 PKWARE Inc.`, offset `0x1E`).

| Campo | Valor |
|---|---|
| segmento de carga (após PSP `0x0100`) | `0x0110` |
| base linear da imagem | `0x01100` |
| entry MZ `CS:IP` | `0x0100:0x0100` (linear `0x01100`) |
| stub de primeiro estágio | arquivo `0x70`, 45 bytes |
| core PKLITE | arquivo `0xB8`, `0x246` bytes, copiado para `0x1EF5:0000` (linear `0x1EF50`) |
| stream relocado | segmento `0x0CFD` (linear `0x0CFD0`) |
| trailer PKLITE | arquivo `0x11FE5` (últimos 8 bytes) |

O stub de `0x70` calcula `DS + 0x1E3A - 0x20 - 0x25 = 0x1EF5`, copia
`0x123` words de `PSP:0x0148` (arquivo `0xB8`) para `0x1EF5:0000` e faz
`retf` para lá. O core, então:

1. copia/reloca o stream comprimido 0xBC40 bytes acima no espaço de 20 bits
   (`A20` desligado; toda leitura/escrita faz wrap em `0xFFFFF`), partindo de
   `PSP+0x39+DX = 0x1331` com `DX = 0x11F8` parágrafos;
2. decodifica a stream para a imagem de carga a partir de `0x1100`;
3. lê o footer do PKLITE (0 grupos de relocação neste EXE), ajusta
   `SS/SP/CS/IP` somando o segmento de carga e faz o `retf` final.

Resultado da decodificação: `[0x1100, 0x1DF50)` = **`0x1CE50` bytes**
(36.245 literais, 17.091 matches, 2 marcadores `0xFE`, 1 `0xFF` final,
offset máximo 8.188, comprimento máximo 277).

Footer lido da stream e trailer do arquivo coincidem:

| Campo | Footer (runtime) | Trailer no arquivo | Diferença |
|---|---|---|---|
| SS | `0x1E9B` | `0x1D8B` | carga `0x0110` |
| SP | `0x0080` | `0x0080` | — |
| CS | `0x1D14` | `0x1C04` | carga `0x0110` |
| IP | `0x0012` | `0x0012` | — |

### Por que o salto do PKLITE funciona

O `retf` final cai em `0x1D14:0x0012` = linear **`0x1D152`**. O header privado
do packer interno está em linear **`0x1D140`** (offset de módulo `0x1C040`), e
o stub interno começa em `H+0x12` = **`0x1D152`**. Ou seja, o alvo do `retf` é
exatamente o entry do stub interno. Não há deslocamento nenhum:

- a base real é a base de carga `0x1100`, confirmada pelo header MZ e pelo
  stub de primeiro estágio;
- o header privado cai em `0x1D140` de forma natural;
- `H+0x12 = 0x1D152` coincide com o footer CS:IP sem nenhuma correção.

A hipótese antiga de base real `0xEFB` está **refutada**: ela exigiria uma
base que o loader MZ e o próprio stub não usam, e não é necessária para que
`H+0x12` caia no alvo do `retf`.

### A diferença de `0x205` (resolvida)

O artefato antigo (`e7749385…`, `0x1CAA0` bytes) foi obtido emulando o stub
externo com **A20 ligado**. Nesse modo as escritas de destino acima de 1 MiB
não fazem wrap, e a saída do PKLITE sai deslocada/estendida em `0x205` bytes;
o módulo interno acabou tratado como `outer_output[0x205:]`. Isso é um
artefato de emulação, não do formato:

- com A20 desligado, a saída decodificada termina em `0x1DF50`;
- o header privado está em `0x1D140`, sem deslocamento;
- no alinhamento antigo, a tabela de relocação aponta para 208 palavras
  distintas, com valores sem sentido como `0x8301` (só 199 de 1626 passam de
  `<= paras`);
- no alinhamento correto, os 1626 alvos apontam para **46 valores distintos**,
  todos `<= paras`, e o entry/strings ficam alinhados.

O artefato anterior (`0x1ACA6`, SHA `efbf…`) também estava errado e não deve
ser usado. O artefato atual substitui os dois.

## Camada interna (RLE customizado, igual ao 1986)

Header privado em `0x1D140` (offset de módulo `0x1C040`):

| Offset | Campo | Valor |
|---|---|---|
| +0x00 | IP original | `0x01C8` |
| +0x02 | CS original | `0x1483` |
| +0x04 | load (preenchido pelo stub) | `0x0000` |
| +0x06 | tamanho header+stub+tabela | `0x0E01` |
| +0x08 | SP do stub | `0x0800` |
| +0x0A | SS do stub | `0x1DB9` |
| +0x0C | tamanho da imagem em parágrafos | `0x1CAA` |
| +0x0E | tipo | `0x0001` |
| +0x10 | assinatura `0x4252` | `52 42` |

- Stub em `H+0x12`; o próprio stub copia `[H, H+hsize)` para o segmento
  `módulo_fim+0x10` (runtime `0x1DBA`) antes de decodificar. É por isso que a
  tabela de relocação sobrevive: ela é lida da cópia no topo, não da região
  que a descompactação sobrescreve. O extrator lê a tabela da saída externa
  antes de aplicar o RLE.
- Início da stream: `H-0x0B = 0x1C035`, após 10 bytes `0xFF` de padding.
  O extrator localiza o ponto varrendo esse run de `0xFF` para trás.
- 167 comandos; o último é um fill `0xB1` em `0x1DBC` (`count = 0x1D`), cujo
  bit 0 pede a relocação.
- Total escrito: `L = 0x1ACE7`. A imagem é
  `zeros(0x1DB9) + reverse(written)[1:]`, exatamente `S-1` bytes com
  `S = paras*16 = 0x1CAA0`.
- Tamanho emitido: **`0x1CA9F`** (117.407 bytes), não `0x1CAA0`. O packer
  escreve a partir de um byte abaixo da base do módulo e o byte mais baixo da
  stream fica fora do módulo, a mesma regra do extrator de 1986. O prefixo
  `0x1DB9` não é escrito pela stream e sai zerado. Esse alinhamento é
  confirmado pelos 1626 alvos de relocação, pelo entry e pelas strings: sem o
  deslocamento de um byte, os alvos viram lixo e o entry começa um byte antes.
- Entry `0x1483:0x01C8` = linear `0x149F8`; bytes
  `b4 30 cd 21 3c 02 73 02 cd 20 bf 6f 19 …`. A desmontagem é código de
  startup coerente (`mov ah,0x30; int 0x21`, checagem de DOS, `int 0x20`,
  carga de `DGROUP=0x196F`, ajuste de pilha, chamadas far para `0x1483`).

Strings conhecidas na imagem: `CARMEN.DAT` em `0x1B066`, `CITIES.DAT` em
`0x1B072`, `DIGISND.DAT` em `0x1B07E`, `COMPUTE` em `0x1AE50`, `READY.` em
`0x1AE7B`, `Carmen Sandiego` em `0x19810`.

## Tabela de relocação interna

Em `H+0x12D` = módulo `0x1C16D` (linear `0x1D26D`):

- 16 janelas consecutivas de 64 KiB (`0x0000`…`0xF000`), cada uma com um
  word de contagem seguido dos offsets;
- contagens `[663, 963, 0, …]`, total **1626** entradas;
- o fim da tabela (`0x1CE41`) coincide exatamente com `H+hsize`, o que fecha
  o bloco do header. Esse bloco avança `0x3A1` bytes além do tamanho declarado
  do módulo (`0x1CAA0`): ele fica no topo do buffer empacotado e o stub interno
  o copia para `módulo_fim+0x10` antes de decodificar;
- o alvo é `(janela << 4) + offset`, relativo à **base do módulo** (não ao
  header). A palavra em `target` é o próprio valor de segmento.

Validação (em `relocations.json`):

- **1626/1626** alvos dentro da imagem e com valor `<= paras` (`0x1CAA`);
- **46 valores distintos**, com distribuição coerente: `0xE4` (615),
  `0x1483` (342), `0x0000` (187), `0x1356` (172), `0x0DD1` (85),
  `0x1786` (46), `0x196F` (27, o `DGROUP`), etc.;
- apenas **34** alvos são precedidos por `0xB8` (`mov ax,imm16`); os outros
  1592 são palavras de segmento em ponteiros distantes/dados;
- alternativas testadas e rejeitadas: palavra em `target+1` (246/1626
  plausíveis, 154 valores distintos, lixo como `0x8314`) e palavra em
  `target+2` (308/1626 plausíveis, 268 valores distintos, lixo como `0xC483`).
- Não há ambiguidade restante; `resolved: true` e `pending: []`.

Em runtime o stub interno soma o segmento de carga a cada palavra; a imagem
estática mantém os valores relativos à base 0, como no extrator de 1986.

## Validação executada

```sh
python3 -m py_compile tools/unpack_carmen_enhanced.py
python3 tools/unpack_carmen_enhanced.py assets/originals/1990/CARMEN.EXE
python3 tools/unpack_carmen_enhanced.py assets/originals/1990/CARMEN.EXE
sha256sum assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin
```

- compilação: OK;
- duas execuções: SHA-256
  `028a74eafd89de97a88d46c5f7aae299968bfdf15c99abfa0dc4cf47901c28d9` em
  ambas;
- tamanho: `0x1CA9F` (justificado acima);
- desmontagem do entry (`objdump -D -b binary -m i8086 -M intel
  --adjust-vma=0x149f8` sobre `imagem[0x149F8:0x14A58]`): código coerente.

## Ferramentas e rota

- `dosbox` 0.74-3 está instalado e é build com debugger, mas o debugger é
  interativo e não é scriptável para esta tarefa. A rota final é o extrator
  estático, que não executa o binário.
- Unicorn 2.1.4 foi usado apenas em exploração (scripts em `/tmp/f1explore/`,
  com `/tmp/uemuv`) para conferir o decodificador externo byte a byte contra
  uma emulação independente com A20 desligado. O extrator de produção não
  depende de Unicorn, DOSBox nem de rede.
- `tools/unpack_carmen.py` (1986) não foi alterado; a lógica do RLE interno é
  a mesma, reimplementada neste extrator.

## Regras

- Não publicar o binário, a imagem descompactada nem textos/arte extraídos.
- O app final não distribui assets; o usuário aponta para os arquivos originais.
- Manter o modo 1986 como referência clássica.
