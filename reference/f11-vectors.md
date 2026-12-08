# F11 — vetores dourados do laço de caso

> **Uso interno / pesquisa.** Documento versionado, sem assets: as capturas e
> os artefatos citados ficam em `assets/extracted/` (ignorados). Não
> redistribuir os arquivos extraídos. Este texto não copia assets nem
> descrições do jogo: quando necessário, usa apenas SHA-256 do texto.

## 1. LCG e endereços

Estado único da sessão em `DS:0x7a`. Função `rng_range` em `0x1268d`:

```
state = (state + 0x9248) & 0xFFFF
state = ((state >> 3) | (state << 13)) & 0xFFFF   # ror16 3
draw  = state % (max + 1)                         # 0..max
```

Semente: leitura das portas do PIT (`0x40`) em `init_hardware`
(`0x10d39–0x10d43`). Não há segundo fluxo nem mistura de semente por caso.

Funções usadas na cadeia:

| Endereço | Papel |
|---|---|
| `0x10a7c` | grafo de viagens (uma vez por sessão, antes do sign-on) |
| `0x1034c` | computador de mandados; **não consome RNG** |
| `0x1206c` | movimento do suspeito |
| `0x11e4e` | geração de pistas |
| `0x120d3` | loop da cidade: descrição, movimento, pistas, `[0x14]=0xffff`, `advance_game_clock(0)` |
| `0x106ef` | menu de viagem; durante o voo `[0x14]=0` |
| `0x11aaa` | investigação e prisão |
| `0x126a8` | relógio: +9 h quando a hora é >=22 ou <=6 e `[0x14]!=0` |
| `0x1268d` | LCG |

## 2. Checkpoints

| Checkpoint | Estado | Como foi obtido |
|---|---|---|
| Início da sessão | `27759` | PIT fixado no probe (patch abaixo) |
| Após o grafo | `31963` | 72 draws do grafo a partir de 27759 |
| Início do caso | `10802` | 72 + 3566 draws (bipes de título/sign-on) |
| Fim dos draws do caso | `20976` | cidade, suspeito, item e descrição já sorteados |

O caso no checkpoint `10802` é: **Cairo**, suspeito **9 (Katherine Drib)**,
item **King Tut's mask**, descrição **Pyramids**, pistas **11 Marketplace,
10 Stock Exchange, 6 Airport**. A cidade é o nó `(draw + 1) % 30` da lista
circular (`0x10c64–0x10c76`).

O número 3566 de bipes do título/sign-on depende do tempo real da execução e
**não faz parte do laço lógico do caso**. Por isso o vetor usa o checkpoint
`10802`; o probe determinístico substitui o corpo de `beep_loop` por um
consumidor fixo de 3566 draws para reproduzir o mesmo checkpoint.

## 3. Probe determinístico

- Base: `build/f11/packed_probe_1986/CARMEN.EXE`
  (`sha256 918431993082957c52aa3c287c2f6ccad4b2a597bcf295e85b4b8e30ebf5a789`).
  Patch no arquivo empacotado em `0x3B66` (imagem `0x10d3d`): troca a leitura
  do PIT por `mov ax,0x6c6f` (27759).
- Probe desta rodada: `build/f11/packed_probe_warrant/CARMEN.EXE`
  (`sha256 c68ab98bc1db1fe4c4c5b13babfe11fbc743837f48cbc4e2232ac364756c7965`).
  `beep_loop` (imagem `0x12966`, literal no arquivo empacotado em `0x578F`)
  vira:

```
2e 80 3e b1 28 00   cmp byte ptr cs:[0x28b1], 0
75 11               jne ret
2e c6 06 b1 28 01   mov byte ptr cs:[0x28b1], 1
b9 ee 0d            mov cx, 3566
b8 00 00            mov ax, 0
e8 10 fd            call 0x1268d
e2 f8               loop
c3                  ret
00 00 00
```

O offset `CS:0x28B1` corresponde à imagem `0x12981` (CS base `0x100d0`). O
call precisa cair em `0x1268d`; `e8 0f fd` caía em `0x1268c` (um `ret`) e não
consumia draw nenhum.

## 4. Config e comandos

DOSBox 0.74-3, Xvfb em `:97`, CGA, ciclos fixos:

```ini
[sdl]
fullscreen=false
windowresolution=original
output=surface
autolock=false
waitonerror=false
[dosbox]
machine=cga
captures=<temp>/native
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
mount c build/f11/packed_probe_warrant
c:
CARMEN.EXE
```

Reprodução:

```sh
cd <raiz do repositório>
python3 -I build/f11/patch_probe_warrant.py
python3 -I build/f11/probe_warrant_flow.py
python3 -I build/f11/register_capture.py
```

`probe_warrant_flow.py` copia as capturas nativas do DOSBox para
`build/f11/warrant_shots/`. `probe_warrant_compute.py` faz a mesma abertura do
mandado com captura tela a tela (opcional).

Sequência de entradas (detetive `TEST`):

1. título: `Space`, digitar `TEST`, `Return`, `Return`;
2. assignment: `Space` ×3 até o menu da cidade (Cairo, segunda 9 h);
3. mandado: `Up`, `Return`; `Return` ×2 (SEX=female); `Down`, `Return` ×3
   (HOBBY=mt. climbing); `Down`, `Return` (HAIR=brown); `Down`, `Return` ×3
   (FEATURE=tattoo); `Down`, `Return` ×4 (AUTO=motorcycle); `Down`, `Return`
   (COMPUTE); `Escape`;
4. Cairo: `Down` ×2, `Return` (Depart by plane), `Return` (New Delhi);
5. New Delhi: `Return`, `Down`, `Return` (Athens);
6. Atenas: `Return`, `Down` ×2, `Return` (Sydney);
7. Sydney: `Return`, `Return` (London);
8. Londres: `Down` (Investigate), `Return`, `Down` ×2 (Airport), `Return`;
   `Return` para avançar o epílogo.

## 5. Vetores

### 5.1 Início do caso (modelo = DOSBox)

Campos do snapshot do modelo em `build/f11/dosbox_vectors.json`:

- `city=cairo`, `seed=20976`, `suspect=9`, `suspect_city=newdelhi`,
  `previous_city=cairo`, `moves_used=1`, `move_budget=4`,
  `clock_minutes=540`, `hideout=0`, `outcome=none`;
- pistas: `11 Marketplace`, `10 Stock Exchange`, `6 Airport`;
- descrição: SHA-256
  `7a65d6a0da2f69aebf0793374ca77d13cf3e6bba593da9f5f787b74e70a49c1d`;
- texto da pista 0: SHA-256
  `643c01fab710447a80001881e823de7741cd1e7828a6c7e986dd1e7e5d5ef455`;
- grafo: 30 cidades; vizinhos do Cairo `[17, 9, 11]`.

### 5.2 Mandado (DOSBox)

Campos `SEX=2 HOBBY=3 HAIR=1 FEATURE=3 AUTO=4` → resultado único, suspeito
9, Katherine Drib; relógio `720` (segunda, 12 h). O mandado não consome RNG.

### 5.3 Rota e desfecho (DOSBox)

| Cidade | Relógio | Minutos |
|---|---|---|
| Cairo | segunda 9 h | 540 |
| (mandado) | segunda 12 h | 720 |
| New Delhi | segunda 15 h | 900 |
| Atenas | segunda 19 h | 1140 |
| Sydney | terça 11 h | 2100 |
| Londres | terça 18 h | 2520 |

Atenas 19 h + 7 h de voo = 02 h; a entrada na cidade aplica a pausa noturna
de +9 h (02 h → 11 h), como em `0x120d3`/`0x126a8`.

Desfecho no modelo (`build/f11/dosbox_vectors.json`,
`outcomes_1986.success`), igual à captura:

- `city=london`, `seed=20976`, `suspect=9`, `suspect_city=london`,
  `previous_city=sydney`, `moves_used=4`, `move_budget=4`,
  `clock_minutes=2520`, `hideout=3`, `outcome=success`, `solved_after=1`,
  `rank_level=2`;
- pistas: `3 Museum`, `9 Palace`, `6 Airport`;
- descrição de Londres: SHA-256
  `1add1643558c17bacc67102cecb1cbe1628fefc1c4a3c0ddb691de2a615c75f7`;
- epílogo: 5 páginas; posto final **Sleuth**; roster com `test / Sleuth / 1`.

## 6. Capturas e SHA-256

Todas em `build/f11/warrant_shots/`:

| Arquivo | SHA-256 |
|---|---|
| `20_warrant_computed.png` | `ab9068e0d98f210e9e016a87f942d2850457e56fefa625b7d769f6d7a3d0a0e1` |
| `22_dest_newdelhi.png` | `86f047bd1505bb69371c2fe3c800d5331c8628df2b428f2fe94bca4b926095d2` |
| `23_arrive_newdelhi.png` | `381fa5156d44248a848b7f7ff51ec41716c92f09663617e3dc3d4c8c41db2eee` |
| `22_dest_athens.png` | `beda13b53fa940b870cdc3c1841abc6fed22fe68d217134fc10d1cfb41337200` |
| `23_arrive_athens.png` | `988241465c89b3dd0cd9ce1b38d2db931be0c45a47f410c0fe456778fd498d1e` |
| `22_dest_sydney.png` | `8fa4b5304a0aafbcedd49cbbb20a1c36360e457a644e04fbbb46074be075ba9c` |
| `23_arrive_sydney.png` | `275cf78cdb3c44d24ccc73deabb7ba1a03ac404be5e42c9e8267266eea5c83ca` |
| `22_dest_london.png` | `7e46d44aa6b6313281f70b555de20af3578ac94864a7700e600673fb3a27e8d7` |
| `23_arrive_london.png` | `928a3383f2182c70b7e2acfe3cfc49bd295a985c360b5654454f9cc5c2ae6924` |
| `24_investigate_london.png` | `f4011000efd675eafe013ff0804cba71412ff0e9bddf84500f5d0146f1bc092c` |
| `25_outcome_4.png` | `6e7a946c77d9a5c81324c7172243eb6960eda7805892f545fcaf72c9c71bc672` |
| `26_epilogue_7.png` | `672a5334af21b7d1b1ea36631ba20ad42804450417ff801384d2332f2689df93` |
| `26_epilogue_8.png` | `853e28fcc19d151e2ef806b01ff27f3c40728b6b8c437fd303edde9c49003e7b` |
| `26_epilogue_9.png` | `b14f9d7c60642a9187e32f27cae9ea77f0f31ce3ab540eca31a7bd0e97cbe2da` |

O bloco `captured_run` de `build/f11/dosbox_vectors.json` repete esses hashes,
os comandos, a config, a sequência de entradas e o vetor do desfecho.

## 7. Comprovado por DOSBox vs. apenas modelo

Comprovado pela captura DOSBox:

- cidade, suspeito, item, descrição e pistas do caso no checkpoint 10802;
- grafo e vizinhos do Cairo;
- campos e resultado do mandado; relógio +3 h;
- rota, horários de chegada, pausa noturna na entrada de Sydney;
- local do esconderijo em Londres (Airport, índice 3);
- desfecho de sucesso, 1 caso resolvido, posto Sleuth e roster.

Apenas modelo (sem captura nesta rodada):

- a contagem exata de 3566 bipes e a passagem `27759 → 72 → 3566 → 10802`
  (o probe fixa o resultado, não o tempo real);
- desfechos `no_warrant`, `wrong_suspect`, `carmen` e `timeout`;
- demais sementes e vetores de `model_vectors.json`.

## 8. Divergências e tolerâncias

1. **Bipes de título/sign-on (tolerância documentada).** O número de bipes é
   dependente do tempo real; não pertence ao laço lógico. Por isso o vetor usa
   o checkpoint `10802` e o probe queima um número fixo de draws.
2. **Pausa noturna na entrada da cidade (corrigida).** O voo em si roda com
   `[0x14]=0`; ao entrar na cidade, `0x120d3` liga `[0x14]` e chama
   `advance_game_clock(0)`, que aplica +9 h se a hora for >=22 ou <=6. A
   evidência é Atenas 19 h → Sydney 02 h → tela às 11 h. O modelo e o motor
   passaram a aplicar esse pulo em `enter_city`/`_enter_city`.
3. **Vetor de timeout (apenas modelo).** Com a pausa noturna correta, o loop
   de timeout faz menos viagens e o vetor mudou para `buenosai`, `9780`
   minutos, pistas `9 Palace / 3 Museum / 10 Stock Exchange`. Não há captura
   DOSBox desse desfecho nesta rodada.
4. **Patch do PIT e do beep** são do harness de teste, não do jogo.
