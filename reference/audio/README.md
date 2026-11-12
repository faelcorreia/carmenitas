# Áudio — Carmen Sandiego (DOS, 1986, 1990 e 1992)

> **Uso interno / pesquisa.** Este documento descreve os formatos de som dos
> binários originais. As sequências de notas, samples e músicas extraídas do
> jogo **não são versionadas**: o conversor as grava em
> `godot/assets/generated/` (ignorado) e os WAVs de demonstração vão para
> `build/audio/` (ignorado). Nada aqui contém samples, gravações ou arquivos
> de áudio do original.

A seção inicial cobre a versão **1986** (PC speaker). A versão **1990**
(enhanced VGA) usa `MIDISND.DAT`/`DIGISND.DAT` e está na seção
[Versão 1990](#versão-1990-enhanced-vga). O modo 1986 continua sendo o padrão
do port; o pack 1990 é opcional.

## Resumo

O jogo não usa arquivos de áudio. Ele programa o **canal 2 do PIT 8253/8254**
para gerar tons no alto-falante de 1 bit do PC e usa o **timer do canal 0**
reprogramado para contar a duração de cada nota. As músicas e efeitos são
tabelas de pares `{frequência Hz, duração em ticks}` no segmento de dados.

O formato foi recuperado por disassembly estático (`objdump -D -b binary -m
i8086`) da imagem `reference/unpacked/CARMEN_UNPACKED.BIN`, base 0. A
reprodução é determinística: mesma tabela → mesmo PCM.

## Formato das notas

Cada registro tem **4 bytes**, little-endian:

| Offset | Tipo | Campo |
|---|---|---|
| `+0` | `u16` | frequência em Hz; `0` = pausa (alto-falante desligado) |
| `+2` | `u16` | duração em ticks do timer reprogramado |

- Um registro com **duração 0** encerra a sequência e não toca nada.
- Sequências não têm cabeçalho, contagem nem checksum: terminam no primeiro
  registro com duração 0.
- A tabela é percorrida de 4 em 4 bytes; a frequência e a duração são lidas
  sem sinal.

## Reprodução no original

| Endereço | Papel |
|---|---|
| `0x129a9` | `play_sound`: recebe o ponteiro da sequência em `BX`, grava `DS:0x92`, carrega a duração em `DS:0x90` e programa o canal 2. |
| `0x12984` | Chamado a cada tick do timer: decrementa `DS:0x90`; quando chega a 0, avança `DS:0x92` em 4 e chama `0x129a9` para a próxima nota. |
| `0x1299c` | `stop_sound`: zera `DS:0x90` e limpa os bits 0/1 da porta `0x61` (alto-falante desligado). |
| `0x129e7` | `wait_sound_done`: chama `0x127ee` enquanto `DS:0x90 != 0`. |
| `0x10f54` | Tratador do `int 8` (IRQ0): encadeia o vetor antigo a cada 4 ticks, decrementa contadores e chama `0x12984` em todo tick. |
| `0x10d01` | Instala `0x10f54` no vetor `int 8` (`int 21h/AH=25h`, `AL=8`, `DX=0x0e84`, com `CS=0x100d`, o que dá linear `0x10f54`) e reprograma o canal 0 do PIT. |

Programação do canal 2 em `0x129a9`:

```
out 0x43, 0xB6            ; canal 2, acesso lo/hi, modo 3 (onda quadrada), binário
divisor = 0x1234DE / freq ; divisão inteira de 32 bits
out 0x42, divisor & 0xFF
out 0x42, divisor >> 8
porta 0x61 |= 0x03        ; bit 0 = gate do canal 2, bit 1 = dados do speaker
```

Silêncio (`freq == 0` ou `DS:0x8e == 0`): `porta 0x61 &= 0xFC`. A duração
continua sendo contada pelo timer, então `freq == 0` é uma pausa com a mesma
temporização de uma nota.

### Timer e duração

Em `0x10d01` o canal 0 é reprogramado com `out 0x43,0x36`, `out 0x40,0` e
`out 0x40,0x40`, ou seja, divisor `0x4000`. Com o clock do PIT de
1193182 Hz (`0x1234DE`):

```
tick_hz = 1193182 / 16384 = 72.8260498046875 Hz
tick    = 16384 / 1193182 = 0.0137279... s  (~13.73 ms)
duração = ticks * tick
```

Os valores de frequência da tabela são a intenção musical; no hardware a
frequência real é `1193182 / floor(1193182 / freq)`, ligeiramente diferente
por causa da divisão inteira.

## Ligar/desligar o som

- Flag `DS:0x8e`: `0` = som desligado. Qualquer valor diferente de zero =
  ligado; o jogo começa ligado.
- `0x127ee`: ao receber o código de tecla `0x13` (**Ctrl+S**) faz
  `NOT WORD DS:0x8e`; se o resultado for 0, chama `0x1299c` (silencia) e
  mostra a string de status em `0xFEF7`; se religar, mostra a string em
  `0xFF02`. O conteúdo dessas strings não é reproduzido aqui (regra de não
  distribuir textos extraídos); o conversor as expõe como `sound_off` e
  `sound_on` em `program.json`. A mensagem é exibida por uma caixa acionada
  por `0x13765`/`0x128a8` e fechada com `0x1380f`.
- O mesmo `0x127ee` também trata outras teclas (0x12, 0x04, 0x06, 0x09,
  0x0c, 0x16); o Ctrl+S é o único relacionado a áudio.

## Tabelas localizadas

Nomes são rótulos descritivos deste projeto, não símbolos do binário.
Offsets são lineares na imagem descompactada (DGROUP, `DS:offset`).

| Nome | Offset | Notas |
|---|---|---|
| `title_jingle` | `0x0094` | jingle de alerta (nome historico; toca na introducao e na chegada ao esconderijo — ver call sites) |
| `title_theme` | `0x00B8` | tema do título |
| `key_beep` | `0xEADE` | bipe de tecla/confirmação |
| `clock_tick` | `0xFF42` | tique do relógio |
| `flight` | `0xFF56` | efeito de viagem |
| `investigate_arrival` | `0xF9C3` | chegada/abordagem de pista |
| `investigate_theme` | `0xFA7B` | tema de investigação |
| `success` | `0xF9E7` | fanfarra de sucesso |
| `failure` | `0xF997` | som de falha |

Existem ainda dois grupos de sequências alternativas, com contador `u16` e
tabela de ponteiros `u16` (offsets na imagem):

| Grupo | Contador | Tabela de ponteiros |
|---|---|---|
| `group_1` | `0xFAA3` | `0xFAA5` |
| `group_2` | `0xFA1B` | `0xFA1D` |

Cada grupo tem 3 entradas na versão 1986; o jogo sorteia uma em tempo de
execução com o LCG (`0x1268d`, semente em `DS:0x7a`). O conversor expõe as
entradas em `program.json` (`sounds.random_groups`).

### Call sites no binário (F12)

Sequências confirmadas por disassembly de `CARMEN_UNPACKED.BIN`
(`objdump -D -b binary -m i8086`). Endereços lineares; os offsets de dados
são `DS:offset`.

| Cue | Call site | Contexto/condição |
|---|---|---|
| `title_jingle` (`0x0094`) | `0x12305`, na introdução (bloco fundido em `0x100d0`) | Depois do script `0xFDDB` (`play_intro_script`) e antes dos textos `0xFB86`/`0xFBAE`; o tema `0x00B8` toca em seguida, em `0x123E8`, e o bloco volta para `0x122DB`. |
| `title_jingle` (`0x0094`) | `0x11C71`, em `city_map_investigate` (`0x11AAA`) | Chegada ao esconderijo: depois de `investigate_arrival` (`0xF9C3`, `0x11C46`) e `investigate_theme` (`0xFA7B`, `0x11C58`) e da mensagem `0xF76E` (`0x11C5E`); antes da comparação mandado × suspeito (`0x192` × `0x1B0`, `0x11C88`). O original espera o som terminar (`0x129E7`) antes dos desfechos. |
| `group_1` (contador `0xFAA3`, tabela `0xFAA5`) | `0x11D59`, em `city_map_investigate` (`0x11AAA`) | Chegada a um local que não é o esconderijo, com `DS:0x4 == DS:0xA` (cidade atual = cidade do suspeito). O índice vem de `rng_range(count-1)` (`0x1268D`) e a entrada é tocada por `0x129A9`, seguida de `0x129E7`. Entradas: `0xFAAB`, `0xFACB`, `0xFAE3`. |
| `group_2` (contador `0xFA1B`, tabela `0xFA1D`) | `0x11D80`, em `city_map_investigate` (`0x11AAA`) | Chegada a um local que não é o esconderijo, com `DS:0x4 == DS:0xE` (cidade que o suspeito acabou de deixar) e latch `DS:0xEC04` não nulo (`xchg` em `0x11D78`). O latch é armado por `move_suspect` (`0x1206C`) quando `DS:0x12 != 0` antes do incremento. Depois do som, o original sorteia um script em `0xF81F`/`0xF821` e mostra a mensagem de capanga (`0xF739`) somente se `DS:0x12 < 3`. Entradas: `0xFA23`, `0xFA3F`, `0xFA63`. |

Conclusões da F12:

- Os dois grupos são realmente tocados; não são resíduo. `group_1` e
  `group_2` estão integrados no port (ver mapeamento abaixo).
- `title_jingle` é realmente tocado, mas nos dois pontos acima. O port não
  reproduz a sequência de introdução (`0x122DB`–`0x12419`) e, na chegada ao
  esconderijo, vai direto ao desfecho; por isso a cue continua extraída no
  pacote e **não** é disparada em gameplay, em vez de receber um gatilho
  inventado. O nome `title_jingle` é histórico: não toca na tela de título
  (`0x1241A`, que não chama `0x129A9`).

### Uso no port Godot (aproximação)

O mapeamento abaixo é uma escolha de fidelidade do port. A última coluna
indica se o gatilho foi confirmado no binário (F12) ou é aproximação.

| Momento | Cue | Evidência |
|---|---|---|
| primeira interação no título; avançar o título | `title_theme` (música) | aproximação (o original toca `0x00B8` na introdução/desfecho) |
| digitar/submeter o nome; confirmar menus; mandado | `key_beep` (efeito) | aproximação |
| viagem bem-sucedida | `flight` seguido de `clock_tick` | aproximação |
| investigar a cidade onde o suspeito está (não-esconderijo) | `group_1` (variante rotativa) | confirmado (`0x11D59`) |
| investigar a cidade que o suspeito acabou de deixar, latch armado | `group_2` (variante rotativa) | confirmado (`0x11D80`) |
| pista de cúmplice (modo antigo, sem grupo no pacote) | `investigate_arrival` | fallback |
| pista suspeita | `investigate_theme` | aproximação |
| desfecho de sucesso/Carmen | `success` | aproximação |
| desfecho de falha | `failure` | aproximação |

O port escolhe a variante do grupo por rotação local (`group_1[0]`,
`group_1[1]`, …, voltando ao início). O original consome um draw do LCG em
cada `0x11D59`/`0x11D80`; repetir esse draw no port mudaria o estado
sorteado do caso, que é o objeto da F11. A rotação é só de apresentação e
fica documentada como aproximação.

### Rótulos corrigidos em `function-names.json` (F12)

- `0x12733`: era `init_sound_timer`; agora `init_joystick`. O corpo lê a
  porta `0x201` (game port) duas vezes via `0x12622` e guarda o byte de
  botões; o código de tecla `0x09` em `0x12838` o chama para ativar o modo
  joystick (mensagens `0xFEC7`/`0xFE9A`). Não é áudio.
- `0x129f2`: era `play_sound_struct`; agora `decompress_sprite`. O corpo
  multiplica `[SI]` por `[SI+4]`, aloca `tamanho+6` (`0x1332F`), copia o
  cabeçalho de 6 bytes e chama `0x139F7` (RLE) sobre o payload; o resultado
  é blitado por `0x13003`. Não é áudio.

As rotinas reais de áudio são `0x1299c`, `0x129a9`, `0x12984`, `0x129e7` e o
tratador `0x10f54`.

## Conversão para PCM

O decoder fica em `godot/src/core/pc_speaker.gd` e é puro (`RefCounted`,
sem `Node`, sem tempo real). Para cada nota:

```
amostras = round(ticks * 16384 * sample_rate / 1193182)
freq_efetiva = min(freq, sample_rate/2 - 1)   # proteção de Nyquist
inc = int(freq_efetiva * 2^32 / sample_rate)  # acumulador de fase Q32
sample[i] = +amplitude se fase < 2^31, senão -amplitude
fase = (fase + inc) mod 2^32
```

- PCM 16 bits mono little-endian, pronto para `AudioStreamWAV`
  (`FORMAT_16_BITS`).
- `freq == 0` gera zeros (pausa) com a duração calculada.
- Amplitude padrão `0x4000` (metade da escala); o alto-falante real é 1 bit,
  então a amplitude é apenas uma escolha de reprodução.
- O PCM é concatenado na ordem da tabela e para no primeiro registro com
  duração 0.
- A implementação usa aritmética inteira com acumulador de fase; duas
  execuções com a mesma sequência produzem bytes idênticos.

Exemplo sintético (não é uma tabela do jogo): 440 Hz por 18 ticks a 22050 Hz
= `round(18*16384*22050/1193182)` = 5450 amostras; a onda quadrada inverte
quando a fase cruza `2^31` (a cada 26 amostras no início).

## Reprodução no port Godot

- `godot/src/app/sound_board.gd` (`Node`) carrega `program.json` e cria um
  `AudioStreamWAV` por cue, com cache. Também carrega
  `sounds.random_groups`; `play_random_group(nome)` toca a próxima variante
  em rotação e registra `nome[índice]` como efeito atual.
- Autoplay: começa **mudo** (`enabled=false`, `unlocked=false`). A primeira
  interação (tecla ou toque) chama `notify_interaction()`, que libera e liga
  o som. Sem interação, nenhum `AudioStreamPlayer.play()` é chamado.
- Ctrl+S alterna o som como no original; ao desligar, `stop_all()` para os
  players. As strings `sound_on`/`sound_off` vêm de `program.json`.
- Em headless (`DisplayServer.get_name() == "headless"`) o board simula o
  estado de reprodução em vez de criar playbacks no servidor de áudio dummy.

## Como regenerar e validar

Da raiz do repositório:

```sh
# 1. extrai as tabelas do CARMEN.EXE para o pacote (ignorado)
python3 -I tools/build_resource_pack.py --source wiwics

# 2. testes do conversor e do decoder
python3 -I tests/test_build_resource_pack.py
godot --headless --path godot --script res://tests/run_tests.gd

# 3. decodifica as cues reais para WAV em build/audio/ (ignorado)
godot --headless --path godot --script res://tests/audio_demo.gd
```

O conversor valida as sequências (frequência máxima 20000 Hz, duração
máxima 8192 ticks, terminador obrigatório) e grava em `program.json`:

```json
{
  "sounds": {
    "format": "pc-speaker-notes",
    "format_version": 1,
    "pit_hz": 1193182,
    "timer_divisor": 16384,
    "tick_hz": 72.82605,
    "cues": { "<nome>": {"offset": "0x....", "notes": [[freq, ticks], ...]} },
    "random_groups": { "<nome>": {"count_offset": "...", "table_offset": "...", "entries": [...] } }
  }
}
```

## Aproximações e limites

- O tom é uma onda quadrada ideal de amplitude fixa; não há modelagem do
  filtro/amplificador do PC speaker nem do ruído do hardware.
- A frequência usada é o valor da tabela (Hz inteiros), não o divisor
  inteiro efetivamente gravado no PIT. A diferença é inferior a ~0,1% para
  as frequências usadas.
- O arredondamento de amostras por tick pode variar ±1 amostra conforme a
  taxa; a taxa do port é fixa em 22050 Hz.
- Frequências acima de Nyquist são limitadas; as tabelas reais estão bem
  abaixo disso.
- As durações são exatas em ticks; a conversão para segundos usa o clock
  nominal do PIT (1193182 Hz).
- Os `random_groups` tocam no port nos momentos confirmados (F12); a
  variante é escolhida por rotação local, não pelo draw do LCG do original,
  que fica para a F11. `title_jingle` segue sem gatilho no port porque os
  dois pontos do original (introdução e chegada ao esconderijo antes do
  desfecho) não existem como telas separadas no port.

# Versão 1990 (enhanced VGA)

> Escopo da F13a. A versão 1992 (`F13b`) não é coberta nesta seção; ver a
> seção «Versão 1992 (deluxe VGA)» adiante. Todos os dados
> abaixo vêm de disassembly estático de
> `reference/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin` (base linear 0) e
> da leitura dos DATs da cópia local; nenhum arquivo do original é
> versionado.

## Fontes e hashes

| Arquivo | Tamanho | SHA-256 |
|---|---:|---|
| `CARMEN.EXE` | 73709 | `b6c90177e91c0014d0a156808c51699b3a39a7c676ed823a29c608867247d92c` |
| `CARMEN_ENHANCED_UNPACKED.bin` | 117407 | `028a74eafd89de97a88d46c5f7aae299968bfdf15c99abfa0dc4cf47901c28d9` |
| `MIDISND.DAT` | 7548 | `3f15ac4a0c88bb5b064d3f4b5e58374558457a3a6ab6dcfc7db3b6d61722239e` |
| `DIGISND.DAT` | 82828 | `9994a0d8cefaac95a087ee68720d5764ff969aab17ff0cbaae978b68015552bf` |
| `DESKTOPD.CFG` | 55 | `3407cf583c99f91a1077c2261f0b113db9b1746b954c55417723e6b9696d0f86` |

Caminho local usado nos comandos: `versions/enhanced-1990-vga/source/`
(ignorado pelo git). O mesmo conteúdo estava em
`versions/enhanced-1990-vga/source` na análise; qualquer cópia com os hashes
acima serve.

## Container DAT (confirmado)

Os dois arquivos usam o mesmo container. Não há assinatura mágica.

```
cabeçalho (6 bytes)
  u32 trailer_offset
  u16 trailer_length
...
trailer (em trailer_offset, termina no EOF)
  u16 count
  count * { u16 id, u32 offset, u16 length }
...
registro (em offset)
  u8  checksum
  u8  data[length]
```

Invariantes verificadas nos dois arquivos reais:

- `trailer_offset + trailer_length == tamanho_do_arquivo`;
- `2 + count * 8 == trailer_length`;
- `offset >= 6`, `length > 0` e `offset + 1 + length <= trailer_offset`;
- `(checksum + soma(data)) & 0xFF == 0xFF`.

O checksum é o **primeiro** byte do registro; os dados começam em
`offset + 1` e ocupam exatamente `length` bytes. O próximo registro começa em
`offset + 1 + length` (os registros podem não estar em ordem de id).

| Arquivo | `trailer_offset` | `trailer_length` | Registros | Ids |
|---|---:|---:|---:|---|
| `MIDISND.DAT` | 7450 | 98 | 12 | 218–229 |
| `DIGISND.DAT` | 82690 | 138 | 17 | 200–216 |

`tools/carmen_audio_1990.py` (`parse_dat`) valida todas essas condições e
recusa o arquivo inteiro se qualquer checksum falhar.

## MIDISND.DAT — 12 SMFs padrão

Cada registro tem `data[0] == 0x02`; o arquivo MIDI começa em `data[1]`,
ou seja, no offset de arquivo `record_offset + 2`. O byte `0x02` não faz
parte do SMF.

Todos os 12 são SMF **formato 1**, divisão **480** ticks por semínima, com
eventos de tempo (meta `0x51`) e notas nos canais MIDI. O parser aceita
running status, meta eventos e sysex; o renderizador ignora sysex.

| Id | Trilhas | Notas | Duração musical | PCM renderizado |
|---:|---:|---:|---:|---:|
| 218 | 5 | 26 | 4.000 s | 4.350 s |
| 219 | 7 | 47 | 3.214 s | 3.564 s |
| 220 | 6 | 14 | 3.297 s | 3.647 s |
| 221 | 6 | 15 | 2.667 s | 3.017 s |
| 222 | 6 | 37 | 2.118 s | 2.468 s |
| 223 | 6 | 29 | 2.118 s | 2.468 s |
| 224 | 7 | 35 | 2.769 s | 3.119 s |
| 225 | 6 | 32 | 1.364 s | 1.714 s |
| 226 | 5 | 28 | 3.600 s | 3.950 s |
| 227 | 6 | 49 | 2.667 s | 3.017 s |
| 228 | 5 | 16 | 5.700 s | 6.050 s |
| 229 | 8 | 408 | 12.800 s | 13.150 s |

"PCM renderizado" inclui a cauda de 350 ms do sintetizador (ver
[Renderização](#renderização-e-licença)); a duração musical é a do SMF com
os eventos de tempo reais (padrão 500000 µs/semínima quando não há meta).

## DIGISND.DAT — 17 samples ADPCM

Cada registro tem 11 bytes de cabeçalho e um bitstream:

| Offset | Tipo | Campo | Observação nos 17 registros |
|---|---|---|---|
| `+0` | `u8` | flags | bit0 = comprimido (sempre 1); id 212 = `0x81` (bit7 também) |
| `+1` | `u16` | taxa | 11000 Hz em 16 registros; 8000 Hz só no id 209 |
| `+3` | `u16` | length | sempre 0 nos dados reais; campo preenchido na descompressão |
| `+5` | `u16` | loop | sempre 0; não há loop confirmado |
| `+7` | `u8` | formato | sempre `0xFF` |
| `+8` | `u16` | sample_count | quantidade de amostras descomprimidas |
| `+10` | `u8` | preditor inicial | primeira amostra do PCM |
| `+11` | — | bitstream | grupos de deltas cumulativos, MSB-first |

Codec (confirmado no decoder do binário, segmento `0xE4`, linear `0x7140`,
e nos 17 registros):

```
predictor = payload[10]
para cada grupo:
  code = le 3 bits
  se code == 7: delta = -128, fim do grupo
  senão:
    estado  = code + 2
    mascara = (0xFC << code) & 0xFF
    fim     = (0x02 << code) & 0xFF
    valor   = le estado bits
    se valor == fim: fim do grupo
    se valor & fim: valor |= mascara
    delta = valor (8 bits com sinal)
  predictor = (predictor + delta) & 0xFF
  emite predictor
para quando sample_count amostras foram emitidas
```

O PCM resultante é **8 bits sem sinal**, mono. O pack converte para 16 bits
com sinal por `(amostra - 128) << 8`, sem reamostragem.

Todos os 17 registros decodificam exatamente `sample_count` amostras e
consomem o bitstream com folga de 0 ou 1 byte no fim. O id 212 tem o bit7
de flags; o significado desse bit **não foi determinado** nesta fatia.

| Ids | Taxa | Amostras (min–max) | Duração (min–max) |
|---|---:|---:|---:|
| 200–208, 210–216 | 11000 Hz | 568 (213) – 13120 (200) | 52 ms – 1193 ms |
| 209 | 8000 Hz | 24871 | 3109 ms |

Mapa curto: 200/201 ~1,19 s; 202 755 ms; 203 471 ms; 204 271 ms; 205
253 ms; 206 107 ms; 207 103 ms; 208 575 ms; 209 3,1 s; 210 82 ms; 211
180 ms; 212 1,02 s; 213 52 ms; 214 163 ms; 215 687 ms; 216 271 ms.

**Desconhecido:** a semântica do campo `length`, o papel do bit7 de flags e
o volume/mixagem do driver original. Nada disso é inventado no pack.

## Seleção de dispositivo no `CARMEN.EXE` de 1990

A escolha é feita por **tokens na linha de comando**, não pelo
`DESKTOPD.CFG`. O parser `0x1FB4A` procura cada token (comparação sem
diferenciar maiúsculas/minúsculas) e grava um código em `[bp-0x26]`:

| Token | String em | Código | Inicialização observada |
|---|---|---:|---|
| `stdsnd` | `DS:0x1AD5` | 0 | nenhum driver externo; pula a inicialização |
| `adlib` | `DS:0x1ADC` | 1 | `E4:446C` |
| `gblast` | `DS:0x1AE8` | 2 | `E4:5592` |
| `sblast` | `DS:0x1AF4` | 3 | `E4:446C`/`E4:5592` (FM) + reset DSP `16A6:032E` |
| `covox` | `DS:0x1AE2` | 4 | `E4:5B0E`, após checagens de BIOS (`int 17h`) |
| `ibmg` | `DS:0x1AEF` | 5 | `E4:5E80` |
| `tandy` | `DS:0x1AFB` | 6 | `int 15h/AH=C0h` + `E4:6478` |

Ordem de teste em `0x103B2`–`0x1048D`: `stdsnd`, `adlib`, `covox`,
`gblast`, `ibmg`, `sblast`, `tandy`. Se `stdsnd` for encontrado, o fluxo
salta direto para `0x10503` com código 0. Sem nenhum token, o código
inicial também é 0 (`0x103A0`); portanto o padrão da 1990 é o caminho
"standard sound", sem carregar os DATs de áudio.

Em `0x104D7`–`0x10514` o código escolhe o recurso do driver:

- códigos 1–3 (AdLib/Game Blaster/Sound Blaster): recurso `100` via
  `E4:7C08`;
- códigos 4–6 (Covox/IBM Music/Tandy): recurso `101` (`0x108E6` ajusta
  `AX=0x65` e cai no mesmo `E4:7C08`);
- código 0: nenhum recurso.

O código e a porta são passados a `E4:4B0A` (linear `0x594A`). Para
`gblast` e `sblast`, um sufixo `21`–`26` no token escolhe a porta-base:
`0x1044F` exige `token[6] == '2'` e `token[7]` entre `'1'` e `'6'`, e
calcula `(dígito << 4) - 0x100`, ou seja `0x210`–`0x260` (por exemplo
`sblast22` → `0x220`). Sem sufixo, a porta fica nula e o driver usa o
padrão interno.

### Fallback

Não há cadeia de tentativa entre dispositivos. Se a inicialização do
dispositivo escolhido falha, `E4:4B0A` zera `[bp+0x0E]`; o código vira 0 em
`0x10503`, é gravado em `DS:0x2C94`, e os bits de capacidade permanecem
zerados. O jogo continua, mas não carrega `MIDISND.DAT` nem `DIGISND.DAT`.
Não foi encontrado caminho de "tentar AdLib, depois Sound Blaster, depois
PC speaker".

### Flags de capacidade e carga dos DATs

O driver atualiza `DS:0x2C95` durante a detecção/inicialização:

| Bit | Valor | Significado observado |
|---:|---:|---|
| 0 | `0x01` | áudio digital disponível (`DIGISND.DAT`) |
| 1 | `0x02` | sequência/MIDI disponível (`MIDISND.DAT`) |
| 2 | `0x04` | caminho FM/background; só é setado para códigos 1–3 |

O bit 1 é setado em `E4:5B1C` quando o driver registra o callback com
sucesso; o bit 0 é setado nos caminhos de inicialização de cada dispositivo;
o bit 2 aparece em AdLib/Game Blaster/Sound Blaster e é consultado em
`0x5C08` antes de `E4:61D6` (reprodução em background). O significado
musical exato do bit 2 **não** foi totalmente decompilado.

Depois da inicialização, em `0x10860`:

```
se DS:0x2C95 & 0x02: abre e carrega MIDISND.DAT (nome em DS:0x19A4)
se DS:0x2C95 & 0x01: abre e carrega DIGISND.DAT (nome em DS:0x198E)
sempre:             abre e carrega CITIES.DAT  (nome em DS:0x1982)
```

Se o DAT de áudio não puder ser aberto/carregado, o fluxo segue; o erro de
`CITIES.DAT` é fatal (`0x108B6`). O pack do port não reproduz essa falha de
carga: ele valida o próprio manifest.

### `DESKTOPD.CFG`

O arquivo tem 55 bytes e contém apenas nomes de programas e um timestamp
(`C.WORLD`, `CARMEN.EXE`, `ZZZ` e 6 bytes finais). Não há chave, seção ou
byte de seleção de áudio. A seleção de dispositivo da 1990 é exclusivamente
por linha de comando.

### MT-32 / MPU-401

Não há token `mt32`, `mpu`, `roland` ou equivalente no binário (a única
ocorrência de `MPU` é a substring de `COMPUTE`) nem nos DATs. A seleção
documentada acima não oferece MT-32. Não foi possível, nesta fatia,
determinar se os SMFs eram destinados a um driver AdLib/OPL2 específico nem
se havia suporte adicional não acionável por token; isso fica como
**desconhecido**, não como suporte presumido.

## Biblioteca de som e mapeamento de cues

Chamadas de efeito passam por uma biblioteca de ids:

| Endereço | Papel |
|---|---|
| `DS:0x398E` | banco/tabela de sons usado pelo dispatcher |
| `0x13F66` | `play_sound_id`: recebe o id e toca via biblioteca |
| `E4:4D8E` (linear `0x5BCE`) | dispatcher: testa `DS:0x2C95` e separa MIDI/digital |
| `E4:7C08` (linear `0x8A48`) | leitura preguiçosa do recurso do driver |
| `0x1356:0A89` (linear `0x13FE9`) | RNG do jogo (`0x000343FD`/`0x00269EC3`); `rng_range(n)` devolve 0..n inclusive |

### Confirmado por call site

| Evento/momento | Cue no pack | Evidência |
|---|---|---|
| tecla/backspace na entrada de texto | `id_211` (digital, 180 ms) | chamadas em `0xE1C2` e `0xE315` |
| suspeito foge | `id_226` (MIDI, 3,6 s) | `0x11F61`, logo após o ramo que desenha a mensagem de fuga (`DS:2234`/`DS:223F`) |
| fracasso por tempo de investigação | `id_225` (MIDI, 1,36 s) | `0x11EEF`, no ramo da mensagem de fracasso (`DS:21BE`/`DS:21CB`) |
| capanga | grupo `henchman` = `id_218`–`id_221` | `0x1328A` toca `218 + rng_range(3)`; o mesmo ramo desenha a mensagem de capanga (`DS:26EA`) em `0x13329` |

O grupo `henchman` corresponde a ids consecutivos sorteados no original.
O port não consome o draw do RNG do caso: escolhe a variante por rotação
local, como no áudio 1986, para não alterar o estado sorteado da F11.

### Sem mapeamento confirmado

Estes cues existem no pack, mas não receberam gatilho no port 1990:

| Id(s) | Onde aparece | Motivo para não mapear |
|---|---|---|
| `203`, `227`, `229` | `0x11FF7`, `0x12030`, `0x1204C` | cadeia de desfecho; a semântica de cada id não está fixada por texto/estado |
| `228` | `0x1206A` | idem; sem confirmação de qual desfecho |
| `206`, `207` | `0x130C9` | contexto sem texto que fixe a tela/estado |
| `222`–`224` | `0x13204` | ramo próximo do capanga, mas sem confirmação de evento |
| `209`, `212`, `217` | outros pontos | sem call site conclusivo nesta fatia |

No port, os nomes `title_theme`, `flight`, `clock_tick`,
`investigate_theme`, `investigate_arrival` e `success` permanecem **mudos**
no pack 1990. O manifest registra o motivo em `unmapped_port_cues`; nenhum
gatilho foi inventado.

## Renderização e licença

A decisão de F13a foi tentar um soundfont permissivo e, na falta de licença
verificável, implementar um sintetizador próprio. Um `FluidR3_GM.sf2` local
foi encontrado, mas a licença **não pôde ser verificada a partir do
arquivo**; ele não é usado, não é copiado e não é versionado.

O pack usa `tools/carmen_audio_1990.py` (`render_smf`):

- sintetizador determinístico de **FM de dois operadores** (aproximação
  OPL2/AdLib), 22050 Hz, mono, PCM 16 bits;
- programa GM → conjunto fixo de razão do modulador, índice de FM, ataque,
  decay, sustain e release (`_PROGRAM_VOICES`); programas sem entrada caem
  em três perfis por registro (grave/médio/agudo);
- canal 10 é tratado como percussão: altura determinística derivada da nota
  e ruído xorshift determinístico, sem samples;
- envelope linear por nota, mistura soma com clamp em `[-1, 1]`, amplitude
  `0.16 * velocity/127`;
- cauda de 350 ms após o último evento para o release;
- nenhum soundfont, sample ou gravação de terceiros. O manifest registra
  `"renderer.soundfont": null` e a licença como sintetizador próprio.

**Isto é uma aproximação, não o driver AdLib original.** Não há emulação de
registradores OPL2, curvas de envelope reais, LFO, feedback ou mixagem do
driver `E4` do jogo. O objetivo é reprodução determinística e utilizável,
não fidelidade bit a bit. As durações musicais e a partitura vêm dos SMFs;
timbre, volume e decaimento são escolha do port.

Os samples DIGISND não são sintetizados: são decodificados pelo codec acima
e convertidos linearmente para 16 bits. A taxa original (8000/11000 Hz) é
preservada no WAV; o `AudioStreamWAV` do Godot faz a reprodução na taxa do
arquivo.

## Pack gerado e runtime

O conversor grava em `godot/assets/generated/audio-1990/` (ignorado):

```
manifest.json
audio/midi_218.wav.bin ... audio/midi_229.wav.bin
audio/digi_200.wav.bin ... audio/digi_216.wav.bin
```

Contagens reais da cópia usada: **12 MIDI + 17 digitais = 29 cues**, 1
grupo aleatório, 29 WAVs. O manifest contém:

- `format` = `carmen-sandiego-1990-audio-pack`, `format_version` = 1;
- `source.files[]` com tamanho/SHA-256 de `MIDISND.DAT` e `DIGISND.DAT`;
- `renderer` com id/versão, taxa/canais/bits, `soundfont: null` e licença;
- `counts`, `cues` (id, tipo, taxa, amostras, duração, metadados SMF/DIGISND,
  caminho, tamanho e SHA-256 do WAV);
- `aliases` (`key_beep`, `suspect_fled`, `failure`) e `random_groups`
  (`henchman`) com a evidência de cada mapeamento;
- `unmapped_port_cues` com o motivo de cada cue sem gatilho.

O manifest real tem SHA-256
`72d8c00739fc4f5779988d9694d50ab7e76b58ea78dd15acbb64a5d1e99af080`
para a origem com os hashes acima. O manifest **não grava caminho absoluto**:
`source.root` é o identificador estável `enhanced-1990-vga`, e os arquivos de
origem entram só por nome, tamanho e SHA-256. Duas cópias em diretórios
diferentes produzem manifest e árvore byte a byte idênticos; o hash muda se
o texto de evidência mudar, mas os WAVs não.

### Seleção no port

- Padrão: `carmen/audio_pack="1986"` em `godot/project.godot`; o modo 1986
  não regride e continua usando `program.json` + PC speaker.
- Para usar o pack 1990: `carmen/audio_pack="1990"` ou, no export Web,
  `?audio_pack=1990` na URL. O valor é comparado exatamente.
- `godot/src/app/game_screen.gd` chama `SoundBoard.setup_1990()`; se o
  manifest/WAV falhar na validação, emite aviso e cai para o setup 1986.
- `godot/src/core/audio_pack_1990.gd` valida formato/versão, caminhos
  relativos terminando em `.wav.bin`, SHA-256 de cada arquivo, RIFF/WAVE PCM
  16 bits e 1–2 canais antes de expor os cues.
- `SoundBoard` mantém a política de autoplay: começa mudo, a primeira
  interação libera o áudio; Ctrl+S alterna on/off. `pack_kind` e
  `current_fx_sound` são publicados em `window.__carmenAudio` para o smoke.
- O `export_presets.cfg` inclui `assets/generated/audio-1990/*.json` e
  `assets/generated/audio-1990/audio/*.wav.bin` no export Web; sem o pack
  gerado o export continua válido e o port fica no 1986.

## Como regenerar e validar

Da raiz do repositório:

```sh
# só o pack 1990 (o --source 1986 é opcional)
python3 -I tools/build_resource_pack.py \
  --audio-1990-source versions/enhanced-1990-vga/source

# os dois packs juntos
python3 -I tools/build_resource_pack.py \
  --source wiwics \
  --audio-1990-source versions/enhanced-1990-vga/source

# testes do conversor (inclui fixtures sintéticas 1990)
python3 -I tests/test_build_resource_pack.py

# runner Godot (carrega o pack real se existir; senão imprime SKIP)
godot --headless --path godot --script res://tests/run_tests.gd
```

Saída esperada do conversor para a origem real (além das linhas do pack
1986, quando `--source` é passado):

```
pacote_audio_1990=.../godot/assets/generated/audio-1990
audio_1990_midi=12 audio_1990_digital=17 audio_1990_cues=29 audio_1990_grupos=1 audio_1990_arquivos=29
audio_1990_manifest_sha256=72d8c007...
```

Para inspecionar o container/codec sem gravar nada:

```sh
python3 -I - <<'PY'
import sys
sys.path.insert(0, "tools")
import carmen_audio_1990 as a
for name in ("MIDISND.DAT", "DIGISND.DAT"):
    data = open("versions/enhanced-1990-vga/source/" + name, "rb").read()
    records = a.parse_dat(data, name)
    print(name, len(records), [r.record_id for r in records])
    for r in records[:1]:
        if name == "MIDISND.DAT":
            smf = a.parse_smf(r.payload[1:], name)
            print(smf.fmt, smf.division, len(smf.notes))
        else:
            samples, info = a.decode_digisnd(r.payload, r.record_id)
            print(info, len(samples))
PY
```

`parse_dat` valida trailer e todos os checksums; `decode_digisnd` valida
flags/formato/taxa e a folga do bitstream; `parse_smf` valida os cabeçalhos
e eventos. Os testes sintéticos montam DATs com checksum correto, codec e
SMF mínimos, e verificam recusa de trailer/checksum inválidos, determinismo
do PCM e limpeza de saída antiga.

## Aproximações e desconhecidos (1990)

Confirmado:

- container, trailer, posição do checksum e fórmula;
- prefixo `0x02` dos SMFs, 12 ids, formato 1, divisão 480;
- cabeçalho DIGISND, codec, taxas 8000/11000 Hz e os 17 ids;
- tokens de dispositivo na linha de comando, códigos 0–6, portas
  `0x210`–`0x260` para `gblast`/`sblast` com sufixo, recursos 100/101;
- flags `DS:0x2C95` e carga condicional de `MIDISND.DAT`/`DIGISND.DAT`;
- ausência de seleção de áudio em `DESKTOPD.CFG`;
- call sites de `id_211`, `id_225`, `id_226` e do grupo `218`–`221`.

Aproximado/desconhecido:

- timbre, envelope, pan/volume e mixagem do sintetizador (aproximação, não
  driver original);
- semântica de `DIGISND.flags` bit7, `length` e `loop`;
- significado musical completo do bit 2 de `DS:0x2C95`;
- formato/conteúdo dos recursos de driver 100/101 do `CARMEN.EXE`;
- suporte a MT-32/MPU-401 (nenhuma evidência de token ou string);
- mapeamento de `203`, `206`, `207`, `209`, `212`, `217`–`229` fora os ids
  confirmados acima;
- comportamento interno de PC speaker da 1990 no caminho `stdsnd` (não
  decompilado nesta fatia; o 1986 permanece a referência).

# Versão 1992 (deluxe VGA)

A versão deluxe troca os dois DATs de áudio da 1990 por cinco arquivos com
container multi-grupo: `AUDIO.DAT` (listas de ids e scripts de animação),
`DIGISND.DAT` (PCM comprimido), `IBM_SND.DAT` (script de PC speaker),
`MIDISND.DAT` (SMF) e `MT32SND.DAT` (SMF). O pack 1992 é opcional e não
altera o padrão 1986 nem o pack 1990.

## Fontes e hashes

Cópia local em `versions/deluxe-1992-vga/source/` (fora do git):

| arquivo | bytes | SHA-256 |
| --- | ---: | --- |
| `AUDIO.DAT` | 159105 | `449a9f944714f4ae80a11ef11cac3f101e08f444e365eabc0c91368b64760a0a` |
| `DIGISND.DAT` | 1153217 | `f3e3feae4c7ff7909e519688edfbf3aac6d746e07efaa60c7c45f49c81338d64` |
| `IBM_SND.DAT` | 17970 | `0399027019ab023908694dd9736420822b0224d1c7acd965f9365d108c98797f` |
| `MIDISND.DAT` | 52617 | `a932c90959ae4791aa2535816488f5ba73ff0cb9ad247178f4c90a1fe8606f9c` |
| `MT32SND.DAT` | 12881 | `3d7d1b604ff802a693781dbf7d63a6548c7925030b7d762dc0486a7c59850b87` |
| `CARMEN.EXE` | 142895 | `9484b8db80135e6a645fabf40f229eee33aa8219ffc37421f1c4c5863ff2d6b4` |
| `CONFIG.DAT` | 28 | `0c8a51b9fb17cadfdf8c8148fd98a00f0cc29a521d2f3b85dc22f848585639de` |
| `SETUP.DAT` | 28 | `33e5e3884cec352494beb6d4b4246e4e08562d9dbc5b41db0bde1b1ddb04da79` |

## Container DAT (confirmado nos cinco arquivos)

```
0x00  u32 trailer_offset
0x04  u16 trailer_length          ; trailer_offset + trailer_length = tamanho
0x06  registros (checksum + dados), em qualquer ordem
trailer:
      u16 n_groups
      n_groups * { char tag[4]; u16 group_offset }   ; relativo ao trailer
      tabelas de grupo (em qualquer ordem dentro do trailer)
grupo:
      u16 count
      count * 11 bytes { u16 id; u32 offset; u16 length; u8 flags; u16 zero }
registro:
      data[offset] = checksum
      payload = data[offset+1 : offset+1+length]
```

Invariantes verificadas em 100% dos registros dos cinco arquivos:
`(checksum + sum(payload)) & 0xFF == 0xFF`; `offset + 1 + length <=
trailer_offset`; `group_offset` cai dentro do trailer; a soma dos grupos não
excede `trailer_length`. O loader do binário descarta o checksum, então em
memória `payload[0]` é o byte de formato. O campo `flags` do registro e o
`u16` final são preservados no manifest, mas o significado não foi provado.

Observação sobre a F2: o manifest de origem descreve o fim do registro como
`u16 type + u8 pad`; este conversor lê `u8 flags + u16 zero`. Os dois
descrevem os mesmos 11 bytes, porque os dois últimos são sempre `00 00` e o
único byte não-zero é o primeiro do tail (valores 0x00, 0x20 ou 0x40 em todos
os registros). O nome `flags` não implica semântica conhecida.

Grupos observados:

| arquivo | grupo | registros | conteúdo |
| --- | --- | ---: | --- |
| `DIGISND.DAT` | `DNS\0` | 184 | PCM ADPCM |
| `IBM_SND.DAT` | `DNS\0` | 88 | script de PC speaker |
| `MIDISND.DAT` | `DNS\0` | 44 | SMF formato 1 |
| `MT32SND.DAT` | `DNS\0` | 60 | SMF formato 0 |
| `AUDIO.DAT` | `LSP\0` | 69 | lista de ids de som |
| `AUDIO.DAT` | `RCS\0` | 69 | script opaco |
| `AUDIO.DAT` | `PAHS\0` | 186 | script opaco |
| `AUDIO.DAT` | `LPHS\0` | 10 | script opaco |

### `AUDIO.DAT` — `LSP` e grupos opacos

`LSP` é `u16 count + count * u16 id` (tamanho sempre `2 + 2*count`; ids
15005–15007, 19000–19030 etc.). Todos os ids referenciados resolvem para um
registro de `DIGISND.DAT`, `MIDISND.DAT` ou `IBM_SND.DAT`; 0 ids ficaram
órfãos. Os demais grupos têm payloads que não são áudio (flags 0, 0x20 ou
0x40) e
são registrados apenas como estatística de tamanho/ids no manifest, sem
conteúdo. O papel de `RCS`/`PAHS`/`LPHS` no motor de animação não foi
revertido nesta fatia.

## `DIGISND.DAT` (184 registros)

Payload em memória (13 bytes de cabeçalho):

```
+0  u8  flags      bit0 = comprimido (sempre 1); bit7 observado em 4 registros
+1  u16 taxa       11000 (0x2AF8) ou 7500 (0x1D4C)
+3  u8  0xFF
+4  u16 auxiliar   igual à contagem em parte dos registros, 0 em outros
+6  u16 0
+8  u16 0
+10 u16 sample_count
+12 u8  preditor inicial
+13 ... bitstream MSB-first do codec de deltas
```

Contagem: 89 registros a 11000 Hz e 95 a 7500 Hz; 1817386 amostras
(~205,6 s no pack). O codec é o mesmo da 1990 (`decode_digisnd` da F13a):
3 bits de código, `code == 7` soma `0x80`, senão `state = code + 2`,
`mask = (0xFC << code) & 0xFF`, `end = (0x02 << code) & 0xFF`; o marcador
`end` volta ao estado 0; os demais valores são estendidos com `mask` e
somados ao preditor. Os 184 registros decodificam com folga de 0 ou 1 byte no
bitstream. O campo auxiliar em +4 não é sample_count (fica zero em alguns
registros); o papel dele e o bit7 de `flags` continuam desconhecidos.

## `IBM_SND.DAT` (88 registros, PC speaker)

Payload:

```
+0  u8  formato 0x00
+1  u16 rate_hz   taxa do timer do driver (65..500 Hz; 72 Hz em 63 registros)
+3  passos de 3 bytes { u16 divisor_PIT; u8 duracao_em_ticks }
-2  u16 0x0012     trailer fixo, fora dos passos
```

`(length - 3) % 3 == 2` nos 88 registros. O manifest de origem (F2) rotula
este arquivo como "Adlib/OPL instrument container"; os dados e o driver
provam o contrário: é script de PC speaker. Driver em `0x15F9C`:

- `lea 0x3(bx), ax` → o ponteiro de passos começa em `payload + 3`;
- a cada passo lê `u16 divisor` e `u8 duracao`; o contador em `0x1B56` é
  decrementado a cada interrupção do timer (`0x1600D`);
- divisor 0 desliga o speaker e consome `duracao` ticks;
- divisor 1 grava o prescaler `0x1B57`; divisor 2 grava `0x1A9F`; ambos
  avançam imediatamente para o próximo passo (sem consumir tick);
- divisor 3..18 é um caminho de loop/callback (`0x160D4`) nunca usado nos
  dados;
- divisor >= 19 liga o speaker e programa o PIT com
  `frequencia = 0x1234DC / divisor` (`1193180 / divisor`, `div cx` em
  `0x160A1`); o divisor é o mesmo valor lido do passo.

O byte de duração é o valor carregado no contador `0x1B56` do handler. Quando
é 0, o primeiro `decb` vira `0xFF` e o passo dura 256 ticks; nenhum registro
real usa 0, mas o conversor reproduz a quirk. O registro 14 tem zero passos
(silêncio). O manifest guarda `rate_hz`,
número de passos e o flag de loop lido de `payload[0]` (sempre 0); o `flags`
do DAT (0x20/0x40) não é interpretado como loop.

## `MIDISND.DAT` e `MT32SND.DAT`

Payload `0x02` seguido de SMF (`MThd` em `payload[1]`; no arquivo, offset do
registro + 2). `MIDISND`: 42 SMFs formato 1 e 2 formato 0, todos com divisão
480. `MT32SND`: 60 SMFs formato 0, divisão 480. Duração medida pelo parser da
F13a: 347,7 s (MIDISND, máximo 44,1 s) e 131,0 s (MT32, máximo 14,3 s); no
pack renderizado, com 350 ms de cauda por arquivo, são 363,1 s e 152,0 s.
A renderização usa o mesmo sintetizador OPL2 aproximado da F13a; **não** é o
driver MT-32 original.

## Seleção de dispositivo (confirmado)

`CONFIG.DAT` e `SETUP.DAT` têm o mesmo layout de 28 bytes:

```
+6  u8  código de efeitos
+8  u8  código de música
+14 u16 porta-base
```

Códigos (`0` = autodetectar): 0 stdsnd, 1 adlib, 2 gblast, 3 sblast,
4 covox, 5 ibmg (PC speaker), 6 midi, 7 tandy, 8 disney, 9 mvpas,
10 compuadd. A ordem de autodetecção está em `DS:0x1B24`
(linear `0x227D4`): `03 07 05 04 09 0A 06 01`, ou seja
`sblast, tandy, ibmg, covox, mvpas, compuadd, midi, adlib`.

Valores reais desta cópia:

- `CONFIG.DAT`: efeitos 3 (`sblast`), música 3 (`sblast`), porta `0x0220`;
- `SETUP.DAT`: efeitos 4 (`covox`), música 4 (`covox`), porta `0x0220`.

Tabela de drivers em `DS:0x1AD4` (linear `0x22784`), dez entradas de dois far
pointers (SFX, música). O código 10 aponta para o mesmo driver do 9. O
manifest publica a tabela como evidência, não como áudio.

Ordem de abertura de arquivos no início do binário (`0x025A`–`0x02F7`):

1. `IBM_SND.DAT` é aberto sempre;
2. `MIDISND.DAT` se o bit 1 de `[0x1A9D]` estiver ligado (teste independente);
3. `DIGISND.DAT` se o bit 0 de `[0x1A9D]` estiver ligado (teste independente,
   não é `else` do passo 2);
4. `MT32SND.DAT` somente se o bit 0 estiver desligado e
   `word[[0x1F66]+2] != 0` ou `byte[0x1A9C] == 1`;
5. depois `HENCH.DAT`, `DANGER.DAT`, `AUDIO.DAT`, `ENDS.DAT`.

O despacho do motor de som (`0x15E84`/`0x15F07`/`0x15F9C`) escolhe PCM,
música ou PC speaker por `payload[0] & 3`.

### Prioridade do lookup `DNS\0` (provada)

`get_sound_data` (`0x17CBC`) chama `0x2844`, que insere cada arquivo aberto no
início da lista em `DS:0x19E2`/`DS:0x19E0` (LIFO) em `0x2AC9`–`0x2AD7`. O
resolvedor em `0x2DD1` percorre essa lista a partir do handle mais recente e
aceita a primeira ocorrência do id em `0x2E53`; a tabela estática em
`0x20ACA` só é usada se nenhum arquivo tiver o id. Portanto **o último arquivo
`DNS\0` aberto vence** quando o mesmo id existe em mais de um DAT.

Com os valores reais desta cópia (`CONFIG.DAT` sblast, bit 0 de `[0x1A9D]`
ligado; `SETUP.DAT` covox), a ordem efetiva é `IBM_SND`, `MIDISND`,
`DIGISND`, e `MT32SND` não é aberto. `HENCH.DAT`, `DANGER.DAT`, `AUDIO.DAT` e
`ENDS.DAT` não têm grupo `DNS\0`. Logo, para qualquer id duplicado entre
`IBM_SND.DAT` e `DIGISND.DAT`, vence `DIGISND.DAT`; em particular o id 0
resolve para o registro 0 de `DIGISND.DAT` (`digi_0`).

## Biblioteca de som e call sites

Fachadas na imagem descompactada do `CARMEN.EXE` (base do módulo `0xD3E0`,
chamadas far para `0x0D3E`):

| fachada | endereço linear | observação |
| --- | ---: | --- |
| `get_sound_data` | `0x17CBC` | tag `DNS\0`, 4 call sites |
| `playC` | `0x17D6E` | 28 call sites |
| `playA` | `0x17CF2` | 2 call sites |
| `playB` | `0x17D2E` | 2 call sites |
| `stop` | `0x15BAF` | 7 call sites |
| `query` | `0x15C53` | 4 call sites |

`playC` localizado por busca de `lcall 0x0D3E:0xA98E`; o id é o valor
empilhado imediatamente antes da chamada. `0xFFFE` não existe em nenhum DAT
e é tratado como sentinela de parada.

| call site | id | origem |
| ---: | ---: | --- |
| `0x0F2C` | `0xFFFE` | sentinela |
| `0x1969` | 21 | literal |
| `0x1F7C` | — | dinâmico `[bp-6]-8` |
| `0x1F88` | 0 | literal |
| `0x257D` | 33 | literal |
| `0x25C5` | 36 | literal |
| `0x2924` | 35 | literal |
| `0x298E` | 104 | literal |
| `0x3C3C` | `0xFFFE` | sentinela |
| `0x484C` | `0xFFFE` | sentinela |
| `0x692E` | 12 | literal |
| `0x72F7` | 13 | literal |
| `0x7350` | 14 | literal |
| `0x7435` | 18 | literal |
| `0x74B7` | 14 | literal |
| `0x7512` | 16 | literal |
| `0x7B0B` | 0 | literal |
| `0x7B1C` | `0xFFFE` | sentinela |
| `0x82E6` | — | dinâmico `indice*2+2` |
| `0x88E7` | `0xFFFE` | sentinela |
| `0x9C5D` | — | dinâmico `[bp-2]+0x1E` |
| `0xB920` | 23 | literal |
| `0xBD9E` | 103 | literal |
| `0xC1D0` | 105 | literal |
| `0xC2F7` | 105 | literal |
| `0xC3A9` | 100 | literal |
| `0xC465` | 100 | literal |
| `0xC730` | — | dinâmico `word [far ptr+1]` |

Contexto útil: `0x7A3C`–`0x7B1C` é o editor de texto (buffer em `DS:0x2FCA`);
uma tecla aceita chama `playC(0)` em `0x7B0B` e uma tecla rejeitada chama
`playC(0xFFFE)` em `0x7B1C`. O id 0 existe tanto em `DIGISND.DAT` (757
amostras a 11000 Hz) quanto em `IBM_SND.DAT`; pela regra de lookup provada
acima, vence `DIGISND.DAT`. O manifest publica portanto
`aliases: {"key_beep": {"cue": "digi_0", "evidence": ...}}`. As demais portas
continuam em `unmapped_port_cues` com a evidência que falta; nenhum outro nome
semântico foi inventado.

## Conversor e pack gerado

`tools/carmen_audio_1992.py` reutiliza `parse_smf`, `render_smf`,
`digi_to_pcm16` e `wav_bytes` da F13a. O manifest
(`carmen-sandiego-1992-audio-pack`, versão 1) contém:

- hashes/tamanhos dos cinco DATs obrigatórios e de `CONFIG.DAT`/`SETUP.DAT`
  quando presentes;
- layout do container, estatísticas dos grupos de `AUDIO.DAT`;
- seleção de dispositivo (códigos, valores reais, tabela de drivers, ordem de
  autodetecção, ordem de abertura e a limitação de fallback);
- as 28 entradas de `playC` e as fachadas de som;
- 376 cues (`digi_*` 184, `ibm_*` 88, `midi_*` 44, `mt32_*` 60), 69 cenas
  `LSP`, `aliases: {"key_beep": {"cue": "digi_0", ...}}` e
  `unmapped_port_cues` explicando
  cada porta do port que ficou sem alias. O alias só entra no manifest se a
  cue de destino existir no pack;
- hashes SHA-256 de cada WAV.

O pack real tem 376 WAVs (~39,9 MB, ~1023 s somados) e é determinístico:
duas cópias dos DATs em diretórios diferentes produzem manifest e árvore de
bytes idênticos. `ibm_14` não tem passos no original e vira um frame
silencioso para continuar sendo um WAV PCM válido.

```sh
# descompactar o CARMEN.EXE do deluxe (imagem em build/, ignorado pelo git)
python3 -I tools/unpack_carmen_deluxe.py \
    --source versions/deluxe-1992-vga/source/CARMEN.EXE \
    --out build/deluxe-1992/CARMEN_UNPACKED.BIN
# imprime: unpacked=142671 sha256=b4dc24fd...

# pack 1992 (ignorado pelo git)
python3 -I tools/build_resource_pack.py \
    --audio-1992-source versions/deluxe-1992-vga/source \
    --audio-1992-out godot/assets/generated/audio-1992

# 1986 + 1990 + 1992 juntos
python3 -I tools/build_resource_pack.py \
    --source wiwics \
    --audio-1990-source versions/enhanced-1990-vga/source \
    --audio-1992-source versions/deluxe-1992-vga/source

# testes sintéticos (inclui fixtures 1992)
python3 -I tests/test_build_resource_pack.py

# runner Godot (SKIP se o pack real não existir)
godot --headless --path godot --script res://tests/run_tests.gd
```

### Seleção no port

`carmen/audio_pack` aceita `"1986"` (padrão), `"1990"` e `"1992"`; no Web,
`?audio_pack=1990`/`?audio_pack=1992` sobrepõe a configuração. Se o pack
escolhido faltar ou falhar na validação, o jogo avisa e cai para o 1986. O
pack 1992 usa o loader `godot/src/core/audio_pack_1992.gd`, que herda a
validação estrita (formato, versão, caminho relativo, SHA-256 e WAV PCM) do
loader 1990 e acrescenta a seção `scenes`.

## Aproximações e desconhecidos (1992)

Confirmado:

- container multi-grupo, offsets, trailer e checksum nos cinco arquivos;
- layout e decodificação dos 184 registros `DIGISND` (codec da F13a);
- layout dos 88 registros `IBM_SND`, semântica dos divisores 0/1/2 e
  fórmula do PIT, por disassembly de `0x15F9C`–`0x1611E`;
- SMF em `payload[1]`, formatos/divisão e os 44 + 60 registros;
- `LSP` = listas de ids; resolução de 100% dos ids;
- bytes 6/8/14 de `CONFIG.DAT`/`SETUP.DAT`, códigos e ordem de autodetecção;
- ordem de abertura dos DATs no início do binário e tabela de drivers;
- prioridade do lookup `DNS\0` (último arquivo aberto vence; LIFO em
  `DS:0x19E2`/`DS:0x19E0`, primeiro match em `0x2E53`) e o alias
  `key_beep -> digi_0`;
- 28 call sites de `playC` e as demais fachadas;
- descompactação determinística do `CARMEN.EXE` em `tools/unpack_carmen_deluxe.py`
  (`unpacked=142671`, SHA-256 `b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c`).

Aproximado/desconhecido:

- o áudio sintetizado não é o driver original: MIDI/MT-32 usam o OPL2
  aproximado da F13a e o PC speaker é uma onda quadrada idealizada (sem
  filtro/volume do hardware);
- `MT32SND.DAT` é renderizado com os mesmos timbres do OPL2, não com o
  sintetizador Roland MT-32;
- semântica de `DIGISND.flags` bit7, do campo auxiliar `+4` e do `flags` do
  registro DAT; loop de `IBM_SND` não observado;
- conteúdo/papel de `RCS`, `PAHS` e `LPHS`; eles não são renderizados;
- nomes semânticos dos 28 call sites de `playC` (não inferidos sem texto ou
  rotina que os fixe);
- `failure`, `suspect_fled` e `henchman`: os textos de resultado existem em
  `LRTS` 8070 (índices 32–63) e as animações de capanga em `HENCH.DAT` (`LSP`
  22000–23100; as listas contêm ids de animação, não de som), mas nenhum
  call site literal liga um evento do port a uma cue única. Os únicos
  `playC` literais na faixa 32–63 são 33/36/35 em
  `0x257D`/`0x25C5`/`0x2924`, funções de UI sem referência direta a `LRTS`
  8070; o caminho do texto (`0xB740`/`0xB8A9`) desenha via
  `0x2146`/`0x31A9` e toca id 23 em `0xB920`. Não foram aliasados por falta
  de prova;
- `flight`: há call site real em `0x9C5D` (id `[bp-2]+0x1E` → 30/31/32).
  Em `0x9A6A` a classe é escolhida pela distância euclidiana ao quadrado
  entre os pares de coordenadas dos dois registros de cidade (dois words com
  sinal em +0/+2 de cada par; quadrados via `lcall 0xD3E:0xC31E`, `0x196FE`,
  `mul` de 32 bits), comparada com T1/T2 em `0x1FA6` indexados por
  `[0x2108]` (`T1={400,400,400}`, `T2={4900,4900,36}`): com T2=4900 a classe
  é 0 se d²<400, 1 se 400≤d²≤4900 e 2 se d²>4900; com T2=36 a classe é 0 se
  d²≤36 e 2 caso contrário (id 31 só aparece nos índices 0/1). `[0x2108]` só
  é escrito em `0x99DA`, pelo alocador de slots `0xA53C(0,3,4)` (3 posições,
  máscara `0x2133`); a linha ativa e o par de coordenadas não foram provados,
  e `get_travel_hours` do port (Manhattan/50+3) não é equivalente, então não
  há alias nem limiar inventado.

O `CARMEN.EXE` do deluxe é empacotado. `tools/unpack_carmen_deluxe.py` valida
o MZ e o cabeçalho privado em `0x21F60`, exige `--source`/`--out` explícitos,
recusa escrever dentro do repositório fora de `build/` ou `reference/`, e
produz a imagem determinística de 142671 bytes com SHA-256
`b4dc24fd9a976ccbcaa7bcc423ad818188a491a361780be7ec3edbe62543ed3c`
(tabela de relocação no cabeçalho + `0x12D`). A imagem descompactada é
binário do original e **não** é versionada; os endereços acima valem para ela.
