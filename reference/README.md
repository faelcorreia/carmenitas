# Referência interna — Carmen Sandiego (DOS, 1986)

> **Uso interno / pesquisa.** Este diretório contém apenas documentação e
> notas de formato. O pseudocódigo gerado pelo decompilador e os demais
> artefatos derivados ficam em `assets/extracted/` e **não são versionados**.
> Nada disso é o código-fonte original da Broderbund: não redistribuir, não
> publicar e não usar como base de um fork do binário original. A licença do
> jogo original continua valendo.

## Alvo

| Campo | Valor |
|---|---|
| Arquivo | `assets/originals/1986/CARMEN.EXE` |
| SHA-256 | `ae3bf167f6f54b9924bcec75b4ce1d5bb35e40f47f5eea76a093bdefce215e20` |
| Tamanho empacotado | 27.059 bytes |
| Formato | DOS MZ, x86 16-bit real mode, **empacotado** |
| Tamanho descompactado | 80.431 bytes (`0x13a2f`) |
| Entrada original | `CS:IP = 0x100d:0x0000` → linear `0x100d0` |
| Imagem para análise | `assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN` (base 0) |
| Funções decompiladas | 131 (`assets/extracted/1986/ghidra-unpacked/`) |
| Funções renomeadas | 131 (`assets/extracted/1986/ghidra-named/`) |

## Estado dos artefatos

Os caminhos abaixo são relativos a `assets/extracted/1986/` (ignorado pelo
git; só este README é versionado).

| Diretório | Estado |
|---|---|
| `unpacked/` | **Válido.** Imagem real do programa após descompactar. |
| `ghidra-unpacked/` | **Válido para lógica**, com ressalvas de fronteira de função. |
| `ghidra-named/` | **Válido para leitura.** Cópia de `ghidra-unpacked/` com nomes descritivos; compila em objetos Linux (auditoria sintática). |
| `cit/` | **Válido.** 30 cidades extraídas para JSON + gráficos brutos. |
| `graphics/` | **Válido.** 92 imagens decodificadas (30 cidades + 73 recursos, com aliases), formato e blit documentados. |
| `strings/` | Os dois arquivos; use `unpacked-strings.tsv` para endereços reais. |
| `carmen-dos-decompiled/` | **Obsoleto.** Foi gerado sobre o fluxo empacotado. |
| `derived/` | **Obsoleto.** Derivado do diretório acima. |

Os dois diretórios obsoletos foram mantidos apenas como registro histórico.
O pseudocódigo deles não corresponde ao código executado e não deve ser usado
para entender a lógica do jogo.

## Empacotamento

O EXE usa um stub auto-relocável no fim do arquivo, no estilo EXEPACK. O stub
lê um fluxo RLE de trás para frente:

```
[payload...][count_lo][count_hi][cmd]
```

- `cmd & 0xFE == 0xB0`: preenche `count` bytes com o byte em `pos - 3`.
- `cmd & 0xFE == 0xB2`: copia `count` bytes literais.
- bit 0 de `cmd`: aplica a tabela de relocação depois do comando.

A saída é escrita do último byte para o primeiro; invertê-la devolve a ordem da
imagem. Foram 65 comandos (33 de preenchimento, 32 de cópia).

Layout da imagem descompactada:

| Faixa | Conteúdo |
|---|---|
| `0x00000–0x0ffff` | DGROUP (dados + BSS zerado) |
| `0x10000–0x100cf` | padding |
| `0x100d0–0x13a2f` | código, entrada em `0x100d0` |

A tabela de relocação tem uma janela (`0x1000`) com 3 offsets
(`0xd2`, `0xf5b`, `0xf9e`). Os alvos são os imediatos de `mov ax,0` /
`mov dx,0`; a imagem bruta mantém esses valores em zero, o que corresponde à
base 0 usada na análise estática.

Detalhes completos em `unpacked/packed-metadata.json` e
`unpacked/relocations.json`.

## Decompilação da imagem real

`ghidra-unpacked/` contém 132 funções decompiladas a partir da imagem plana:

- importação como binário cru, base `0x0`, linguagem `x86:LE:16:Real Mode`;
- sementes em `0x100d0` e nos alvos de chamadas diretas dentro de
  `0x100d0–0x13a2f`;
- um arquivo `.c` por função, com `// address`, `// body` e
  `// calling_convention`;
- `index.json` com a lista de funções.

Limitações importantes:

- O decompilador não preserva os argumentos das chamadas `INT 21h`; elas
  aparecem como `swi(0x21)` e perdem `AH`, `AL`, `DX`, `CX`. Para chamadas de
  DOS, use o disassembly cru (`objdump`) e leia os registradores antes do
  `int 0x21`.
- Algumas fronteiras de função estão erradas. `0x100d0` foi fundida com o loop
  de título porque o fluxo segue um `jmp` para `0x122d5`.
- Endereços são lineares; em DOS o mesmo byte tem vários aliases
  `segmento:offset`.

### Chamadas de sistema já localizadas

| Endereço | Papel |
|---|---|
| `0x11679` | Carrega `DETECTIV.DAT` (0x120 bytes em `0xDE6A`) e `HALLFAME.DAT` (0x232 bytes em `0xDFD1`). |
| `0x1198f` | Salva os mesmos dois arquivos. |
| `0x10fef` | Varre os arquivos de cidade, abre cada um, carrega o trailer e o registro 1, monta a lista de cidades. |
| `0x138c9` | Abre um recurso, lê o header de 6 bytes (`u32 offset`, `u16 tamanho`), faz seek, aloca e lê o bloco; devolve buffer com o handle na primeira word. |
| `0x1384f` | Procura um id no trailer carregado, faz seek para `payload_offset`, lê `payload_length` bytes e valida o checksum aditivo. |
| `0x12537` | Wrapper de `0x1384f` que tenta reabrir o disco (`0x10ba7`) quando o registro não é encontrado. |
| `0x138be` | Fecha o recurso. |

## Nomes descritivos e auditoria de compilação

`assets/extracted/1986/ghidra-named/` é uma cópia legível de `ghidra-unpacked/`. O script
troca `FUN_1000_xxxx` pelo nome em `function-names.json` e acrescenta uma
linha `// role:` com o papel da função. O mapa completo está em
`ghidra-named/FUNCTIONS.md`.

```bash
python3 -I tools/rename_decompiled.py   # gera ghidra-named/
python3 -I tools/compile_audit.py       # compila cada função com gcc
```

A auditoria gera `build/compile-audit/src/*.c` (cada função em uma unidade de
tradução, com shim dos tipos do Ghidra) e compila com `gcc -std=gnu89 -c`.
Resultado atual: **131/131 objetos, 0 falhas** (`build/compile-audit/REPORT.md`).

Isso prova apenas que o pseudocódigo é C sintaticamente válido no Linux. Ele
**não é executável**: os acessos a `*(int *)0x1aa` são endereços absolutos de
DS, os argumentos perdidos nos registradores não foram recuperados e as
chamadas `INT 10h`/`INT 21h`/portas são stubs. Para rodar a lógica é preciso
uma camada de rehost DOS (memória DS de 64 KiB + serviços de arquivo/vídeo) ou
reimplementar o núcleo.

## `.CIT` — cidades

Formato e saída documentados em `cit/README.md`.

Resumo:

```
u32 trailer_offset
u16 trailer_length
    registros (começam em 6)
    trailer: u16 reservado, u16 count,
             count × { u16 id, u32 offset, u16 length }
```

Cada payload termina em 1 byte de checksum (soma dos bytes & 0xFF). Os ids são:

- `1` cidade + coordenadas de mapa;
- `2` gráfico comprimido (164×68?);
- `3` descrições;
- `4` itens/souvenires;
- `100` lista de categorias de pista disponíveis;
- `101–112` templates de pista (`@1` suspeito, `@2` a confirmar).

## Estrutura

`reference/` guarda apenas documentação versionada. A arte e os dados
derivados ficam em `assets/extracted/` (ignorado), separados dos originais em
`assets/originals/` (também ignorado).

```
reference/                    # versionado, sem assets
├── README.md
├── screens-1986.md
├── diffs-1986-1990.md
├── f11-vectors.md
├── rea-evaluation.md
├── audio/README.md
└── 1990/                     ← formato 1990 (fase 2; ainda ignorado)

assets/extracted/1986/        # ignorado pelo git
├── unpacked/
│   ├── CARMEN_UNPACKED.BIN
│   ├── packed-metadata.json
│   └── relocations.json
├── ghidra-unpacked/
│   ├── index.json
│   └── functions/0xADDR.c
├── ghidra-named/
│   ├── FUNCTIONS.md
│   ├── index.json
│   └── functions/0xADDR.c      ← nomes descritivos
├── graphics/                    ← decodificado (ver graphics/README.md)
│   ├── README.md
│   ├── manifest.json
│   ├── cities/*.png             ← 30 ilustrações, 136×164
│   └── resources/*.png          ← 73 recursos de CARMEN.DAT
├── cit/
│   ├── README.md
│   ├── index.json
│   ├── cities/*.json
│   └── graphics/*.bin
├── strings/
│   ├── unpacked-strings.tsv     ← use este
│   └── carmen-exe-strings.tsv   ← empacotado/obsoleto
├── carmen-dos-decompiled/       ← OBSOLETO (empacotado)
└── derived/                     ← OBSOLETO (empacotado)

assets/extracted/1990/enhanced-1990/   # ignorado pelo git
└── CARMEN_ENHANCED_UNPACKED.bin + metadata.json + relocations.json
```

## Como regenerar

```bash
cd <raiz do repositório>

# 1. descompactar (estático; não executa o binário)
python3 -I tools/unpack_carmen.py

# 2. strings da imagem real
python3 -I tools/extract_strings.py assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN \
  --unpacked

# 3. dados das cidades
python3 -I tools/extract_cit.py

# 4. gráficos (cidades + CARMEN.DAT) para PNG
python3 -I tools/decode_graphics.py

# 5. decompilação (Ghidra headless)
rm -rf /tmp/ghidra-carmen && mkdir -p /tmp/ghidra-carmen
/opt/ghidra/support/analyzeHeadless /tmp/ghidra-carmen carmen-unpacked \
  -import assets/extracted/1986/unpacked/CARMEN_UNPACKED.BIN \
  -processor 'x86:LE:16:Real Mode' \
  -loader BinaryLoader -loader-baseAddr 0x0 \
  -scriptPath tools/ghidra \
  -postScript ExportUnpacked.java assets/extracted/1986/ghidra-unpacked 0x100d0 0x13a30
```

Os diretórios obsoletos não são regenerados.

## Limitações conhecidas

- Pseudocódigo do decompilador não é o código original.
- Análise estática DOS não emula BIOS, interrupções, portas nem o stub de
  descompactação; por isso a descompactação foi feita por script próprio.
- DGROUP inclui BSS: variáveis existem em memória, mas não têm conteúdo
  inicial no arquivo.
- A semântica dos templates `@1`/`@2` e das categorias 1–12 ainda está sendo
  confirmada no código.
- O empacotamento bit a bit dos glifos da fonte (localizada em `DS:0x573`)
  ainda não foi fechado; o resto do pipeline gráfico está decodificado em
  `graphics/README.md`.

## Lógica de caso já confirmada

- Suspeitos: 10 no total (Carmen + 9 comuns). Registro compacto com 6 `u16`
  de atributo e nome NUL em `+0xC`; o 6º atributo é preferência alimentar e
  não entra no mandado.
- Mandado: compara os 5 primeiros atributos (sexo, hobby, cabelo, marca,
  automóvel) contra a tabela; só grava `[0x192]` se houver exatamente um
  suspeito compatível.
- Prisão: `[0x192]` (mandado) vs `[0x1B0]` (suspeito real).
  - iguais e `[0x192] == Carmen` → `catch_carmen_retire`;
  - iguais e suspeito comum → `case_success_epilogue`;
  - sem mandado (`[0x192] == 0`) → `arrest_no_warrant`;
  - diferente → `wrong_suspect_message`.
- Sucesso: incrementa casos do detetive em `[0x1AA]`; rank vem de
  `0xDE0D` (`1,2,2,2,3,3,3,4,4,4,5,5,5,5`) e os nomes de `0xDE2B`
  (Rookie, Sleuth, Private Eye, Investigator, Ace Detective).
- `DETECTIV.DAT`: contador `u16` em `0xDE6A`, até 13 registros de 22 bytes
  (nome de 20 + `u16` casos em `+0x14`), arquivo de `0x120` bytes.
- `HALLFAME.DAT`: contador `u16` em `0xDFD1`, até 28 nomes de 20 bytes,
  arquivo de `0x232` bytes.
- Ao completar 13 casos, o próximo sign-on ativa o final com Carmen.

## Gráficos (decodificados)

Toda a arte é **bitmap raster retangular** em CGA modo 4 (320×200, 2 bits
por pixel, paleta 1: preto/ciano/magenta/branco). Não há tilemap, vetor nem
sprite de hardware. O detalhe completo está em `graphics/README.md`.

- Cabeçalho de imagem de 6 bytes: `rows`, `width_units` (1 unidade = 2 px),
  `stride` (= `width_units/2`). Largura física = `4*stride`.
- Compressão RLE variante PackBits: controle com sinal; `n>=0` copia
  `n+1` literais, `n<0` repete o próximo byte `-n` vezes. Alguns recursos
  são gravados crus (payload do tamanho exato).
- Blit retangular com clipping em `0x12f8c`; blit com OR (texto/padrões)
  em `0x12e92`; cópia tela→tela em `0x13066`.
- Coordenadas lógicas de 160×200 (x em unidades de 2 px).
- Ilustração de cidade: 136×164, desenhada em (20, 32); validada pixel a
  pixel contra captura do DOSBox.
- `CARMEN.DAT` (36.666 bytes) tem 73 recursos: landmarks, teclado do
  terminal, mapa-múndi, retratos/animações, cela, fachada da ACME,
  logotipos e retrato da Carmen.

## Versões 1990 e 1992

- `1990/README.md` — formatos de dados, texto e imagem do Enhanced VGA.
- `1990/mode4.md` — layout LZSS em colunas.
- `1990/palette.md` — paleta por cidade e placeholders de pronome.
- `1990/fonts.md` — as três fontes bitmap proporcionais (`small`, `body`,
  `narrow`), formato e extração.
- `1990/bmp-screens.md` — inventário das 21 telas BMP.
- `1990/ui-layout.md` — fluxo e layout da UI 1990 (spec do port).
- `diffs-1986-1990.md` — comparação estrutural 1986/1990/1992.

Os artefatos derivados (imagem descompactada, BMPs, capturas, Ghidra) ficam em
`assets/extracted/1990/` e não são versionados.

## Próximos passos

- 1986: o port Godot está em `godot/`; telas em `screens-1986.md`, áudio em
  `audio/README.md`.
- 1990: formatos em `1990/`, spec de UI em `1990/ui-layout.md`, pack em
  `godot/assets/generated-1990/` (ignorado). O port depende do pack de UI do
  `CARMEN.DAT`.
- 1992: inventário em `diffs-1986-1990.md` §10; ainda sem modo jogável.
