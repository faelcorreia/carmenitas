# Engenharia reversa com REA

> Documento interno. Não contém assets, textos nem pseudocódigo do jogo
> original. Imagens, wrappers, snapshots e pseudocódigo gerados são artefatos
> derivados: ficam em `build/` ou `reference/` (ignorados) e nunca são
> publicados ou versionados.

## Quando usar

Use o REA para perguntas **estáticas** sobre o binário original:

- localizar uma função, um call site ou uma referência;
- recuperar a lógica de uma função (pseudocódigo/assembly com endereço);
- comparar versões (1986/1990/1992) quando a pergunta é de código;
- confirmar um endereço ou um campo de estrutura antes de implementar.

Não use para comportamento em execução (leitura do PIT, interrupções DOS,
capturas de tela, áudio tocado): nesses casos o DOSBox e as capturas do
projeto continuam sendo a evidência. O REA não executa o alvo.

## Pré-requisitos

- `rea` >= 6.7.0 no PATH (a CLI basta; o MCP é opcional e exige reiniciar a
  sessão do agente).
- Ghidra 12.1.x instalado (`rea doctor` deve mostrar `ghidra`,
  `ghidra-headless` e `ghidra-native_decompiler` saudáveis).
- Provider `ghidra` em todas as chamadas (`--provider ghidra`).

## Fluxo padrão

1. **Obtenha a imagem certa.** Para os EXEs do projeto, use a imagem
   descompactada e base 0 produzida por `tools/unpack_carmen_enhanced.py`,
   `tools/unpack_carmen_deluxe.py` ou pelo descompactador do 1986. Não analise
   o EXE empacotado: o Ghidra veria o stub do packer.
2. **Dê um envelope MZ à imagem flat.** O lane DOS do REA usa `MzLoader`
   (16-bit real mode) e não aceita imagem raw. Use
   `tools/mz_wrap.py` para gerar o wrapper em diretório ignorado:

   ```bash
   python3 -I tools/mz_wrap.py \
       --packed versions/deluxe-1992-vga/source/CARMEN.EXE \
       --image build/deluxe-1992/CARMEN_UNPACKED.BIN \
       --out build/rea/deluxe_wrapped.exe
   ```

   Ou passe `--ip/--cs/--ss/--sp` explicitamente quando não houver header
   privado. O wrapper não aplica relocações (mesma convenção base 0 da
   referência do projeto).
3. **Abra com snapshot.** A análise do Ghidra roda uma vez e fica em cache:

   ```bash
   rea inspect build/rea/deluxe_wrapped.exe --provider ghidra \
       --snapshot build/rea/deluxe_snapshot.json --json > build/rea/inspect.json
   ```

   Redirecione para arquivo; não despeje o JSON no contexto.
4. **Consulte uma função com filtro.** O dossiê completo é grande; peça só o
   que interessa:

   ```bash
   rea function build/rea/deluxe_wrapped.exe 0x19A6A \
       --snapshot build/rea/deluxe_snapshot.json \
       --filter-output normalized_result.pseudocode,normalized_result.procedure \
       --json > build/rea/flight.json
   ```

   Para assembly pontual, use `normalized_result.assembly`; para call sites,
   `normalized_result.referenced_names`/`callees`.
5. **Meça o custo** antes de mandar para o contexto:

   ```bash
   rea function ... --filter-output normalized_result.pseudocode --token-count
   ```
6. **Registre a evidência**: endereço da imagem, endereço linear, comando,
   hash do snapshot e a conclusão. Nada de pseudocódigo do original em
   documento versionado.

## Endereços

O `MzLoader` carrega o módulo no segmento `0x1000`. Portanto:

```
endereço_linear = 0x10000 + offset_na_imagem
```

Exemplo: a função no offset `0x9A6A` da imagem do deluxe aparece como
`0x19A6A`. Referências de dados no pseudocódigo (`0x2108`, `0x3C`…) podem ser
offsets de `DS`/de segmento, não endereços lineares; confira com
`normalized_result.segments`, `read-bytes` ou `address-to-file-offset`.

## Disciplina de tokens

| Consulta | Custo medido |
|---|---:|
| dossiê completo de `rea function` | ~100 mil tokens |
| `--filter-output normalized_result.pseudocode` | ~1 mil tokens |
| `rea inspect` | poucos milhares |

Regras:

- sempre `--snapshot` para não repetir a análise;
- sempre `--filter-output` (ou `--token-limit`) para o que vai ao contexto;
- redirecione a saída para arquivo e leia só os campos necessários;
- use um subagente quando a investigação exigir muitas chamadas, para manter
  o contexto principal pequeno.

## Limitações

- Sem execução: não modela PIT, `INT 21h`, portas, automação de teclado nem
  self-modifying code.
- O wrapper MZ é sintético; a tabela de relocação não é aplicada.
- Fronteiras de função e tipos do decompilador podem estar errados; confirme
  no assembly quando a conclusão for crítica.
- O MZ lane usa `MzLoader` com segmento fixo; endereços de outros segmentos
  exigem verificação da tabela de segmentos.

## Fallback manual

Use `objdump -D -b binary -m i8086` ou o Ghidra direto quando:

- o REA não aceitar o formato (raw 16-bit sem envelope, overlay);
- a fronteira de função do Ghidra estiver errada;
- a pergunta for de execução (aí a evidência é DOSBox).

## Exemplo já validado

Deluxe 1992, condição de `flight`: imagem `0x9A6A` → linear `0x19A6A`. O REA
mostrou a distância Euclidiana ao quadrado, o índice `[DS:0x2108]`, os limites
em `DS:0x1F98`/`DS:0x1F9A` (`0x3C`/`0x48`) e os buckets 0/1/2 → cues
30/31/32. Detalhes e contagens em `reference/rea-evaluation.md` (ignorado).

## Publicação

Wrapper, snapshot, pseudocódigo, assembly e qualquer imagem descompactada são
derivados do jogo original. Mantenha em `build/`/`reference/` e nunca publique,
verse ou redistribua.
