# Enhanced 1990 (VGA) — fluxo e layout da UI

> Documento interno de pesquisa. Não publica nem redistribui assets, textos
> longos ou dados de save do original. Descreve geometria, nomes de tela,
> recursos e transições para guiar o port no Godot.

**Escopo:** máquina de estados, telas, retângulos em 320×200, modelo de entrada,
o que reaproveitar do núcleo/flow 1986 e as lacunas que ainda exigem captura no
DOSBox. Não altera código nem assets do port.

**Fontes e etiquetas de evidência**

| Etiqueta | Fonte |
| --- | --- |
| `[cap]` | BMP 320×200 do pacote (`versions/enhanced-1990-vga/source/CARMENnn.BMP`, decodificados em `build/1990/bmp/`). Snapshot estático do original. |
| `[live]` | Captura obtida agora em DOSBox headless com o jogo rodando (`build/1990/ui/probe*/`). Prova o comportamento e a geometria em uso. |
| `[dat]` | Leitura de `CARMEN.DAT`/`CITIES.DAT` com `tools/decode_1990.py` (inventário em §6). |
| `[dec]` | Decompilação 1990 em `build/1990/ghidra/functions/` e funções nomeadas de 1986 em `reference/function-names.json`. |
| `[1986]` | Núcleo/flow/port de 1986 (`godot/src/core/`, `reference/screens-1986.md`). |
| `[unk]` | Não comprovado; precisa de captura (lista em §7). |

## 0. Convenções

- Framebuffer 320×200, origem no canto superior esquerdo, `x` para a direita,
  `y` para baixo. Intervalos são inclusivos.
- A tela é 8 bpp com paleta de 256 cores; o texto e a arte usam as cores do
  próprio recurso. As ilustrações de cidade têm paleta por cidade (registro
  `cidade*100+1`), já extraída (`build/1990/palette/palettes_all.json`).
- A **barra de menu é global e sempre visível**, inclusive no splash e nas
  animações `[live][cap]`. Ela ocupa `y=0..10`, com o separador preto em
  `y=11`; a área de conteúdo é `(0,12)-(319,199)` (320×188).
- Por isso os recursos de tela cheia do `CARMEN.DAT` medem **320×188**
  (título, id 2101) e os BMPs do pacote já incluem a barra.
- Molduras de painel são brancas (`252,252,252`), ~2 px, com 1–2 px de
  separação até o preto interno. O retângulo autoritativo é o **preto interno**.
- Três fontes bitmap proporcionais no `CARMEN.EXE`, extraídas (G1 fechado,
  ver `reference/1990/fonts.md`): `small` (5 px, só maiúsculas, legendas),
  `body` (7 px + 2 de descida, larga: barra, cabeçalho e corpo) e `narrow`
  (7 px + 2 de descida, estreita: listas/roster). O avanço real é
  `advance + 1`; o passo de linha do `body`/`narrow` é 10 px. As telas usam
  `body` para barra, cabeçalho e descrição; `small` e `narrow` aparecem em
  legendas e listas.

## 1. Chrome global

### 1.1 Barra de menu

`[cap][live]` Fundo branco `(0,0)-(319,10)`, separador preto em `y=11`.

| Rótulo | Faixa de texto (x) | Dropdown | Itens |
| --- | --- | --- | --- |
| `Game` | 6–38 | `(4,11)-(122,56)` | About Carmen…, New, Save, Quit |
| `Options` | 46–93 | `(40,11)-(103,34)` | Sound (com `✓` quando ligado), Joystick |
| `Acme` | 100–124 | `(90,11)-(204,34)` | Detective Roster, Hall of Fame |
| `Dossiers` | 132–172 | `(126,11)-(238,122)` | os 10 vilões (`[live]`; ver §3.12) |

> Medição revisada em `probe14/01_acme`, `04_acme_hall`, `06_menu_g`,
> `06_menu_o` e `06_menu_d`: a moldura preta tem 1 px e o interior branco é
> deslocado 1 px; o dropdown do Acme começa em `x=90` (não 99) e o do Dossiers
> termina em `x=238` (não 295). A tabela anterior misturava as duas medições.

- Cada item tem **11 px** de altura (não 12): primeiro topo em `y=13`, depois
  24, 35, …; o texto começa 10 px à direita da moldura externa.
- Com o menu aberto, o rótulo na barra ganha fundo **preto** e a letra
  aceleradora fica **ciano**; o dropdown é **branco**, borda preta de 1 px,
  texto preto e a letra aceleradora vermelha e sublinhada. `[live]`
- O dropdown abre **sem item destacado** (`probe14/01_acme`); `Down`/`Up`
  passam a destacar uma linha invertida (fundo preto, texto branco,
  acelerador ciano), como `04_acme_hall` mostra em "Hall of Fame". O Dossiers
  não tem acelerador nos nomes (`06_menu_d`).
- Navegação do dropdown `[live]` (`probe40/n00..n16`): `Down` no estado sem
  destaque vai ao **primeiro** item e para no último; `Up` volta ao primeiro e
  depois limpa o destaque (`-1`), sem dar a volta. A mesma regra vale para
  Game (4 itens) e Options (2 itens).
- Abrir por teclado: `Alt+G`, `Alt+O`, `Alt+A`, `Alt+D` (`[live]`). O clique
  nos quatro rótulos da barra **não** abre o menu: testado com botão esquerdo
  rápido (0,08 s), lento (0,25–0,35 s) e duplo, botão direito simples/duplo e
  `y=2/5/9` em `probe39/m01..m05`, `probe40/e05_*` e `probe42`; só os
  aceleradores (e `Esc` para o Game, §3.4) abrem. `[live]`
- Clique num item de dropdown: o menu **fecha sem escolher o item** e a tela
  de trás não muda (`probe39/m06..m11`, `probe40/i00..i03`: About e Carmen).
  A seleção só existe por `Down`/`Up` + `Return`. `[live]`
- Hover não destaca item; o destaque é só de teclado. `[live]` (`probe40`)
- `Game → About Carmen…`/`New`/`Save`/`Quit` foram capturados (§3.14, G5):
  About abre uma caixa de créditos em 5 páginas; New abre a pergunta do
  próximo caso no papel, com Yes/No; Save grava silenciosamente no primeiro
  slot livre `GAME%d.SAV`; Quit sai para o DOS sem confirmação visível.
  `Options → Sound/Joystick` foi capturado (`probe14/06_menu_o.png`); Sound
  mostra um `✓` quando ligado e o diálogo de configuração não foi aberto.

## 2. Máquina de estados

### 2.1 Diagrama

```
boot
 ├─ splash Brøderbund (2001)            [live]
 ├─ animação de introdução (CARMEN01–05) [live]
 ├─ cartaz da ACME (texto do caper)     [live]
 └─ título (CARMEN06)
        │ tecla/clique
        ▼
   sign-on (CARMEN07 + 1001)
        │ nome + Return → (se novo) Yes/No → identificação
        ▼
   atribuição (mesma tela, 3 páginas no papel)
        │ tecla/clique
        ▼
   CIDADE ◄─────────────────────────────────────────────┐
     ├─ SEE/HIDE  → lista de conexões no cabeçalho       │
     ├─ DEPART    → viagem (tela cheia, mapa 1003) ──────┤ chegada (relógio)
     ├─ ?         → investigar (popup de 3 locais)       │
     │              ├─ testemunha (retrato 1100 + fala)  │
     │              ├─ suspeito visto (corpo 1400)       │
     │              ├─ esconderijo → desfecho            │
     │              └─ tempo esgotado → desfecho         │
     ├─ CRIME     → computador de mandados (1001/1002)   │
     ├─ menus     → Roster / Hall / Dossiers / Options   │
     └─ chegada ao esconderijo certo → desfecho          │
                                                         │
   desfecho (prisão, fuga, sem mandado, suspeito errado, │
   tempo esgotado, Carmen presa + Hall)                   │
        │ "Ready for your next case?"                     │
        ├─ sim → novo caso ───────────────────────────────┘
        └─ não → título/encerrar
```

### 2.2 Tabela de estados

| Estado | Fundo/base | Desenhado por cima | Entrada | Saída |
| --- | --- | --- | --- | --- |
| Splash | preto + barra | logo 2001 (245×142) com o texto do logo embutido `[live][dat]`; ≈12,8 s | boot | automático |
| Intro/attract | preto + barra | quadros 1600 como sprites andando (ladrão 1613/1615/1617/1619 ≈5,6 s, trio 1607–1611 ≈4,8 s) `[live][cap]` | automático | automático |
| Cartaz da ACME | preto + barra | fachada 2200–2500 259×148 em `(30,32)` e o texto do caper `[live][dec]`; ≈4,8 s | intro | automático |
| Título | `CARMEN06`/2101 (320×188) | nenhum; cursor do mouse | boot/retorno | tecla/clique |
| About | cidade/tela de trás + caixa modal | créditos em 5 páginas (título/versão/copyright + 1 página por função) | Game→About | Return/Esc |
| Sign-on | `CARMEN07` + arte 1001 (mesa/impressora) | texto no papel, cursor de bloco, diálogo Yes/No | título | nome válido ou novo |
| Atribuição | mesma tela do sign-on | 3 páginas de texto no papel + rodapé "press any key" | identificação | tecla/clique |
| Cidade | painéis desenhados + ilustração da cidade | texto (descrição/pista), 4 botões | atribuição/viagem/investigação | ações |
| SEE/HIDE | cidade | lista de conexões no cabeçalho, botão vira HIDE | SEE | HIDE/Esc |
| Viagem | tela cheia preta + mapa 1003 | cidade atual, lista de destinos, rótulos no mapa | DEPART | destino/Esc |
| Investigar | cidade | popup 3 locais (ícones 1200 + nomes) | ? | local/Esc |
| Testemunha | cidade | retrato 1100 + balão + papel; ou corpo 1400 | local | tecla/clique |
| Computador | cidade | 1001 à esquerda, 1002 à direita, formulário | CRIME | Esc/CRIME |
| Roster | cidade + modal | barra de título, colunas, lista, scrollbar, botões | Acme→Roster | Esc/Cancel |
| Hall | preto/azul + moldura 3001 | nomes em duas colunas | Acme→Hall | Esc/Cancel |
| Dossiers | cidade | card do vilão (retrato 1300 + atributos) | Dossiers→vilão | qualquer tecla/clique |
| Desfecho | sign-on (cidade) + 1630 | papel com o texto imprimindo; jaula 1630 | prisão/tempo | automático; Yes/No no fim |
| Próximo caso | diálogo no papel | pergunta + Yes/No | fim do desfecho | sim/não |

## 3. Telas

### 3.1 Splash e introdução

`[live]` `build/1990/ui/probe/00_boot.png`, `probe2/` (amostras de 2 s) e
`probe15/` (amostras de 0,4 s).

- Splash: fundo preto abaixo da barra; logo **2001** (245×142) desenhado em
  `(36,35)-(280,176)` (o texto "Brøderbund Software Presents" faz parte do
  bitmap, `[dat]`). Sem interação.
- Tempo medido em `probe15` a partir do instante em que a janela do DOSBox
  aparece: o splash já está na tela em 1,2 s, continua em 14,0 s e some em
  14,4 s — **≈12,8 s de splash** (o começo/fim exatos ficam dentro de ±0,4 s,
  `[unk]`). A barra de menu já está presente em todos os quadros `[live]`.
- Depois do splash há **≈0,4 s de preto** (14,4 s) e entra o **ladrão**:
  quadros **1617 → 1615 → 1613 → 1619** do grupo 1600 (48×49) a cada ≈0,4 s,
  andando da esquerda para a direita a ≈60 px/s, com o topo em `y=148`; a
  varredura fina do `probe15` mede 1617 em `(4,148)` às 15,2 s e 1615 em
  `(28,148)` às 15,6 s (passo 24 px), de 14,8 s a 20,4 s (**≈5,6 s**). `[live]`
- **≈5,6 s de preto** (20,4–26,0 s) e entram os **policiais**: o trio é um
  único sprite de 48×49, quadros **1611 → 1609 → 1607 → 1610 → 1608** a cada
  ≈0,4 s, topo `y=149`, de 26,0 s a 30,8 s (**≈4,8 s**). O `probe15` mede
  1611 em `(26,149)` às 26,8 s e 1609 em `(58,149)` às 27,2 s (passo 32 px,
  ≈80 px/s). `[live]`
- **≈0,8 s de preto** (30,8–31,6 s) e o original mostra o **cartaz da ACME**
  de 31,6 s a 36,4 s (**≈4,8 s**): a fachada 259×148 de um dos grupos
  2200–2500 em `(30,32)`, com "Carmen's gang has pulled another caper!"
  (`0x19874`, fonte `narrow`, topo `y=18`) no alto e "and it's up to you to
  crack the case..." (`0x1989C`, topo `y=185`) embaixo, ambas centradas em
  `x=159,5`. A fachada varia com o segundo do relógio na hora do boot: a
  tabela em `DS:0x1C1A` (arquivo `0x1B30A`) guarda `[2200,2300,2400,2500]` e
  `FUN_1000_0998` (`0x10998`) escolhe `(segundos % 12) / 3`; a captura
  `probe2/c_t32` pegou a 2201. `[live][dec]`
- O título `CARMEN06` aparece em 36,8 s. `[live]`

> Os BMPs `CARMEN01–05` não são quadros de tela cheia exibidos em sequência:
> são **poses amostradas** do mesmo ciclo do grupo 1600 (`[dat]`). O original
> desenha os sprites 1600 sobre o preto; o `probe15` prova quatro quadros do
> ladrão (1613/1615/1617/1619) e cinco do trio (1607–1611). O tick exato do
> ciclo além da amostra de 0,4 s segue `[unk]` (§7, G11).

No port, o splash desenha o recurso 2001, a intro desenha os quadros 1600 nas
posições medidas e o cartaz usa a fachada 2200–2500 com as duas linhas do EXE.
Durante splash/intro, qualquer tecla, clique ou Esc pula para o título; esse
atalho é decisão do port (o original não foi testado com entrada nesse trecho,
`[unk]`).

### 3.2 Título

`[cap]` `CARMEN06`; `[dat]` 2101 (320×188).

- Arte de cartões-postais, lupa e logo ocupa toda a área de conteúdo
  `(0,12)-(319,199)`. Nenhum botão.
- Qualquer tecla ou clique avança para o sign-on `[live]`; o cursor do mouse é
  visível e desenhado pelo jogo.
- No port, desenhar **2101** (não o BMP) para não duplicar a barra.

### 3.3 Sign-on e atribuição

`[cap]` `CARMEN07`; `[live]` `probe4/*`, `probe8/*`.

| Elemento | Retângulo (x0,y0)-(x1,y1) | Origem |
| --- | --- | --- |
| Cabeçalho (nome do local + dia/hora) | moldura `(1,12)-(146,41)`, preto `(4,16)-(141,37)` | desenhado |
| Painel esquerdo (mesa/impressora) | moldura `(1,43)-(146,198)`, arte `(4,46)-(141,194)` | `CARMEN.DAT` 1001 (138×149) |
| Papel (área branca) | `(15,47)-(123,146)` no papel cheio; o topo cresce para cima conforme o texto | desenhado sobre o 1001 |
| Perfurações | colunas `x=18..19`, `x=22` e `x=123`, passo 5 px | desenhado |
| Texto no papel | origem `x=24` (topo variável), avanço 10 px, largura útil ~98 px | fonte `narrow` |
| Papel cheio | topo em `y≈47`, última linha em `y≈138`, `(Y/N)` até `y≈146` | `probe4/05_wait` |
| Cursor de bloco | depois do nome digitado | desenhado |
| Painel direito (preto) | moldura `(149,13)-(318,167)`, preto `(152,16)-(313,163)` | desenhado |
| Rodapé "Press any key or button to continue." | centrado em `x=234`, `y=178..192` | fonte `narrow` |
| Diálogo Yes/No | botões `(150,176)-(229,188)` e `(234,176)-(313,188)`; o Yes padrão tem sombra cinza 2 px à direita/1 abaixo | desenhado (fundo amarelo, rótulo vermelho/preto) |

> Medição revisada nas capturas `probe4/03_typed.png`, `probe4/05_wait.png` e
> `probe4/07_next_2.png`. A tabela anterior (`papel (18,96)-(136,148)`, texto
> em `x=20` com 112 px, fonte pequena) era aproximada: o corpo branco útil vai
> de `x=23` a `x=122`, o texto começa em `x=24` e usa a fonte `narrow`, e as
> perfurações ficam em `x=18..19`, `x=22` e `x=123`.

Fluxo `[live]`:

1. Papel mostra o prompt e o cursor; digitar o nome (eco no papel).
2. `Return` → se o nome não existe: "There is no record of your name on
   Interpol files." e o diálogo "Are you new here?" com Yes/No. `Return`
   escolhe Yes por padrão; clicar no botão também `[live]`.
3. Resposta Yes → "You have been identified, %s. Your current rank is %s." e
   o rodapé de continuar.
4. Tecla/clique → páginas de atribuição no **mesmo papel**, em 3 páginas
   (FLASH/tesouro; suspeito+atribuição; prazo+boa sorte). Cada página espera
   tecla/clique; o rodapé aparece na última.
5. Tecla/clique → cidade.

- A página de identificação/rank ("You have been identified… Your current rank
  is…") precede as 3 páginas de atribuição e rola junto com elas no papel.
- Retomada de save `[live]` (`probe43`): com o nome já no roster e um save do
  original (`GAME0.SAV`), depois da página de identificação/rank o original
  imprime no **mesmo papel** a pergunta
  "Do you wish to resume your saved game (if not, it will be erased)?" e o
  `(Y/N)`. O texto vem de `0x1B6D7` e o sufixo de `0x1B71A` (as três strings
  estão em `resume_strings.json`). A quebra é a do papel (`narrow`, `x=24`,
  passo 10, largura 98) e a última linha fica em `y=138`; com 10 linhas
  visíveis, as primeiras saem pelo topo (a captura deixa "identified, test."
  no topo e a pergunta em quatro linhas). Enquanto o diálogo está aberto não
  há rodapé; os botões são os mesmos Yes/No medidos na tabela acima.
  - **Yes** (`Return`/`Y`): retoma o caso e apaga o `GAME%d.SA` (o save é de
    uso único), caindo na cidade do caso (`20_yes_key_Return`).
  - **No** (`N`): apaga o save, ecoa `(Y/N) N` e o papel **limpa**, imprimindo
    a atribuição do caso novo a partir do `*** FLASH ***` (`10_no_after_03`).
  - `Esc` no diálogo abre o menu Game e não responde; o `(Y/N)` continua
    esperando (`30_esc`).
  - Save ausente/ilegível: o original ainda pergunta, porque o `ACME.DAT`
    guarda o slot do detetive; Yes imprime "Sorry, it was not possible to
    resume your saved game." + "Press any key or button to continue." e a
    próxima tecla segue o caso novo (`60_gone`). O port pergunta só quando o
    `SaveStore` 1990 tem um caso salvo do próprio nome digitado; sem esse caso,
    não pergunta.
- As demais variantes do sign-on (Hall/Ace Detective, roster cheio, nome com
  registro criminal) continuam `[unk]` (§7, G8). As strings existem no
  binário; só o caminho "nome novo" e a retomada foram percorridos.

- O papel rola para cima quando o texto passa da altura; o topo do texto
  anterior desaparece. `[live]`
- A atribuição **não é uma tela separada**: reusa o layout do sign-on. O port
  pode manter `ASSIGNMENT` como estado, mas desenhando sobre a mesma base.

### 3.4 Cidade (hub)

`[cap]` `CARMEN08`, `11`, `13–21`; `[live]` `probe9/02_city`, `probe14/00_city`.

| Elemento | Moldura | Preto interno | Conteúdo |
| --- | --- | --- | --- |
| Cabeçalho | `(1,12)-(146,41)` | `(4,16)-(141,37)` | nome da cidade (linha 1) e "dia, h:min a.m./p.m." (linha 2), centralizados |
| Ilustração | `(1,43)-(146,198)` | `(4,46)-(141,194)` | ilustração 138×149 da cidade |
| Painel de texto | `(149,13)-(318,167)` | `(152,16)-(313,163)` | descrição, fala de testemunha, suspeito, etc. |
| Botões | `y=168..196` | 4 caixas de 43 px | SEE, DEPART, ?, CRIME |

- Botões (moldura branca 1 px; interior preto), com o bitmap 33×23 do grupo
  1000 em `(x+4,172)` (comparação pixel a pixel em `probe_outcome_burst2/
  t50_007` e `probe_item18_body5/06_result_03`):
  - **SEE/HIDE**: `(148,168)-(190,196)`. O ícone **1005** traz o rótulo "SEE"
    e os três pontos conectados; com a lista aberta vira o **1004** ("HIDE") e
    o botão fica com moldura verde. `[cap][live]`
  - **DEPART**: `(191,168)-(233,196)`. Ícone **1006**: rótulo "DEPART" e avião.
  - **?**: `(234,168)-(276,196)`. Ícone **1007**: lupa com "?" e moldura verde
    por padrão nas telas estáticas.
  - **CRIME**: `(277,168)-(319,196)`. Ícone **1008**: monitor azul com a
    palavra "CRIME".
- Foco/seleção `[live]`: a moldura **verde** (~2 px por fora da branca) marca o
  botão focado. `Left`/`Right` percorrem os quatro com volta e `Return` ativa;
  `Space` faz o mesmo que `Right` (anda o foco, **não** ativa) e `Down`/`Up`
  não mudam o foco (`probe39/c01..c06`). O foco inicial é o **`?` (índice 2)**
  ao chegar à cidade por clique (`probe40/c00`); por teclado, cada `Space` que
  sobra depois da última página de atribuição anda um botão, por isso as
  capturas antigas mostravam às vezes SEE ou CRIME.
- `Esc` no menu da cidade **alterna o dropdown Game** (abre/fecha); não volta
  ao título nem esconde o SEE (`probe40/e01..e03`, `probe41/01..04`).
- Texto do painel direito `[cap]`: origem `(156,20)`, avanço 10 px, largura de
  quebra ~152 px, branco sobre preto. A descrição vem do `CITIES.DAT`
  registro `cidade*100+3`, sorteada entre as três no caso.
- Mouse: clique em qualquer botão ativa; o cursor é o do jogo. `[live]`

### 3.5 SEE/HIDE — conexões

`[cap]` `CARMEN10`; `[live]` `probe9/03_see`.

- Ao ativar SEE, o cabeçalho perde a data e mostra só o nome da cidade
  (centralizado, `y≈17..24`).
- É desenhada uma caixa com moldura branca sobre a parte de baixo do
  cabeçalho e o topo da ilustração: **`(8,28)-(135,33+11n)`** (bordas em
  `x=8/9` e `134/135`, 2 px; interior preto), com `n` = nº de destinos. Com 3
  destinos a caixa termina em `y=66`; com 4, em `y=77`, como na lista do BMP
  `CARMEN10` (mesmo passo). `[live]`
- Linhas centralizadas em `x≈72`, passo **11 px** (não 13): a tinta começa em
  `y=32`, 43 e 54; a primeira linha é a conexão e não a cidade atual.
  `[live] probe9/03_see`.
- O botão SEE vira **HIDE**; HIDE (botão/Return) volta ao cabeçalho normal.
  `Esc` **não** esconde a lista: ele alterna o menu Game e a lista continua
  visível por trás (`probe41/01..04`). `[live]`
- Diferença do 1986 `[1986]`: o 1986 desenha uma caixa de conexões no meio da
  tela; o 1990 reusa o **cabeçalho** e a lista sobe sobre a ilustração.

### 3.6 Investigar (?)

`[live]` `probe9/03_query`, `probe12/05_return2`.

| Elemento | Retângulo |
| --- | --- |
| Popup (moldura branca, 2 px) | `(69,70)-(250,177)` |
| Interior preto | `(71,72)-(248,175)` |
| Ícones (3) | bitmap 54×32, esquerda em `x=75/133/191`; topo `y=84/76/84` |
| Linhas de local | 3, centralizadas em `x=160`, passo **11 px**: `y=140`, `151`, `162` |
| Barra de foco | branca, `(110,139)-(209,149)`, texto preto |

- O popup é modal sobre a cidade; o resto da tela (cabeçalho, descrição,
  botões) continua visível. Ele cobre o topo dos quatro botões.
- Os 3 locais vêm dos 3 bytes de categorias do `CITIES.DAT` registro
  `cidade*100+10`, que indexam a tabela global de 12 nomes exportada em
  `locations.json` (§6.3, G12). `[dat]`
- Ícones: grupo `1200` (12 ícones 54×32 de prédios/locais), **provado por
  comparação pixel a pixel** em `probe9/03_query` e `probe12/05_return2`: o
  local de categoria `k` usa o recurso `1200+k` (Hotel→1202, Library→1205,
  Airport→1206, Palace→1209, Foreign Ministry→1212). O ícone do meio é
  desenhado 8 px mais alto (`y=76`) que os das pontas (`y=84`). `[live]`
- Navegação `[live]` (`probe40/q00..q13`): o popup abre na primeira linha;
  `Down`/`Up` percorrem as três linhas **com volta** (Down no último vai ao
  primeiro; Up no primeiro vai ao último) e `Return` confirma a linha focada.
  O mouse escolhe a linha/ícone (`probe9/03_query`).
- Modelo de dados `[1986]`: 3 pistas + 1 esconderijo entre os 3 locais. O 1990
  usa a mesma estrutura (3 locais), com conteúdo reescrito e 4 formas de
  pronome no texto.

### 3.7 Testemunha e suspeito

`[cap]` `CARMEN09` (testemunha), `CARMEN12` (suspeito).

| Elemento | Retângulo |
| --- | --- |
| Retrato da testemunha | `(156,98)-(189,151)` (arte 34×54) |
| Balão de fala | branco arredondado, `(202,80)-(309,145)` com 6 linhas |
| Texto do balão | preto, fonte `narrow`, origem `(208,84)`, avanço 10 px, quebra 100 px |
| Papel da testemunha | fonte `small` branca em `(156,155)` (ex.: "BAGGAGE CLERK") |
| Suspeito visto | corpo 46×42 no rodapé do painel, centrado em `x=207`, base em `y=163` (o 1407 cai em `(184,122)`) |

- O retrato é um dos 36 do grupo `1100` (34×54); o papel/cargo vem da tabela
  de 36 papéis extraída do EXE (12 locais × 3). `[dat]`
- O suspeito é do grupo `1400` (corpos/poses 46×42, 48×32). O grupo é **um
  único personagem em poses**, não um corpo por suspeito: a captura estática
  `CARMEN12` e a captura viva de Singapore casam pixel a pixel com o **1407**
  (46×42) em `(184,122)`, base `y=163`, para qualquer caso. Não há tabela
  suspeito→corpo. As faixas 1401–1404 (busto), 1405–1409 (surpresa/parado) e
  1410–1417 (correndo com sacola) são quadros da animação de fuga de
  `FUN_1000_2edd` (`0x132cb`/`0x13369`/`0x13385`), não a tela estática; a
  escolha entre as três faixas é um sorteio `FUN_1000_3fe9(2)` (0..2), não o
  índice do suspeito. `[dec][cap]`
- O balão de fala é desenhado por `FUN_1000_27da` (`0x127da`): ele quebra o
  texto na largura útil (100 px), conta as linhas `n` e calcula o topo como
  `146 - (6 + 10n)`, mantendo a **base fixa em `y=146`** e desenhando **todas**
  as linhas (sem rolagem, corte ou limite). A captura `CARMEN09` é o caso n=6:
  retângulo `(202,80)-(309,145)`, texto em `x=208`, primeira linha em `y=84`
  (topo+4), passo 10. Para fala com mais de 6 linhas o balão sobe 10 px por
  linha e o retrato/papel não se movem; o topo pode passar do painel se o texto
  for muito longo, porque o original não o limita. `[dec][cap]`
  Uma combinação real de templates do EXE (prefixo longo "The person you're
  looking for was here and" + frase do país + atributo "was carrying a tennis
  raquet") quebra em **8 linhas** na fonte `narrow` com 100 px; pela fórmula, o
  balão fica com altura 86 (`146 - (6 + 10*8) = 60` de topo). `[dec]`
- `CARMEN09` mostra 6 linhas no balão; a regra para texto maior é a fórmula
  acima. Em Airport a captura mostra o papel "BAGGAGE CLERK" (3.º papel de
  Airport na tabela de roles) e o retrato 1118, terceiro da trinca
  `1101 + (categoria-1)*3`: a variante do retrato acompanha o índice do papel.
  `[live]`
- A fala é composta por prefixo 1990 + sujeito + frase do país + ponto, e
  depois o atributo 1990 com o próprio sujeito e ponto; a captura é o golden
  ("A reliable source told me she left in a plane with a red and blue flag on
  its wing. She had her driver along."). `[live]`
- A tabela de probabilidades de atributo do 1990 foi extraída do EXE em
  `0x1BD9E` (12 categorias x 5 atributos; leitura em `0x12C88`) e é a
  transposta exata da tabela 1986. O sorteio do atributo (atributo inicial,
  até 5 tentativas e frase) segue a mesma ordem do 1986; ver
  `reference/1990/README.md` §5.10/§5.11. O RNG 1990 é o LCG de 32 bits e a
  ordem cidade→tesouro→suspeito, pista e resultado da investigação está
  ligada ao núcleo; só os draws do mandado e o eventual efeito de `F31E`
  continuam `[unk]` (G14). `[dec]`
- A investigação avança o relógio e devolve uma pista (texto do balão) ou a
  visão do suspeito; o cabeçalho é atualizado com o novo horário.

### 3.8 CRIME — computador de mandados

`[live]` `probe14/08_computer` (SEX focado), `probe14/09_down_0..5` e
`probe14/10_warrant` (HAIR focado com "brown"); `[dat]` arte 1001 (138×149) e
1002 (162×148); `[dec]` `FUN_0000_df8f` (READY.), `FUN_0000_dec8` (linhas) e
`FUN_0000_e001` (resultado).

| Elemento | Retângulo |
| --- | --- |
| Mesa/impressora à esquerda | arte 1001 em `(4,46)-(141,194)` |
| Papel da impressora | branco `x=16..122`, `y=117..146`; guia preta contínua em `x=22`, perfurações `x=18..19` a cada 5 px |
| "READY." no papel | origem `(24,128)`, fonte `narrow`, preto; texto útil até `x=122` |
| Monitor à direita | arte 1002 em `(152,16)-(313,163)` |
| Tela do monitor (fundo) | preto já na arte; o formulário começa em `y=23` |
| Rótulos do formulário | origem `x=174`, fonte `body`, cap-top `24+11i`: SEX 24, HOBBY 35, HAIR 46, FEATURE 57, VEHICLE 68 |
| Valor do atributo | origem `x=228`, mesmo cap-top |
| Barra de foco | branca `(170,23+11i)-(295,33+11i)`; `(170,89)-(295,99)` em COMPUTE |
| COMPUTE | origem `(174,90)`; a linha 6 do widget (`y=79`) fica vazia, como no decompilado (`param_2 == 6` não desenha) |

- Rótulos e valores não focados são amarelos `(255,255,85)`; na linha focada,
  rótulo e valor são azuis `(0,0,170)` sobre a barra branca. `[live]`
  `10_warrant` mostra "HAIR:" e "brown" em azul. O valor só aparece depois de
  escolhido; o decompilado desenha o valor de toda linha com escolha (cor do
  widget), então as linhas não focadas usam amarelo (inferido, `[unk]` para a
  cor exata).
- Navegação `[live]`: `Down`/`Up` percorrem as 6 linhas em sequência
  (SEX→HOBBY→HAIR→FEATURE→VEHICLE→COMPUTE, sem parar na linha vazia);
  `Return` num atributo troca o valor (`HAIR` → "brown" em `probe14/10`);
  `Return` em COMPUTE executa; `Esc`/CRIME volta à cidade. `Return` num
  atributo não fecha o computador (`10_warrant` continua na tela).
- `Left/Right` **andam os valores do atributo focado** (`[live]`,
  `probe39/w03..w08`): com HAIR focado, `Left` leva de "brown" ao valor vazio,
  `Right` volta a "brown" e o próximo `Right` vai a "blond"; `Return` também
  avança um valor. É o mesmo ciclo do `warrant_change` do 1986, e o foco não
  sai da linha. O clique foca a linha; clicar em COMPUTE executa (§4.1).
- As 5 linhas são os 5 atributos do suspeito; os valores vêm das pistas
  coletadas. `[1986]` O 1986 chama o quinto de "AUTO"; o 1990 usa "VEHICLE"
  (`0x1AE6F`).
- Os rótulos e mensagens são ASCII no EXE, extraídos para
  `computer_strings.json`: `COMPUTE` `0x1AE50`, `SEX` `0x1AE58`, `HOBBY`
  `0x1AE5C`, `HAIR` `0x1AE62`, `FEATURE` `0x1AE67`, `VEHICLE` `0x1AE6F`,
  `READY.` `0x1AE7B`, `Wait...` `0x1AE83`, "The information provided
  eliminates all possible suspects." `0x1AE8D`, "No warrant has been issued."
  `0x1AECA`, "Suspect:\r%s\r\rYou now have a warrant to arrest %s."
  `0x1AEE7`, "You now have a warrant to arrest %s." `0x1AEF4` e "Suspects:"
  `0x1AF1A`.
- O resultado é impresso no **papel**, não no monitor: `FUN_0000_df8f` imprime
  `READY.` ao abrir e `FUN_0000_e001` imprime a mensagem depois do COMPUTE.
  Não há captura de um COMPUTE bem-sucedido; o port mantém o computador aberto
  e escreve `READY.` + mensagem no papel, alinhado por baixo em `y=128` e
  crescendo para cima (mesmo modelo do papel do sign-on). A posição exata de
  uma mensagem longa no papel é `[unk]`.
- O computador é **in-place**: cabeçalho e os quatro botões continuam; só o
  miolo esquerdo/direito muda. O botão CRIME fica com a moldura verde de foco
  (`08_computer`).

### 3.9 DEPART — viagem

`[cap]` `CARMEN10` (4 destinos); `[live]` `probe9/03_depart` (Paris, 3
destinos), `probe12/03_return` (Oslo, 3 destinos) e `probe13/02_down_6`
(Rome, SEE com 4 destinos, usado só para a geometria da lista).

| Elemento | Retângulo |
| --- | --- |
| Ilustração da cidade | apagada (preto `(4,46)-(141,194)`) |
| Cidade atual | cabeçalho normal da cidade: nome `body` centrado em `x=72`, cap-top `y=18`; a lista cobre a linha da data |
| Lista de destinos | moldura branca `(8,28)-(135,33+11n)` (topo `28..29`, base `33+11n-1..33+11n`); interior preto `(10,30)` com `2+11n` de altura |
| Barra de foco | branca `(11,31+11i)-(132,41+11i)`; texto preto |
| Texto dos destinos | `body` centrado em `x=72`, cap-top `32+11i`; branco fora do foco |
| Mapa | moldura branca `(8,83)-(311,193)`; imagem **1003** 300×107 em `(10,85)-(309,191)` |
| Rótulos/marcadores | desenhados sobre o mapa, só para a cidade atual e os destinos |

- `n` = número de destinos do grafo: 3 → caixa até `y=66` (capturas vivas);
  4 → até `y=77` (BMP `CARMEN10`). A primeira linha é o **primeiro destino**,
  não a cidade atual; a cidade atual fica no cabeçalho. O foco inicial é o
  primeiro destino (`probe9/03_depart`).
- Marcador: quadrado 4×4 com borda preta e miolo 2×2, canto em `(x-2,y-2)` do
  ponto `map` do registro 0. O miolo e o rótulo são **brancos** para a cidade
  atual e **amarelos** `(255,255,85)` para os destinos (`probe12/03_return`:
  Oslo branco, Bangkok/San Marino/Cairo amarelos).
- Rótulo: texto em caixa alta na fonte `small` com contorno preto de 1 px,
  origem `(x+4,y-3)` (Paris: ponto `(152,24)` → origem `(166,106)`). Quando o
  texto passaria da borda direita, ele é desenhado **à esquerda** do marcador
  em `x-3-largura`: Port Moresby (ponto `(272,71)`, 62 px) → origem `(207,68)`,
  rótulo terminando em `x=277` e marcador em `x=280..283`. O limiar exato da
  virada é `[unk]`; o port usa `x+4+largura > 299`. `[live]`
- Só a cidade atual e os destinos recebem marcador/rótulo; as outras 26
  cidades **não** são desenhadas por cima do mapa nas capturas
  (`probe9/03_depart`, `probe12/03_return`, BMP `CARMEN10`). `[live]`
- Escolher um destino anima o voo, avança o relógio pelas horas da fórmula
  1990 (`[dec]` `FUN_0000_ecc2`, `0xecc2`): `min((|dx|+|dy|+1)/40 + 2, 7)`,
  com divisão inteira sobre as coordenadas `map` de origem e destino, e volta à
  cidade; o cabeçalho mostra a nova cidade, a descrição e o horário. A tabela
  em `DS:0x1cdc` lida por `FUN_1000_0e3c` (`0x10e3c`) é de **limiares de rank**
  (`[0,1,5,12,20,30]`), não de horas de viagem.
- Navegação `[live]`: `Up`/`Down` movem o foco (com volta), `Return` confirma,
  clique na linha confirma (§4.1), `Esc` volta à cidade.
- O tamanho do mapa e a posição são idênticos aos do BMP `CARMEN10`; usar 1003
  e não o BMP no port. A moldura do mapa cobre o topo dos quatro botões
  (sobram as 3 linhas de baixo) e a borda direita do painel, como na captura.

### 3.10 Roster (Acme → Detective Roster)

`[live]` `probe14/05_hall` (o arquivo tem o roster, apesar do nome; o menu
abriu o roster).

| Elemento | Retângulo |
| --- | --- |
| Painel modal | moldura preta 1 px `(9,27)-(310,184)`; interior branco `(10,28)-(309,183)` |
| Barra de título (azul) | `(11,29)-(308,37)`, texto branco centralizado "Acme Detective Roster" |
| Separador | linha preta em `y=39` |
| Cabeçalho de colunas | topo `y=42`: Name centrado em `x=87`, Rank em `x=204`, Cases em `x=270` |
| Lista | primeira linha com topo `y=53`, passo **11 px**; Name em `x=14`, Rank alinhado à direita em `x=219`, Cases em `x=272` |
| Barra de seleção | preta `(14,51)-(289,62)` na primeira linha |
| Scrollbar | trilho cinza `(290,59)-(304,154)`; polegar **branco** de 6 px cujo topo vai de `y=59` a `148` conforme a linha selecionada; setas preta e sombra em `x=305..307` |
| Botões | Delete `(110,167)-(205,179)`, Cancel `(210,167)-(305,179)`; moldura preta 1 px, interior amarelo `(255,255,85)`, rótulo preto e nome da tecla amarelo com contorno preto |

- Abre por cima da cidade; o cabeçalho e os botões da cidade continuam
  visíveis nas bordas.
- Os rótulos dos botões na captura são "Delete" + "CTRL-D" e "Cancel" + "ESC"
  (o nome da tecla é amarelo com contorno preto, como um keycap); o título e as
  colunas vêm do bloco ASCII do EXE (`0x1B293`, `0x1B490`, `0x1B495`,
  `0x1B49A`).
- A primeira linha aparece selecionada na captura. Navegação e Delete `[live]`
  (`probe39/r01..r13`, `probe40/r00..r14`, `probe41/10..31`):
  - `Up`/`Down` andam uma linha e **param** nas pontas (não dão a volta);
  - `PageUp`/`PageDown` andam uma página (10 linhas) e rolam a lista; para
    cima a seleção fica na primeira linha visível, para baixo na última
    (`probe39/r05..r06`);
  - clique numa linha seleciona aquela linha (`probe40/r10..r11`);
  - `Esc`/clique em Cancel fecham; `Return`, `Space`, letras e a tecla
    `Delete` sozinha **não** fecham nem apagam (`probe41/20..25`);
  - `Ctrl-D` e o botão **Delete** apagam a linha selecionada, deslocam a lista,
    mantêm a barra no próximo registro e gravam na hora no `ACME.DAT`
    (`probe39/r09`, `probe39/r12`, `probe40/r13`, `probe41/31`);
  - o polegar branco da scrollbar acompanha o índice selecionado (`probe39`/
    `probe40`), não o deslocamento da lista.
- O port reusa o modelo `roster` do `GameFlow`/`save_store` (nome, rank e
  casos) e o layout acima. A remoção vive no `GameFlow.roster_remove_at`, que
  grava o perfil 1990; o caminho 1986 continua no menu F9.

### 3.11 Hall of Fame

`[live]` `probe16/04_hall.png`, Hall populado com `Ben`, `zygy`, `Hana` e
`Hannah` no `ACME.DAT` (o `probe14/05_hall` é o roster, apesar do nome).

- O painel visível é **250×150** em `(35,30)-(284,179)`. O recurso 3001 tem
  258×150, mas o original desenha só as primeiras 250 colunas: a coluna
  dourada da direita aparece **truncada** em `x=284`. Não há retângulo preto
  de fundo; a tela do jogo continua visível em volta do modal.
- Barra de título acima do painel: moldura branca de 1 px em
  `(35,18)-(284,28)`, barra azul `(36,19)-(283,27)`, plaqueta branca
  `(123,19)-(196,27)` e "Hall of Fame" preto em `body` com topo `y=19`,
  centrado em `x=160`. Separador preto em `y=29`.
- Nomes: fonte `small` (5 px), por isso as minúsculas do save aparecem em
  maiúsculas, cor amarela `UI_YELLOW` `(255,255,85)`. Duas colunas centradas
  em `x=114` e `x=214`; primeira linha com topo `y=76` e passo vertical **6**.
  O `x` de cada nome é `centro - largura/2` com divisão inteira (Ben
  `106..120`, zygy `203..224`, Hana `104..123`, Hannah `198..228`).
- Ordem de leitura por **coluna**: índice 0 na esquerda/linha 0, 1 na
  direita/linha 0, 2 na esquerda/linha 1, 3 na direita/linha 1. A captura
  mostra BEN/HANA à esquerda e ZYGY/HANNAH à direita.
- Rodapé: botão **Cancel** `(185,163)-(280,175)` (96×13), moldura preta e
  fundo amarelo; "Cancel" preto em `body` no topo `y=165` e a tecla "ESC"
  amarela com contorno preto. O rodapé "Press any key…" do sign-on **não**
  aparece no Hall. A regra interna que posiciona o grupo rótulo+tecla e a
  métrica exata do keycap são `[unk]`; o port reusa o botão do roster.
- Fechamento: **só Esc** (`probe17/02_after_esc`) ou **clique no Cancel**
  (`probe18/08_after_cancel_click`). Return, Space, letras e clique no painel
  não fecham (`probe16/06_after_x`, `probe18/02_after_return`,
  `probe18/04_after_space`, `probe18/06_after_art_click`).
- Vazio: "The Hall of Fame is empty." (`0x1B464`); a posição/fonte exata é
  `[unk]` (sem captura do Hall vazio) e o port mantém `body` branco em
  `(160,95)`. O título "HALL OF FAME" dourado faz parte do bitmap 3001; a
  barra azul com "Hall of Fame" é desenhada por cima.

### 3.12 Dossiers (vilões)

`[live]` `probe14/06_menu_d` (dropdown), `probe19/01..10_card` e
`probe20/01..10_card` (os 10 cards).

- Dropdown `(126,11)-(238,122)` (moldura preta 1 px; interior branco
  `(127,12)-(237,121)`), texto em `x=136`, primeiro topo `y=13`, passo 11.
  Os 10 vilões, na ordem da captura:
  Carmen Sandiego, Merey LaRoc, Dazzle Annie, Lady Agatha, Len Bulk,
  Scar Graynolt, Nick Brunch, Fast Eddie B, Ihor Ihorovich, Katherine Drib.
  A ordem casa com `program.json.suspects`, então o port lê dali.
- Selecionar um vilão abre o **card** (`[live]` medido pixel a pixel em
  `probe19/01_card.png` e `probe20/01_card.png`, com os 10 em
  `probe19/01..10_card.png`):
  - Painel branco `(21,48)-(294,186)`, borda preta de 1 px
    `(20,47)-(295,187)` e borda clara/escura B/W/B/W de 1 px em cada lado
    direito e inferior (`x=296/297/298`, `y=188/189/190`). Não há retângulo
    de fundo escuro: a cidade continua visível em volta.
  - Aba do título com moldura preta `(166,36)-(275,47)` e interior branco
    `(167,37)-(274,47)`, aberta para o painel; o **nome curto do dropdown**
    em maiúsculas na fonte `small`, topo `y=41`, centrado em `x=221`
    (`CARMEN SANDIEGO`, `KATHERINE DRIB`, …).
  - Retrato `1301..1310` (64×76) em `(31,58)`, passe-partout branco de 2 px
    `(29,56)-(96,135)`, moldura preta `(28,55)-(97,136)` e sombra preta
    deslocada (2 px à direita, 1 px abaixo).
  - Oito campos: `Name`, `Sex`, `Occupation`, `Hobby`, `Hair Color`, `Auto`,
    `Feature`, `Other` (rótulos contíguos no EXE a partir de `0x1B00E`). Os
    seis primeiros começam em `x=107`; `Feature` e `Other` em `x=31`. Topos
    `58,70,82,106,118,130,142,166` e passo 10 dentro do bloco (o bloco de
    duas linhas ocupa 24 px e não desloca o próximo campo). Rótulo em `body`
    preto, valor em `narrow` preto; o valor começa depois de `rótulo + ": "`
    e, quando quebra, volta para o `x` do campo. A quebra é antes de `x=294`;
    os 10 cards confirmam a regra (Occupation/Feature/Other com 1 ou 2
    linhas).
  - O título usa o nome curto, mas o campo `Name` traz o nome completo do
    registro (`Katherine "Boom-Boom" Drib`).
  - Não há botão visível. **Qualquer tecla ou clique fecha o card**
    (`probe21`: `x`, espaço, `Return`, `Esc`, `q`, `d` e cliques no centro,
    no retrato, no título e no nome voltam à cidade). O clique num item do
    dropdown **fecha o menu sem abrir o card** (`probe19/11`,
    `probe20/13`, confirmado com clique rápido, lento e duplo em
    `probe39/m09..m11` e `probe40/i02..i03`); só a seleção por teclado
    (Down + Return) abre o card.
- Registros do EXE: tabela de 10 offsets u16 em `0x19D91`, relativa ao
  segmento de dados `DS=0x196F` (registro 0 = `0x196F0+0x06B5 = 0x19DA5`).
  Cada registro tem 8 strings ASCII NUL-terminadas, sem tamanho fixo, na
  ordem dos rótulos. O pack grava `dossier_strings.json` (rótulos, 10 nomes
  curtos do dropdown e os 10 registros) e o loader expõe
  `has_dossier_strings()`, `get_dossier_labels()`, `get_dossier_menu_names()`,
  `get_dossier_count()`, `get_dossier_record(i)` e `get_dossier_menu_name(i)`.
- Observação: **Dossiers não é o computador de mandados**; o mandado fica no
  botão CRIME da cidade. `[live]`

### 3.13 Desfecho e próximo caso (G3)

`[live]` `build/1990/ui/probe_outcome_burst2/t51_*` (timeout capturado passo a
passo); `[dec]` `FUN_1000_17c8` (estados 0x3e8/0x7d0/0xbb8/0xfa0/0x1388/
0x1770 e 0x1b58/0x1b59) e as strings em `outcome_strings.json`; `[dat]` arte
1630.

- Gatilhos: chegar ao esconderijo certo, investigar o local do esconderijo,
  ou o relógio passar de domingo 17h. O timeout capturado entrou na tela com
  o cabeçalho em **domingo, 18h** (a viagem começou às 17h e terminou às 18h).
- A tela é a do **sign-on** com o cabeçalho da cidade: fundo branco, menu
  global, cabeçalho `(1,12)-(146,41)` com nome e dia/hora, painel esquerdo
  `(1,43)-(146,198)` com a arte 1001 (mesa/impressora) e o papel, painel
  direito `(149,13)-(318,167)` com a jaula **1630** (124×121) em
  **`(172,30)`**, centrada no preto interno `(152,16)-(313,163)`. A faixa de
  baixo é branca; o Yes/No é o diálogo `(152,174)-(233,192)` /
  `(236,174)-(318,192)` do §3.3. `[live]`
- O papel é o do sign-on, mas com regra própria: base fixa em **y=146**, topo
  `max(47, 127 - 10n)` para `n` linhas visíveis (máximo **9**), texto `narrow`
  em `x=24`, primeira linha em `topo+11`, passo 10 e quebra em **92 px**
  (a linha mais longa que cabe é "received word that", 91 px; "We've just
  received", 93 px, quebra). O topo foi medido em n=2 (`107`), n=5 (`77`) e
  n=9 (`47`); a fórmula interpola os pontos intermediários. As perfurações são
  as mesmas do §3.3. `[live]`
- O texto **não é paginado por tecla**: o original imprime os blocos sozinho
  no papel e a pergunta do próximo caso entra no mesmo papel. As pausas
  medidas no burst: 2 s após o cabeçalho "Message from Interpol:", 1 s após
  "Bad news..." e ~2 s antes da pergunta; o texto é digitado caractere a
  caractere (~50 caracteres/s). O papel rola e as linhas antigas saem pelo
  topo. `[live]`
- Textos e ordem por ramo (`[dec]`, `strings-1990.tsv`/`outcome_strings.json`):

  | Ramo | Blocos, na ordem |
  | --- | --- |
  | Timeout | "Message from Interpol:"; "Bad news..."; "We've just received word that %s slipped through your fingers because your investigation took too long!" |
  | Perseguição (prelúdio comum) | "There goes\rthe suspect!" |
  | Sem mandado | "Interpol here."; "You have caught up with %s."; "However, without a warrant we cannot make a legal arrest!"; "It looks like Carmen's gang has gotten away with another caper!" |
  | Suspeito errado | "Interpol here."; "You have trailed %s correctly."; "Unfortunately, you have a warrant for %s."; "Be careful, we could all be sued for false arrest!"; "We hope you do better on your next case." |
  | Sucesso | "Thanks to your help, the %s police have apprehended %s."; "%s had the loot, %s, which will be returned to the grateful residents of %s."; "We here at Interpol thank you for your good work on this case."; "Your success will be noted on your record." **ou** "Good job, %s, you have earned a promotion." + "Your new rank is: %Fs."; "%Fs more %s until your next promotion." |
  | Carmen/Hall | "Fantastic!"; "You have successfully arrested the ring-leader, Carmen Sandiego, and sent her to jail for good!"; "Congratulations, your name will go into the Interpol Hall of Fame!" |

  O contador usa as palavras `One..Ten` do EXE (`0x1BCEC..0x1BD19`) e
  `case`/`cases`. O `%Fs` é a formatação far-string do original: o port
  substitui pelo rank ou pela palavra. A contagem vem da tabela 1990 de
  limiares em `0x1B3CC` = `[0,1,5,12,20,30]` (`FUN_1000_0e3c`), não da tabela
  per-caso do 1986; o pack grava `rank_thresholds.json`. `[dec]`
- Tecla/clique: durante a impressão o original não foi testado; o port adianta
  a impressão com qualquer tecla/clique (decisão do port). Quando a pergunta
  aparece, `Y`/`Return` começa o próximo caso e `N`/`Esc` volta ao título, a
  mesma regra do Game > New (§3.14).
- A arte 1630 aparece também no **timeout** (o suspeito fugiu, mas a tela é a
  mesma); o port não usa mais `outcome_arrest_shown` para escolher a arte no
  caminho 1990. `[live]`
- `[unk]`: a posição/cor da manchete "There goes the suspect!" (o original a
  imprime por `FUN_0000_08f3`, fora do papel, provavelmente como animação
  sobre o painel direito) e o uso das figuras 1631/1632 dentro da jaula nos
  ramos de prisão. O port desenha a manchete como primeiro bloco do papel e
  mantém a jaula 1630 sem as figuras; a página de roster/Hall do 1986 **não**
  é usada no 1990 (o decompilado só salva e redesenha a lista). `[unk]`
- "Ready for your next case, %s?" continua `0x1BCCD` (§3.14); no fim do caso
  ela é desenhada no mesmo papel, com o Yes/No medido.


### 3.14 Menus Game: About, New, Save e Quit (G5)

`[live]` `probe27/02_about_*`, `probe29/*` e `probe34/*`; `[dec]`
`FUN_1000_464e` (save). Os textos vêm de `about_strings.json`, extraído do
bloco do EXE: rótulos em `0x1974C/54/61/72/81`, nomes em
`0x19792/AF/BE/DF/EA`, título em `0x197FA`, versão em `0x19821`, copyright em
`0x19834` e a pergunta em `0x1BCCD`.

**About Carmen…** — caixa modal sobre a tela de trás (a cidade continua
visível em volta):

| Elemento | Retângulo/posição |
| --- | --- |
| Moldura preta (1 px) | `(59,39)-(260,94)` |
| Interior branco | `(60,40)-(259,93)` |
| Linhas fixas (fonte `narrow`, 7 px, passo 10) | `x=64`, topos `44/54/64` |
| Separador vermelho `(255,85,85)` | `y=74`, `x=64..256` |
| Créditos (fonte `small`, 5 px, passo 6) | rótulo à direita em `x=156`; valor em `x=164`; topo `78` e continuação `84` |

- As três linhas fixas são o título, "MS-DOS Version 2.1" e o copyright; o
  `ø` de Brøderbund é o glifo `0x7F` do EXE (a fonte o desenha).
- As cinco páginas de crédito se alternam a cada ≈2,5 s, em ciclo, na ordem
  Design (Gene Portwood / Lauren Elliott), Programming (Glenn Axworthy),
  Graphic Artists (Leila Bronstein / Barbara Lawrence), Music & Sound (Tom
  Rettig) e Product Manager (Cricket Rothrum). A fonte `small` só tem
  maiúsculas, por isso os nomes aparecem em caixa alta.
- Fecha com `Return` ou `Esc` (`probe34`) e volta à tela de trás sem mudar o
  jogo. Outras teclas não foram provadas (`[unk]`); o port só fecha com essas
  duas.

**New** — a pergunta do próximo caso, `probe29`:

- A tela é a cidade (cabeçalho com cidade/dia/hora e descrição do painel
  direito), **sem os quatro botões**; a ilustração é trocada pela arte 1001 e
  a pergunta vai no papel. Ela usa a fonte `narrow` em `x=24`, última linha
  em `y=138` e quebra em 96 px: "Ready for your" / "next case, test?".
- Botões Yes `(150,176)-(229,188)` e No `(234,176)-(313,188)`: moldura preta
  de 1 px, interior amarelo `(255,255,85)`, acelerador vermelho `(170,0,0)` e
  o resto do rótulo preto. Só o **Yes** (o botão padrão) tem sombra cinza
  `(85,85,85)` 2 px à direita/1 abaixo; o No é moldura simples.
- O texto do EXE (`0x1BCCD`, "Ready for your next case, %s? ") substitui a
  string 1986; o `(Y/N)` do 1986 não aparece.
- Yes (`Return`/`Y`) começa um novo caso e cai na identificação/atribuição
  (`probe29/yes_04_yes_19`). O `N` foi ecoado no papel e escondeu o Yes/No,
  mas a captura não fixou o destino exato do cancelamento (`[unk]`); o port
  segue a regra do próximo caso 1990 (`N`/`Esc` → título).

**Save** — silencioso, sem diálogo. O decompilado `FUN_1000_464e` procura o
primeiro `GAME%d.SA` inexistente de 0 a 9999 e grava 102 bytes; a captura
gerou `GAME0.SAV` (o sufixo `.SAV` observado difere do `GAME%d.SA` do EXE,
`[unk]`). Duas amostras de 102 bytes mostram: 13 palavras LE em `0x00..0x19`,
título do caso NUL-terminado em `0x1A` (15 e 28 bytes observados), 47 bytes
fixos em `0x37..0x65` e seis `0xFF` no fim; a semântica de cada campo é
`[unk]`. O port não grava esse binário: usa o `SaveStore` do variant 1990 no
slot único do perfil/caso e mantém os saves 1986 separados; a retomada é
perguntada no papel do sign-on quando o nome do caso salvo é digitado (§3.3,
G8). Save fica desabilitado (cinza) antes de um caso começar, como na captura
do sign-on (`probe25/04_save_focus`).

**Quit** — o original sai para o DOS imediatamente: `probe27/08_quit_00`
mostra o prompt do DOS 0,15 s depois do `Return`, sem confirmação. A string
"Do you really want to quit?" (`0x198FF`) existe no EXE mas não apareceu nesse
caminho (`[unk]` onde é usada). No port o efeito equivalente é voltar ao menu
inicial.

### 3.15 Options: Sound e Joystick (G6)

`[live]` `probe35/01..29`, `probe36/*` e `probe37/*`; `[dec]`
`FUN_0000_a9dc`/`FUN_0000_abd0` (menu data-driven) e `FUN_0000_9476`
(caixa de mensagem). Capturado no título, no sign-on e na cidade.

- O dropdown é o mesmo dos outros menus: moldura preta 1 px em
  `(40,11)-(103,34)`, interior branco deslocado 1 px, dois itens de **11 px**
  com topo `13` e `24` e texto `body` em `x=50` (10 px da moldura externa).
  Abre sem item destacado; `Down`/`Up` percorrem Sound/Joystick.
- O bloco do EXE em `0x1B1F1` codifica cada item como
  `/<letra><scancode><rótulo>` e `!<glifo>` acrescenta um prefixo. Sound é
  `/S\x1f!\x80Sound`: o `\x80` é o glifo **✓** da fonte `body` (7 px de
  tinta, 8 px de avanço), desenhado em `x=42` (moldura+2) e no topo da linha,
  na mesma cor do texto (preto no item normal, branco no focado). Joystick é
  `/J$Joystick` e não tem check. O texto do item é desenhado uma vez (como na
  captura) e o sublinhado do acelerador tem 8 px, de `x-1` a `x+6`.
- **Sound**: começa **ligado** em todo lançamento (check presente em
  `probe35/01_title_options`). Selecionar alterna o check, fecha o dropdown e
  muda o estado do áudio; o check some quando desligado
  (`probe35/04_title_options_after_sound`, `probe35/12`, `probe35/24`/`29`).
  O estado vale para a sessão e atravessa título → sign-on → cidade. Não há
  persistência: `ACME.DAT` e `DESKTOPD.CFG` não mudam ao alternar
  (`probe35`, `probe36`) nem no Game → Quit (`probe37`); ao reabrir o jogo o
  check volta a ligado (`probe37/07_relaunch_options`). As capturas usaram
  DOSBox com `nosound=true`; o efeito audível não foi gravado, e o port liga o
  check ao `SoundBoard` 1990 (o dono da reprodução).
- **Joystick**: selecionar abre uma caixa de mensagem modal **idêntica** nas
  três telas: moldura preta 1 px `(79,49)-(240,95)`, interior branco
  `(80,50)-(239,94)`, texto `body` em `x=84` com topos `54`/`64` e quebra em
  156 px (`Joystick improperly centered or not present.`), e o botão **Ok**
  `(180,78)-(235,90)` com interior amarelo `(255,255,85)`, acelerador `O`
  vermelho `(170,0,0)` e sombra cinza `(85,85,85)` 2 px à direita/1 abaixo
  (mesmo desenho do Yes/No). Fecha com `Return`, `Esc`, o acelerador `O` ou
  clique no Ok; `Space` **não** fecha (`probe36/03_after_space`). Clique fora
  do Ok não foi testado (`[unk]`); o port mantém a caixa modal. O DOSBox não
  tem joystick, então o original só mostra essa mensagem; a calibração com um
  joystick presente é `[unk]` e não foi inventada.
- Strings do EXE: `Options` `0x1B224`, `Sound` `0x1B231`, `Joystick` `0x1B23A`
  (o rótulo começa depois de `/J$`), a mensagem `0x1AA6D` e `Ok` `0x1AA5E`.
  O pack grava `options_strings.json` (5 entradas) e o loader expõe
  `has_options_strings()`/`get_options_strings()`/`find_options_string(key)`.

## 4. Modelo de entrada

### 4.1 Mouse

`[live]` O jogo desenha o cursor e responde a clique; as coordenadas são 1:1
com o framebuffer 320×200. Alvos clicáveis:

| Tela | Alvos |
| --- | --- |
| Barra | **nenhum**: clique esquerdo (rápido/lento/duplo), direito (simples/duplo) e em `y=2/5/9` não abre o menu; itens de dropdown são fechados sem escolha (`probe39/m01..m11`, `probe40/i00..i03`, `probe42`) |
| Options | Sound alterna o check; Joystick abre a caixa de mensagem; o Ok do Joystick fecha (`probe37/04_after_click`) |
| About | o diálogo fecha com `Return`/`Esc`; clique no diálogo não foi testado (`[unk]`) |
| Título/intro | qualquer ponto |
| Sign-on/atribuição | página (qualquer ponto), Yes/No (novo nome e retomada de save), campo do papel |
| Cidade | os 4 botões; o resto não é clicável |
| SEE | lista de conexões (informativa; HIDE no botão) |
| Viagem | linhas de destino; (voltar por Esc) |
| Investigar | 3 ícones e 3 linhas de local |
| Testemunha/suspeito | qualquer ponto para continuar |
| Computador | linhas SEX..COMPUTE (COMPUTE executa) |
| Roster | linhas de registro, Delete e Cancel; clicar numa linha seleciona, Delete apaga e Cancel fecha (`probe39/r12`, `probe40/r10..r11`) |
| Desfecho | qualquer ponto / Yes-No |

### 4.2 Teclado

`[live]`:

- Texto: caracteres, Backspace, Return (o nome ecoa no papel).
- Yes/No do nome novo ("Are you new here?"): `Return` escolhe Yes (o padrão);
  clicar no botão também. Digitar `Y`/`N` **não** responde a esse diálogo — as
  letras caem no campo do nome, que continua ativo por trás dele. Na
  **retomada de save** (`probe43`) o diálogo aceita `Return`/`Y` (Yes) e `N`
  (No); `Esc` abre o menu Game e não responde.
- Páginas de atribuição e falas: qualquer tecla.
- Cidade: `Left`/`Right` movem o foco entre os 4 botões com volta; `Space`
  anda o foco como `Right` (não ativa); `Down`/`Up` não mudam o foco;
  `Return` ativa; `Esc` alterna o menu Game (não volta ao título nem esconde
  o SEE). `probe39/c01..c07`, `probe40/e01..e03`.
- Investigar: `Down`/`Up` percorrem as 3 linhas com volta; `Return` confirma;
  `Esc` fecha (`probe40/q00..q13`).
- Computador: `Up`/`Down` movem a linha; `Left`/`Right` andam o valor do
  atributo focado; `Return` avança o valor ou executa COMPUTE; `Esc` sai
  (`probe39/w03..w08`).
- Menus: `Alt+G/O/A/D` abrem; `Esc` fecha o Game e `Esc` no menu da cidade
  abre/fecha o Game. `Down`/`Up` percorrem o dropdown de forma linear (param
  nas pontas) e `Return` escolhe; o clique na barra ou no item não escolhe
  (`probe40`).
- Game: About fecha com `Return`/`Esc`; New usa Yes (`Return`/`Y`) e No
  (`N`/`Esc`); Save é silencioso; Quit sai para o DOS.
- Options (`probe35`/`probe36`): `Alt+O` abre, `Down`/`Up` focam
  Sound/Joystick, `Return` escolhe e fecha. Sound alterna o check; Joystick
  abre a mensagem, que fecha com `Return`, `Esc`, `O` ou clique no Ok (Space
  não fecha).
- Roster: `Up`/`Down` e `PageUp`/`PageDown` movem a seleção (param nas
  pontas); `Ctrl-D` e o botão Delete apagam a linha selecionada e gravam;
  `Delete` sozinho, `Return`, `Space` e letras não fazem nada; `Esc`/Cancel
  fecham (`probe39`/`probe40`/`probe41`).
- Atalhos globais do 1986 (`Ctrl-F` Hall, `Ctrl-L` roster, `Ctrl-D` menu de
  delete) **não existem** no menu da cidade 1990: testados e sem efeito
  (`probe40/e06_*`).

### 4.3 Mapeamento para o port (teclado, toque, gamepad)

- **Toque**: usar as mesmas hit areas (botões de 43×29 já são grandes); o
  popup de investigar tem 3 linhas de 13 px — aumentar a área de toque para
  ~24 px de altura. O sign-on precisa do teclado virtual que o port 1986 já
  tem; o papel é pequeno, então desenhar o texto digitado também no rodapé ou
  usar o teclado em sheet.
- **Gamepad**: D-pad = foco (Left/Right nos 4 botões; Up/Down nas listas),
  A = Return, B = Esc, e um botão de menu para a barra. Os dropdowns podem ser
  sheets no topo.
- **Teclado físico**: manter as teclas do original (setas + Return + Esc +
  Alt+letra) e acrescentar atalhos do port para as quatro ações.
- **Menu bar**: no desktop, desenhar a barra e dropdowns; no toque, os mesmos
  quatro menus como botões no topo. O original já reserva os 12 px da barra e
  todo o layout começa em `y=12`; o port deve manter essa origem, sem deslocar
  os painéis.

## 5. Reaproveitamento do núcleo/flow 1986

### 5.1 Reusar sem mudança de regra

| Área | O que reusar |
| --- | --- |
| Caso | `case_engine.gd`: modelo de cidade/suspeito/tesouro, descrição, 3 pistas, esconderijo, suspeito fugindo (`move_suspect`), timeout. O **sorteio** não é o do 1986: a ordem provada do 1990 é cidade -> tesouro -> suspeito com LCG de 32 bits (§5.2 e G14). |
| Pistas | modelo `clues[] {category, location, text}` e a substituição de pronomes. O 1990 acrescenta a 4ª forma (objeto) — o decodificador já expande `0x80..0x83`. |
| Viagem | `travel_graph.gd` (até 4 vizinhos, sem repetir cidades a ≤4 saltos) e a fórmula de horas própria do 1990 (mín. 2, máx. 7). |
| Relógio | `game_clock.gd`: segunda 9h → domingo 17h, avanço por ação/viagem. |
| Mandado | `compute_warrant` e a eliminação por 5 atributos (SEX, HOBBY, HAIR, FEATURE, VEHICLE/AUTO). |
| Desfecho | composição das páginas e estágios arrest/chase/jail, roster/Hall no fim. |
| Roster/Hall | modelo de dados (nome, rank, casos; limite 28) e promoção por casos. |
| Saves | `save_store.gd` com `variant = "1990"` (arquivos JSON separados), mantendo o mesmo esquema; a pergunta de retomada e os ramos Yes/No usam esse store (§3.3, G8). O original usa `GAME%d.SA`/`ACME.DAT`; compatibilidade com esses arquivos é opcional. |
| Fluxo | `game_flow.gd` como esqueleto de estados; `State.TITLE/SIGN_ON/ASSIGNMENT/CITY` e `Screen` continuam válidos. |
| Entrada | `handle_key`/`handle_touch`, teclado virtual, opções de aleatoriedade, áudio. |

### 5.2 Específico de 1990 (não reusar do 1986)

| Item | Por quê |
| --- | --- |
| Sorteio e RNG do caso | LCG de 32 bits (`0x343FD`/`0x269EC3`, estado em `DS:0x3494/0x3496`) no lugar do LCG16; draws diretos do início em cidade (`0x1181D`) -> tesouro (`0x11870`) -> suspeito (`0x11C14`). A tabela de atributos 1990 é a transposta da 1986 (`0x1BD9E`), já carregada pelo pack. Ligar isso ao núcleo exige provar a lista de cidades, o grafo de viagem e a ordem da pista; até lá o caminho atual fica (G14). |
| Layout da cidade | Painéis, ilustração 138×149, header de duas linhas e os 4 botões VGA. |
| Barra de menu e dropdowns | O 1986 usa teclas (Ctrl-D/Ctrl-F etc.); o 1990 tem menu sempre visível com About/New/Save/Quit, Sound/Joystick, Roster/Hall, Dossiers. |
| Sign-on no papel | Texto no papel da impressora, diálogo Yes/No, atribuição em 3 páginas na mesma tela. |
| SEE/HIDE | Lista de conexões no cabeçalho. |
| Investigar | Popup de 3 locais com ícones 1200, retrato 1100, balão e papel da testemunha; suspeito 1400. |
| Computador | Painel in-place 1001/1002 com formulário de 6 linhas. |
| Viagem | Mapa 1003 (300×107) + lista; coordenadas 1990 dos pontos. |
| Dossiers | Navegador dos 10 vilões (retratos 1300). |
| Roster/Hall/Desfecho | Geometria e arte VGA (3001, 1600, 1630, 01–05). |
| Fontes | Três fontes proporcionais (`small`, `body`, `narrow`) no EXE, em `fonts.json`; a `bitmap_font.gd` de 1986 é CGA e não serve. Ver `reference/1990/fonts.md`. |
| Texto | Texto reescrito (4 formas de pronome, novos templates) e nomes de papel. |

## 6. Recursos

### 6.1 BMPs do pacote (21 telas estáticas)

| BMP | Conteúdo | Uso no fluxo |
| --- | --- | --- |
| 01–05 | poses amostradas do ladrão (01–02) e dos policiais (03–05) andando, fundo preto | sprites da intro/attract e fuga; o ciclo do original tem mais poses do que os BMPs (§3.1) |
| 06 | título (cartões-postais, lupa, logo) | título |
| 07 | "HEADQUARTERS", mesa/impressora, papel | sign-on/atribuição |
| 08 | San Marino, segunda 9h, descrição | cidade |
| 09 | San Marino, segunda 11h, testemunha + balão | investigar |
| 10 | mapa-múndi + lista de conexões | SEE/viagem |
| 11 | Reykjavik, segunda 14h, descrição | cidade |
| 12 | Reykjavik, segunda 16h, suspeito no painel | investigação (suspeito) |
| 13 | Port Moresby | cidade |
| 14 | Moscow | cidade |
| 15 | Paris | cidade |
| 16 | Buenos Aires | cidade |
| 17 | San Marino, quinta 17h | cidade (prazo) |
| 18 | Singapore | cidade |
| 19 | Bangkok | cidade |
| 20 | Kigali | cidade |
| 21 | San Marino, quarta 17h | cidade |

Os BMPs 08–21 são exemplos de 9 cidades; a ilustração real de qualquer cidade
vem do `CITIES.DAT` (registro `+2`), com a paleta do `+1`.

> Correção de `bmp-screens.md`: o BMP **10** não é uma cidade, é a tela de
> viagem/conexões (mapa + lista). O BMP **12** é Reykjavik com o suspeito no
> painel, não uma cidade "com botões" apenas. Os demais 13–21 são cidades.

### 6.2 `CARMEN.DAT` — grupos de UI `[dat]`

Cada grupo `N00` é a paleta (99 bytes, 16 cores); os recursos `N01..` usam essa
paleta.

| Grupo | Conteúdo | Uso |
| --- | --- | --- |
| 1000 | paleta + 1001 mesa/impressora 138×149, 1002 monitor 162×148, 1003 mapa 300×107, 1004–1008 ícones dos botões 33×23 (1004 HIDE, 1005 SEE, 1006 DEPART, 1007 ?, 1008 CRIME) | sign-on, computador, viagem, cidade |
| 1100 | paleta + 36 retratos de testemunha 34×54 | investigar |
| 1200 | paleta + 12 ícones de local 54×32 | popup de investigar |
| 1300 | paleta + 10 retratos de vilão 64×76 | dossiers e suspeito |
| 1400 | paleta + corpos/poses do suspeito 46×42/48×32 | suspeito visto / fuga |
| 1500 | paleta + armas (machado 1501–1504, pistolas 1505–1508, faca 1509) | animação de perseguição (`FUN_1000_2edd`), **uso provado** em `0x12edd.c:159-185` (faixas 1–4/5–8/9); geometria/tempo `[unk]` |
| 1600 | paleta + 1601–1606 cenas de prisão, 1607–1611 trio de policiais, 1612–1619 ladrão, 1620–1629 policial, 1630 jaula 124×121, 1631/1632 preso 45×67 | intro (1607–1619) e desfecho: 1601–1606/1620–1629 **provados** em `FUN_1000_17c8` (`0x1201a`/`0x1208d`); 1630 provado por captura; 1631/1632 `[unk]` |
| 2000 | paleta + 2001 logo 245×142 + 2002–2005 cintilações 15×20 (não são reticências) | splash; 2003/2005 **provados** em `probe15` em (122,60) e (185,60); 2002/2004 inferidos |
| 2100 | paleta + 2101 título 320×188 | título |
| 2200–2500 | paleta + 4 fachadas da ACME 259×148 (2201/2301/2401/2501) | cartaz da intro, escolhido por `(segundos % 12)/3` |
| 3000 | paleta + 3001 moldura do Hall 258×150 | Hall da Fama |

- Os ids 10–12 são texto Huffman (perguntas de promoção/respostas), não
  imagens. Os ids 100–101 e 200–229 continuam sem classificação e não são a
  fonte: as três fontes proporcionais estão no `CARMEN.EXE` em `0x18150`,
  `0x184F5` e `0x18AEC` (ver `reference/1990/fonts.md`).
- O pack atual (`build/1990/pack`, copiado para `godot/assets/generated-1990/`)
  exporta os 135 recursos de UI acima, cada um renderizado com a paleta `N00`
  do grupo, além das 21 telas, 30 cidades, 30 paletas, os 12 nomes de local
  (`locations.json`), as três fontes (`fonts.json`) e as tabelas da testemunha
  (`clue_strings.json`: 36 papéis em `0x1A5CA`, 8 prefixos em `0x1AAD6`, 12
  respostas genéricas em `0x1A798`, 4 falas da cidade do suspeito em `0x1AD0C`
  e 40 células de atributo) e os rótulos/mensagens do CRIME
  (`computer_strings.json`, 13 strings em `0x1AE50`..`0x1AF1A`), além dos 10
  registros de vilão e seus rótulos (`dossier_strings.json`: 8 rótulos em
  `0x1B00E`, 10 nomes curtos em `0x1B311` e 10 registros de 8 campos a partir
  de `0x19DA5`) e os rótulos do Options com a caixa do Joystick
  (`options_strings.json`: `Options` `0x1B224`, `Sound` `0x1B231`,
  `Joystick` `0x1B23A`, a mensagem `0x1AA6D` e `Ok` `0x1AA5E`) e o bloco do
  epílogo com os textos de cada ramo e as palavras `One..Ten`
  (`outcome_strings.json`: `0x1B894`..`0x1BD2E`), as duas linhas do cartaz da
  intro em `strings.json` 37 entradas (`intro_caper` `0x19874` e `intro_crack`
  `0x1989C`), a pergunta/avisos da retomada de save (`resume_strings.json`:
  `0x1B6D7`, `0x1B71A`, `0x1B722`) e a progressão de rank 1990
  de seis limiares em `0x1B3CC` (`rank_thresholds.json`). O loader
  (`godot/src/assets/resource_pack_1990.gd`) expõe `resources.json` por
  `find_resource(id)`/`load_resource_texture(id)`, `locations.json` por
  `find_location(index)`, `fonts.json` por `find_font(name)`/`get_fonts()`,
  `clue_strings.json` por `has_clue_strings()`/`get_clue_strings()`,
  `computer_strings.json` por
  `has_computer_strings()`/`get_computer_strings()`, `dossier_strings.json`
  por `has_dossier_strings()`/`get_dossier_labels()`/
  `get_dossier_menu_names()`/`get_dossier_count()`/`get_dossier_record(i)` e
  `options_strings.json` por `has_options_strings()`/
  `get_options_strings()`/`find_options_string(key)` e `outcome_strings.json`
  por `has_outcome_strings()`/`get_outcome_strings()`/
  `find_outcome_string(key)`; `resume_strings.json` por
  `has_resume_strings()`/`get_resume_strings()`/`find_resume_string(key)`;
  `rank_thresholds.json` por
  `has_rank_thresholds()`/`get_rank_thresholds()`;
  `godot/src/core/bitmap_font_1990.gd` mede e quebra texto.

### 6.3 `CITIES.DAT` — o que cada tela lê

| Registro | Conteúdo | Tela |
| --- | --- | --- |
| `cidade*100+0` | nome + dados de mapa (ver abaixo) | viagem (pontos/rótulos) |
| `+1` | paleta de 16 cores | ilustração |
| `+2` | ilustração 138×149 (4 bpp) | cidade |
| `+3` | descrição | painel direito |
| `+4` | itens/tesouro | atribuição/desfecho |
| `+10` | `[prefixo][count][count × {0, categoria}]`; categorias 1..12 | popup de investigar |
| `+11..+22` | templates de pista | balão da testemunha |

O registro `+10` não são 3 bytes crus: é um prefixo, um `count` e pares
`{0, categoria}`. O pack grava só as categorias (sem o padding) em
`categories`, e `locations.json` traz os 12 nomes na ordem dos índices 1..12:
Bank, Hotel, Museum, Sport Club, Library, Airport, Harbor, Riverfront, Palace,
Stock Exchange, Marketplace, Foreign Ministry. A tabela está contígua no EXE
em `0x1A558`; o ponteiro explícito para ela não foi localizado, mas a ordem
casa com os índices usados pelas cidades.

O registro 0 tem 5 bytes antes do nome:
`[prefixo 1 byte][y u8][0 reservado][x u16 LE][nome NUL]`. `x` e `y` são
pixels no mapa 1003 (300×107); o overlay das 30 cidades cai nos continentes e
`x` acompanha a longitude. O prefixo é o campo de 1 byte comum a todo payload
e o byte reservado é sempre 0; ambos ficam `[unk]` no pack, que também guarda
`raw` em hex. Exemplo (Athens): `cf 23 00 aa 00` → prefixo `207`, y `35`,
reservado `0`, x `170`.

## 7. Lacunas de evidência e plano de captura

As capturas desta análise estão em `build/1990/ui/probe*/` (ignorado). O que
falta, com o roteiro de DOSBox:

| Id | Lacuna | Como capturar |
| --- | --- | --- |
| G1 | Fontes (corpo e cabeçalho) e a barra | **Fechado para as fontes:** três fontes proporcionais no EXE em `0x18150` (`small`), `0x184F5` (`body`) e `0x18AEC` (`narrow`); formato e prova em `reference/1990/fonts.md`, extração em `tools/decode_1990.py` e `fonts.json` no pack. `body` reproduz barra, cabeçalho e corpo pixel a pixel; `small` a legenda da testemunha e `narrow` o roster. Os ids 10–12 são texto Huffman; 100–101/200–229 seguem sem classificação e não são a fonte. |
| G2 | Hall da Fama 1990 | **Fechado para o Hall populado:** `probe16/04_hall.png` mede o 3001 recortado em `(35,30)-(284,179)` (250×150; o original corta as 8 colunas da direita), a barra de título `(36,19)-(283,27)` com plaqueta branca `(123,19)-(196,27)`, os nomes na fonte `small` amarela, duas colunas centradas em `x=114/214`, topo `76`, passo `6`, ordem por coluna, e o botão Cancel `(185,163)-(280,175)`. Fecha só com Esc ou clique no Cancel; Return, Space e clique no painel não fecham. **Hall vazio fechado (item 30):** `probe30b/08_hall_empty` mostra "THE HALL OF FAME IS EMPTY." em `small` amarelo `(255,255,85)`, tinta y=102..106, caixa x=97..221 (centro 159); o port passou a desenhar assim. Resta `[unk]` só a regra interna do grupo Cancel/ESC (o port reusa o botão do roster). |
| G3 | Desfechos | **Fechado para o timeout e para os textos/ordem dos sete ramos:** `probe_outcome_burst2/t51_*` captura a tela e a impressão contínua do timeout (papel em `x=24`, quebra 92 px, base y=146, topo `max(47,127-10n)`, jaula 1630 em `(172,30)`, Yes/No `(152,174)`/`(236,174)`, pausas de 2 s/1 s). `FUN_1000_17c8` + `outcome_strings.json` provam a ordem dos blocos de perseguição, sem mandado, suspeito errado, sucesso (com/sem promoção) e Carmen/Hall. **Fechados os dois `[unk]` com captura (item 29):** a manchete "There goes\rsuspect!" é branca `(255,255,255)`, fonte `body`, duas linhas centralizadas em x=232,5 com topos 129/139 no painel direito, ~4 s (`probe29/10_outcome_035`), impressa por `FUN_0000_08f3` a partir de `DS:0x2234` (arquivo `0x1B924`); não é bloco do papel. As figuras **1631** (sem algemas, pré-papel) e **1632** (algemado, tela final) aparecem no ramo de prisão em **`(211,60)` 45×67**, dentro da jaula 1630 (`probe29/10_outcome_129`/`185`); o timeout `t51_018` mantém a janela **vazia**. O port desenha a manchete no painel e a 1632 na tela final; a 1631 fica para quando a fase pré-papel existir. |
| G4 | Dossiê de vilão | **Fechado para o card:** `probe19/01..10_card` e `probe20/01..10_card` medem o painel branco `(21,48)-(294,186)`, a borda B/W/B/W em `x=296..298`/`y=188..190`, a aba do título `(166,36)-(275,47)` com o nome curto em `small` (topo 41, centro 221), o retrato 1301..1310 em `(31,58)` com passe-partout de 2 px, os oito campos em `x=107` (seis primeiros) e `x=31` (Feature/Other), topos `58,70,82,106,118,130,142,166`, passo 10, rótulo `body`/valor `narrow` e quebra antes de `x=294`. Os registros saem da tabela de offsets em `0x19D91` (base `0x196F0`) e estão em `dossier_strings.json`. O fechamento é por qualquer tecla ou clique (`probe21`). O clique num item do dropdown **fecha o menu sem abrir o card** (`probe39/m09..m11`, `probe40/i02..i03`); só `Down`+`Return` seleciona. |
| G5 | About Carmen / New / Save / Quit | **Fechado para os quatro itens:** About é a caixa `(59,39)-(260,94)` com 5 páginas de crédito (fonte `narrow`/`small`, fecho por Return/Esc); New é a pergunta do próximo caso no papel, sem os quatro botões, com Yes/No medidos; Save grava 102 bytes no primeiro `GAME%d.SAV` livre, sem diálogo; Quit sai para o DOS sem confirmação. Textos em `about_strings.json`. **About e New fechados no item 30:** About fecha com **qualquer tecla** (Space, letra e as quatro setas, consumidas; `probe30c`) e o clique fecha mas **passa para a tela de trás**; no New, `N` ecoa a resposta, esconde o Yes/No e após ~4–5 s reinicia o attract no splash (`probe30j`), enquanto `Esc` abre o dropdown Game (`probe30k`), não cancela. Restam `[unk]`: o uso da string "Do you really want to quit?" (`0x198FF`, sem referência de código; provável código morto), a semântica dos campos do `GAME0.SAV` e o sufixo `.SAV` vs `GAME%d.SA`. |
| G6 | Options (Sound/Joystick) | **Fechado para o comportamento visível:** `probe35` capturou o dropdown no título, sign-on e cidade; Sound começa ligado com o check `0x80` da fonte `body`, alterna e fecha o menu, mantém o estado em memória entre telas e **não** grava em `ACME.DAT`/`DESKTOPD.CFG` (`probe36`/`probe37`; após Quit + relançar, volta ligado). Joystick abre a caixa modal `(79,49)-(240,95)` com "Joystick improperly centered or not present." e o botão Ok `(180,78)`; fecha com Return/Esc/O/clique, não com Space (`probe36/03_after_space`). Textos em `options_strings.json` (`0x1B224/0x1B231/0x1B23A/0x1AA6D/0x1AA5E`). Restam `[unk]`: o efeito audível exato do check (DOSBox rodou com `nosound=true`; o port liga o flag ao `SoundBoard` 1990) e a calibração quando há joystick presente (o ambiente de captura não tinha). |
| G7 | Interação fina | **Fechado (`probe39`, `probe40`, `probe41`, `probe42`):** (1) clique nos rótulos da barra **não** abre menu: esquerdo rápido (0,08 s), lento (0,25–0,35 s), duplo, direito simples/duplo e `y=2/5/9`; só `Alt+letra` (e `Esc` para o Game). (2) Clique num item de dropdown **fecha sem escolher**; a seleção é só por teclado. (3) `Down`/`Up` nos dropdowns são lineares, param nas pontas e `Up` no primeiro limpa o destaque (`-1`); no popup de investigar as setas dão a volta nas 3 linhas. (4) O foco inicial dos 4 botões é o **`?`** ao chegar por clique; `Space` anda o foco como `Right` e `Down`/`Up` não movem. (5) `Ctrl-F`, `Ctrl-L` e `Ctrl-D` no menu da cidade **não existem** (sem efeito); `Esc` alterna o menu Game. (6) No computador `Left/Right` andam os valores do atributo (brown→vazio→brown→blond). (7) No roster `Up`/`Down`/`PageUp`/`PageDown` navegam (param nas pontas), clique na linha seleciona, `Delete` sozinho não apaga, `Ctrl-D`/botão Delete apagam e gravam, `Esc`/Cancel fecham. `probe14/09_down_*` e `probe9/03_depart` continuam válidos. **Fechados no item 30:** o balão da testemunha/suspeito **não é modal** e nenhuma tecla/clique o dispensa (a entrada atravessa; `probe30h`); o roster com 20/40 registros rola com polegar de 6 px em `topo = 59 + round(90·i/(n−1))` e PageUp/PageDown andam 10; o sign-on com roster cheio (40) mostra "Interpol files are full." + "Please sign on as one of the detectives on file or delete (use ALT-R) an old detective…". `[unk]` restante: a confirmação do popup de investigação por Return (não funcionou em 2 execuções de teste). |
| G8 | Save/roster 1990 | **Fechado para o fluxo de retomada (item 20):** `probe43` capturou a pergunta "Do you wish to resume your saved game (if not, it will be erased)?" + `(Y/N)` no papel do sign-on, com a quebra/posição do §3.3 e os botões Yes/No do §3.14. Yes (`Return`/`Y`) retoma o caso e apaga o save; No (`N`) apaga e segue o `*** FLASH ***` do caso novo; `Esc` abre o Game. Save ausente/ilegível ainda pergunta (o `ACME.DAT` guarda o slot) e Yes imprime "Sorry, it was not possible to resume your saved game." + "Press any key or button to continue."; a tecla segue o caso novo. Textos em `resume_strings.json` (`0x1B6D7`, `0x1B71A`, `0x1B722`). Restam `[unk]`: a semântica dos 13 words/47 bytes do `GAME0.SAV` (a captura salvou em Bamako e o Yes caiu em Budapest, então não está provado se o binário guarda cidade/relógio ou reinicia o caso pela semente; o port restaura o estado exato do `SaveStore`), o sufixo `.SAV` vs `GAME%d.SA`, o comportamento com o save corrompido no lugar de ausente (a captura com os primeiros bytes zerados ficou presa no `(Y/N) Y`, sem o aviso) e o vínculo exato roster→slot (o port usa o nome do caso salvo no `SaveStore`). |
| G9 | Coordenadas do mapa 1990 | **Fechado para a viagem:** o registro 0 dá o ponto `(x,y)` do 1003; o marcador é 4×4 em `(x-2,y-2)` e o rótulo `small` em `(x+4,y-3)`, com contorno preto. Quando o rótulo passaria da borda direita, ele vai para a esquerda do marcador (`x-3-largura`), como Port Moresby. Só a cidade atual (branca) e os destinos (amarelos) recebem marcador/rótulo, não as 30. O limiar exato da virada é `[unk]`; o port usa `x+4+largura > 299`. |
| G10 | Recursos 1500/1601–1629/2002–2005/1004–1008/2200–2500 | **Fechado para 1004–1008 (item 19):** são os ícones dos quatro botões da cidade em 33×23, em `(x+4,172)`, comparados pixel a pixel com `probe_outcome_burst2/t50_007` (1004 HIDE, 1006 DEPART, 1007 ?, 1008 CRIME) e `probe_item18_body5/06_result_03` (1005 SEE); o shell passou a desenhá-los. **Fechado para 1601–1629:** o grupo 1600 é a arte da intro e do desfecho; `probe15` prova o ladrão (1613/1615/1617/1619, y=148) e o trio de policiais (1607–1611, y=149), e `FUN_1000_17c8` (`0x11ef0..0x12083`) usa as faixas 1–6, 7–11, 12–19 e 20–29 na animação de perseguição/prisão. O shell já usa os quadros na intro; 1601–1606/1620–1629 são a mesma animação de desfecho (não implementada). **Fechado para 2200–2500:** o cartaz da intro usa a fachada `2201 + 100i`, escolhida por `(segundos % 12)/3` na tabela `DS:0x1C1A` (arquivo `0x1B30A`, `[2200,2300,2400,2500]`) por `FUN_1000_0998`; `probe2/c_t32` mostra 2201 em `(30,32)`, com as linhas `0x19874`/`0x1989C` em `narrow` (y=18/185, centro 159,5); o shell desenha as quatro. **Fechado para 1500 (uso provado e implementado):** `FUN_1000_2edd` usa as faixas 1–4/5–8/9 (as armas 1501–1509) na transição de investigação quando a cidade atual é a do suspeito (`*0x3982 == *0x399c`); o port desenha a arma, o jitter, o corpo 1407 e a fuga 1401–1404/1405–1409/1410–1417. O formato dos scripts `0x17dd` e a taxa de `DAT_2c9c` foram decodificados (60 Hz; `0x14` = 20 ticks), e o port usa as sequências/durações provadas. Restam `[unk]` o header/hotspot do sprite e os opcodes `0x80`/`0x90`. **Fechado para 2002–2005 (cintilação):** não são reticências nem o cursor; as quatro imagens 15×20 são as fases do ciclo `2002→2003→2004→2005→2004→2003→2002`, 1/6 s por passo, em duas rajadas de 7 passos separadas por 7 passos, em (122,60) e (185,60) (`probe30` a 60 fps). O port desenha o ciclo no splash. **Fechado para 1631/1632:** são as mini-celas 45×67 do ramo de prisão em `(211,60)`; 1631 (sem algemas) antes do papel e 1632 (algemado) na tela final (`probe29/10_outcome_129`/`185`). O port desenha a 1632; a 1631 fica para quando a fase pré-papel existir. |
| G11 | Ordem/tempo da intro | **Parcial (medido em `probe15`, 0,4 s):** splash 2001 de ≈1,2 s a 14,0 s (≈12,8 s); preto de 0,4 s; ladrão com `CARMEN01/02` de 14,8 s a 20,4 s (≈5,6 s, ≈60 px/s); preto de ≈5,6 s; policiais com `CARMEN03/04/05` de 26,0 s a 30,8 s (≈4,8 s, ≈79 px/s); preto de ≈0,8 s; cartaz da ACME de 31,6 s a 36,4 s (≈4,8 s); título em 36,8 s. Continua `[unk]`: as poses intermediárias dos ciclos (4 poses no ladrão, 5 nos policiais; só 2 e 3 estão nos BMPs), o tick exato (a amostra é de 0,4 s) e a resposta a tecla/clique durante a intro. O cartaz da ACME já usa as fachadas 2200–2500 do pack e as duas linhas do EXE em `narrow` (§3.1). A cintilação 2002–2005 foi medida em `probe30` (60 fps): começa ~6,7 s depois do logo (cycles 3000) e dura 3,5 s (duas rajadas de 7 passos de 1/6 s), uma vez por splash; o port a desenha nesse intervalo. |
| G12 | Tabela de nomes de local | **Fechado:** 12 nomes contíguos no EXE em `0x1A558` (Bank … Foreign Ministry), índices 1..12; `locations.json` no pack e `find_location(index)` no loader. Falta só achar o ponteiro explícito se existir. |
| G13 | Textos das telas 1990 | Confirmar no binário/strings os rótulos exatos (READY., Wait…, Suspect:, cabeçalhos do roster/Hall) e os templates das páginas de atribuição. **Roster/Hall fechados no item 22:** `Acme Detective Roster` `0x1B293`, `Name/Rank/Cases` `0x1B490/95/9A`, `Hall of Fame` `0x1B286` e `The Hall of Fame is empty.` `0x1B464`. **Epílogo/próximo caso fechados no item 15:** `outcome_strings.json` com os sete ramos e `One..Ten` (`0x1B894..0x1BD2E`) e a pergunta `0x1BCCD`. |
| G14 | Dados do caso e RNG 1990 (item 17) | **Fechado para a tabela de atributos:** 12x5 em `0x1BD9E`, lida em `0x12C88`, transposta exata da 1986; `attribute_thresholds.json` e a ponte `extend_program_1990` já a carregam. **Fechado para o RNG:** LCG de 32 bits (`0x343FD`/`0x269EC3`, estado `DS:0x3494/0x3496`, `FUN_1000_3FE9`), com `draw = (state >> 16) % (max+1)`; a semente é `INT 1A AH=0` lida em `0x1543C` e gravada direto em `0x3494/0x3496` (`0x10138`). **Fechado para os draws diretos do início:** cidade (`0x1181D`, `rng(0x36AA-1)`), tesouro (`0x11870`, `rng(itens-1)`) e suspeito (`0x11C14`, `rng(8)+1`). **Fechado para a pista:** categoria `rng(3)`, fonte `rng(n-1)` (suspeito/anterior; genérico sem draw), atributo `rng(4)` + até 5×`rng(255)` + frase `rng(n-1)`, variante do papel `rng(2)` depois. **Fechado para o resultado da investigação (item 27):** `FUN_1000_2edd` sorteia o esconderijo **depois** do resultado e repete `rng(2)+1` enquanto cair no local confirmado (`0x1312F..0x13141`); na cidade do suspeito consome `rng(2)` para arte/pose (`0x131A6`, a mesma variante) e `rng(2)` para o som (`0x131FB`); na cidade anterior, `rng(3)` para som (`0x13281`) e `rng(2)` para arte (`0x132A5`). **Fechado para o relógio:** `0x13AC6`, sem RNG; noite `<8`/`>=23` +9 h e timeout `dia>=6 && hora>=17`. **Fechado para o movimento:** `0xEA0E` repete `rng(vizinhos-1)` se cair na cidade anterior. **Implementado no caminho 1990:** LCG32 (`lcg32_1990.gd`), lista alfabética (dump `0x36AC`), grafo de `0xFBF6` (`TravelGraphScript.build_1990`, validado por **três** dumps: `GRAPH_1990_A/B/C`), ordem cidade→tesouro→suspeito, **ordem completa da pista** (categoria com retry, fonte, atributo e papel), movimento com redraw, pausa noturna `<8`/`>=23` e a **ordem do resultado da investigação** (esconderijo depois do resultado, repetindo o local; arte/som da transição expostos em `investigation_*`). A UI/fluxo aceita 1..3 pistas; com o pack, o único par sem interseção (Bamako×Montreal) rende 1 pista, e o caso de 2 é coberto por teste sintético. **`[unk]`:** a trava de 256 do retry (o original não tem contador), a trava do retry do esconderijo, e o filtro de layout de `FUN_0000_F31E` foi **decodificado e implementado** (item 32): `MapLabelLayout1990` reproduz os 15 retângulos dos três dumps e rejeita ~0,2% dos seeds de `INT 1A`; o loader do overlay `00E4` e o writer do `y1=310` seguem `[unk]`. Os draws do mandado são **250 draws (125 iterações) por COMPUTE**, iguais a `250` passos do LCG32 a partir do estado de entrada, medidos em três runs (cycles 3000/10000, PC speaker ligado/desligado). O núcleo consome esse valor (`WARRANT_WAIT_FRAMES_1990`); a regra é 2 draws por quadro da cue 217, e 125 é a referência do relógio de quadro do DOSBox (README §5.12). O 1986 continua no LCG16/ordem antiga. |
| G15 | Balão longo e corpo do suspeito (item 18) | **Fechado para a regra e para o corpo estático:** `FUN_1000_27da` (`0x127da`) quebra o texto em 100 px, conta `n` linhas e calcula o topo em `146 - (6 + 10n)` com a base fixa em `y=146`, desenhando todas as linhas sem rolar, cortar ou limitar; a captura `CARMEN09` é n=6 (`(202,80)`, texto em 84). O grupo 1400 é um único personagem em poses; `CARMEN12` e a captura viva de Singapore casam pixel a pixel com o 1407 (46×42) em `(184,122)` e não há tabela suspeito→corpo. As faixas 1401–1404/1405–1409/1410–1417 são a animação de fuga de `FUN_1000_2edd`. Resta `[unk]` a pose exata dos quadros intermediários da fuga (não é a tela estática). |

O roteiro de captura usado nesta análise está em
`build/1990/ui/probe3_flow.py` … `probe14_roster.py` (reuso de
`tools/capture_dosbox_1986.py` para Xvfb/XTEST/DOSBox). As capturas rodaram
sobre uma cópia do diretório `source` em `/tmp/opencode/carmen1990` para não
gravar saves no checkout. O ponto de partida determinístico é: boot 35–42 s,
clique/tecla no título, esperar o papel (~14 s), digitar o nome, `Return`,
`Return` (Yes), 16× `space` até a cidade; depois `Alt+A` (Acme), `Alt+G`,
`Alt+O`, `Alt+D`, e foco por setas + `Return`.

## 8. Ordem sugerida para o port

1. **Pack 1990 de UI**: exportar os grupos do `CARMEN.DAT` (§6.2), a tabela de
   nomes de local, o registro 0 (mapa) e as fontes. Sem isso o port só exibe
   os 21 BMPs estáticos; a UI viva (botões, overlays, computador, testemunha)
   não é desenhável. Manter tudo em `build/`/pacote gerado, sem publicar
   assets. — **Feito para os grupos de UI, o registro 0 (mapa), os nomes de
   local e as três fontes (`fonts.json`, G1).**
2. **Shell**: barra de menu, dropdowns, cursor e o framebuffer 320×200 com a
   barra fixa; título (2101) e splash/attract.
3. **Sign-on e atribuição**: reusar `game_flow` (`SIGN_ON`, `ASSIGNMENT`),
   desenhar 1001 + papel + Yes/No + páginas; teclado virtual do port.
4. **Cidade**: layout de painéis, ilustração/paleta da cidade, 4 botões,
   descrição, SEE/HIDE e o popup de investigar com testemunha/suspeito.
5. **Viagem e mandado**: tela de mapa com 1003 e marcadores; computador
   in-place 1001/1002 com o formulário de 5 atributos + COMPUTE. — **Feito no
   port (item 21);** falta apenas a captura do COMPUTE bem-sucedido (o
   resultado no papel é inferido do decompilado).
6. **Roster, Hall, dossiers e desfechos**: modais e páginas; completar as
   lacunas G2/G3/G4 antes de fechar a arte. — **Feito no port (item 22) com
   lacunas:** roster medido e modal, Hall com 3001/colunas/vazio, dropdown e
   card de dossiê medidos (G4 fechado para o card; `dossier_strings.json`) e
   desfecho com 1630 e próximo caso. **Item 15 fechou G3 para o timeout e para
   os textos/ordem dos sete ramos** (`outcome_strings.json` + `FUN_1000_17c8`);
   restam `[unk]` a manchete de perseguição, as figuras 1631/1632 e a
   geometria/tempo da perseguição; 1601–1629 e 2003/2005 estão classificados. O clique
   num item do dropdown de dossiês foi testado no item 16 e só fecha o menu,
   sem abrir o card (`probe39`/`probe40`).
7. **Saves**: `variant = "1990"` no `save_store` para não misturar com 1986;
   importar `GAME*.SA`/`ACME.DAT` só se for requisito. — **Feito:** o shell
   anexa `SaveStore(default_root(), "1990")`, carrega o perfil salvo e, quando
   o nome digitado tem um caso salvo, pergunta a retomada no papel (§3.3/G8,
   `probe43`): Yes restaura o caso e apaga o save, No apaga e segue o caso
   novo. A importação dos arquivos originais continua opcional.

## 9. Artefatos desta análise

- Capturas vivas: `build/1990/ui/probe*/` (splash, título, sign-on, atribuição,
  cidade, SEE, viagem, investigar, testemunha, computador, roster, menus).
  `build/1990/ui/probe15/` é a captura fina do boot (0,4 s) usada no §3.1.
- Recortes de layout: `build/1990/ui/crop_*.png`, `group*.png`, `sheet*.png`.
- Inventário de strings: `build/1990/ui/strings-1990.tsv` (825 strings;
  contém os rótulos de menu, atributos, avisos de mandado e páginas de
  desfecho).
- Fontes: `build/1990/fonts/sample.png` (amostra rasterizada) e
  `build/1990/fonts/verify_font.py` (comparação pixel a pixel); formato em
  `reference/1990/fonts.md`.
- Scripts de captura: `build/1990/ui/probe*_*.py` (não são ferramentas do
  repositório; ficam no diretório ignorado).

Tudo em `build/` é derivado, ignorado pelo git e não publicável.
