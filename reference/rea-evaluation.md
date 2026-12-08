# Avaliação do REA na ER restante — 02/11/2026

> Documento versionado, sem assets. Não redistribuir binários nem
> pseudocódigo do original; os artefatos ficam em `build/` e
> `assets/extracted/` (ignorados).

## Setup

- `rea 6.7.0` (CLI; o MCP não está registrado nesta máquina) e Ghidra 12.1.2
  (`rea doctor` saudável para `ghidra`, `ghidra-headless` e decompiler).
- Alvo: deluxe 1992. `CARMEN.EXE` empacotado (MZ, 142.895 bytes) e imagem
  descompactada base 0 de 142.671 bytes (`tools/unpack_carmen_deluxe.py`).
- O REA só admite DOS 16-bit real mode via MZ (`MzLoader`). Como a imagem é
  flat, foi gerado um wrapper MZ mínimo em `build/rea/` (ignorado):
  `python3 -I tools/mz_wrap.py --packed CARMEN.EXE --image CARMEN_UNPACKED.BIN
  --out build/rea/out.exe` (wrapper versionado; testado byte a byte contra o
  wrapper do experimento).
  O wrapper copia `ip/cs/ss/sp` do header privado em módulo `0x21F60`, usa
  header de `0x200` bytes, sem relocações, e módulo = imagem. O Ghidra carrega
  o módulo no segmento `0x1000`, então `linear = 0x10000 + offset_imagem`.

## Comandos

```bash
rea inspect build/rea/deluxe_wrapped.exe --provider ghidra \
  --snapshot build/rea/deluxe_snapshot.json --json
rea function build/rea/deluxe_wrapped.exe 0x19A6A \
  --snapshot build/rea/deluxe_snapshot.json --json
rea function build/rea/deluxe_wrapped.exe 0x19A6A \
  --snapshot build/rea/deluxe_snapshot.json \
  --filter-output normalized_result.pseudocode --token-count
```

## Custo em tokens

| Saída | Tamanho | Tokens (`--token-count`) |
|---|---:|---:|
| dossiê completo de `rea function` | 418.755 B | 100.791 |
| `--filter-output normalized_result.pseudocode` | 4.346 B (com procedure) | 955 |
| `rea inspect` | 5.521 B | — |

O dossiê cru é grande demais para consumo direto. Com snapshot + filtro, a
resposta útil fica em ~1k tokens; o custo pesado (análise Ghidra) acontece uma
vez e fica no snapshot.

## Achado: condição de `flight` no deluxe

Função da condição: imagem `0x9A6A`, linear `0x19A6A` (669 procedimentos no
binário analisado).

Pseudocódigo/assembly provam:

1. `dy = p1[1] - p2[1]`, `dx = p1[0] - p2[0]`; a distância é a soma dos
   quadrados (32 bits), não Manhattan:
   `d = dy*dy + dx*dx` (`CALLF 0x1000:96fe` duas vezes + `ADD/ADC`).
2. `BX = [DS:0x2108] * 4`; o índice ativo é a word em `DS:0x2108`.
3. Limite inferior T1: segmento `[DS:0x1F98]`, words `ES:[BX+0x3C]`
   (low) e `ES:[BX+0x3E]` (high). Se `d < T1` → `local = 0`.
4. Limite superior T2: segmento `[DS:0x1F9A]`, words `ES:[BX+0x48]`
   (low) e `ES:[BX+0x4A]` (high). Se `d > T2` → `local = 2`; caso
   contrário `local = 1`.
5. O cue é `local + 0x1E` (`FUN_1000_7d6e(local + 0x1E)`), ou seja, ids
   **30/31/32** conforme o bucket.

Correção em relação à F13b: os limites não ficam em `0x1FA6`; a evidência de
assembly mostra os segmentos em `DS:0x1F98`/`DS:0x1F9A` e os offsets
`0x3C`/`0x48` indexados por `[0x2108]`. Os valores `{400,400,400}` e
`{4900,4900,36}` registrados na F13b continuam a ser a melhor pista para o
conteúdo das tabelas, mas não foram reconferidos nesta rodada.

Pendente para um alias fiel: o que exatamente `[0x2108]` seleciona (0..2) e
quais pontos `p1`/`p2` o chamador passa. A classificação em três buckets e a
fórmula Euclidiana estão provadas.

## Veredito

- **Ajuda** para ER pontual e para responder perguntas de lógica: a
  pseudocódigo de 16-bit do Ghidra é legível e o filtro reduz ~100x o custo em
  tokens.
- **Não usar sem filtro**: o dossiê padrão é grande (evidência completa).
- O wrapper MZ é um artefato derivado; fica em `build/` e nunca deve ser
  publicado. A análise não aplica relocações (mesma convenção base 0 da
  referência do projeto).
