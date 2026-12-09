extends Control

## Shell jogável do Carmen Sandiego Enhanced 1990.
##
## Desenha a barra global, o título (recurso 2101), o sign-on no papel da arte
## 1001 e a atribuição nas mesmas telas, usando a lógica de estados do
## `game_flow.gd` (`TITLE`, `SIGN_ON`, `ASSIGNMENT`, `CITY`). A geometria vem de
## `reference/1990/ui-layout.md`; o texto vem das strings ASCII do EXE
## (`strings.json` do pack) e o cabeçalho/rank usam o `program.json` de 1986
## enquanto o pack 1990 ainda não tem dados de programa próprios.
##
## A cidade desenha SEE/HIDE, Investigate, viagem (1003) e computador in-place
## (1001/1002). O item 22 acrescentou os menus Acme (roster/Hall), o dropdown
## Dossiers com o card 1300, o desfecho/página do próximo caso (arte 1600) e o
## `SaveStore` com `variant = "1990"`. G2/G3/G4 seguem abertos onde falta
## captura e estão registrados no `BACKLOG.md`.
##
## O item 13 fechou G5: About Carmen (créditos do EXE, 5 páginas), New (a
## pergunta do próximo caso, 0x1BCCD), Save (o `SaveStore` 1990, equivalente ao
## primeiro slot livre `GAME%d.SAV` do original) e Quit (o original sai para o
## DOS; o app volta ao menu inicial). O texto do About/New vem de
## `about_strings.json`, não das strings 1986.
##
## O item 14 fechou G6: Options > Sound alterna o check (glifo 0x80 da fonte
## `body`) e a reprodução do áudio 1990 pelo `SoundBoard`; Joystick abre a caixa
## "Joystick improperly centered or not present." com o botão Ok. O texto vem
## de `options_strings.json`, e o estado não é persistido (probe35/probe37).
##
## O item 10 acrescentou o splash (recurso 2001) e a intro; o item 19 trocou
## os BMPs pelas poses reais do grupo 1600 e acrescentou o cartaz da ACME
## (grupo 2200–2500). A intro começa com `start_intro()` — chamada pelo
## `main_1990` — e não pelo `setup()`, para os testes e snapshots existentes
## continuarem abrindo no título. O tempo é medido em `probe15` (§3.1).
##
## O 1986 (`game_screen.gd`) continua intacto; esta cena é uma entrada separada
## até o hot swap. O teclado gráfico é uma cópia consciente do teclado de toque
## do 1986 (mesmas teclas, geometria 1990); a dívida está registrada no item 19
## do `BACKLOG.md`.

const ResourcePack1990Script = preload("res://src/assets/resource_pack_1990.gd")
const ResourcePackScript = preload("res://src/assets/resource_pack.gd")
const BitmapFont1990Script = preload("res://src/core/bitmap_font_1990.gd")
const FlowScript = preload("res://src/core/game_flow.gd")
const EngineScript = preload("res://src/core/case_engine.gd")
const SaveStoreScript = preload("res://src/core/save_store.gd")
const SoundBoardScript = preload("res://src/app/sound_board.gd")

const SCREEN_SIZE: Vector2i = Vector2i(320, 200)
const WHITE: Color = Color(0.988, 0.988, 0.988)
const BLACK: Color = Color(0.0, 0.0, 0.0)
const GREEN: Color = Color(0.15, 0.85, 0.25)
const TEXT: Color = Color(0.95, 0.95, 0.9)
const DIALOG_YELLOW: Color = Color(1.0, 1.0, 0.333)
const DIALOG_RED: Color = Color(0.667, 0.0, 0.0)
## Amarelo e azul das telas 1990 (255,255,85 e 0,0,170 nas capturas): rótulos
## do computador, cidades do mapa e barra de foco.
const UI_YELLOW: Color = Color(1.0, 1.0, 0.333)
const UI_BLUE: Color = Color(0.0, 0.0, 0.667)

## Os estados novos entram no fim para não mudar os valores que os testes e os
## snapshots já usam (`TITLE=0`, `SIGN_ON=1`, `ASSIGNMENT=2`, `CITY=3`).
enum State { TITLE, SIGN_ON, ASSIGNMENT, CITY, SPLASH, INTRO }

## Semente fixa da sessão 1990. O caso é sorteado pelo `GameFlow` com o mesmo
## LCG do 1986; a seed fixa mantém snapshots e testes determinísticos.
const SESSION_SEED: int = 1990

## Splash e intro (`ui-layout.md` §3.1), medidos em `probe15` a cada 0,4 s:
##
## * splash 2001 de 1,2 s a 14,0 s depois de a janela do DOSBox aparecer
##   (≈12,8 s; o instante exato de início/fim é `[unk]` dentro de ±0,4 s);
## * preto até 14,8 s;
## * ladrão andando de x≈-20 a x≈340 em 5,6 s, quadros 1617/1615/1613/1619 do
##   grupo 1600 alternando a cada ≈0,4 s (y=148, passo 24 px);
## * preto de 20,4 s a 26,0 s;
## * policiais andando de x≈-20 a x≈370 em 4,8 s, quadros
##   1611/1609/1607/1610/1608 (o trio de policiais, y=149, passo 32 px);
## * preto de ≈0,8 s;
## * cartaz da ACME (31,6 s–36,4 s): fachada 2201/2301/2401/2501 em `(30,32)`
##   com as duas linhas do EXE; o cartaz é escolhido pelo segundo do relógio.
##
## O splash é desenhado do recurso 2001 (245x142) em `(36,35)`. A intro usa os
## sprites do grupo 1600 (48x49), provados em `probe15` (item 19/G10), e não os
## BMPs CARMEN01–05: os BMPs são só poses amostradas do mesmo ciclo. O fundo
## preto do sprite casa com a tela preta da intro.
const SPLASH_RESOURCE_ID: int = 2001
const SPLASH_RECT: Rect2 = Rect2(36, 35, 245, 142)
## Cintilação do splash (item 30, `probe30/cap1b` a 60 fps): as fases
## 2002→2003→2004→2005→2004→2003→2002 piscam em (122,60) e (185,60), 1/6 s
## por passo, duas rajadas separadas por 7 passos; começa ~6,7 s depois do
## logo aparecer (cycles=3000).
const SPLASH_FLICKER_IDS: Array[int] = [2002, 2003, 2004, 2005, 2004, 2003, 2002]
const SPLASH_FLICKER_POSITIONS: Array[Vector2i] = [Vector2i(122, 60), Vector2i(185, 60)]
const SPLASH_FLICKER_STEP_SECONDS: float = 1.0 / 6.0
const SPLASH_FLICKER_START_SECONDS: float = 6.68
const SPLASH_FLICKER_TRACK_STEPS: int = 14
const INTRO_SPLASH_SECONDS: float = 12.8
const INTRO_SPLASH_BLACK_SECONDS: float = 0.4
const INTRO_THIEF_SECONDS: float = 5.6
const INTRO_GAP_SECONDS: float = 5.6
const INTRO_COPS_SECONDS: float = 4.8
## Preto de ≈0,8 s entre os policiais e o cartaz (probe15: 30,8–31,6 s).
const INTRO_COPS_GAP_SECONDS: float = 0.8
const INTRO_POSTER_SECONDS: float = 4.8
const INTRO_POSE_SECONDS: float = 0.4
## Tolerância de borda: o avanço por delta acumula erro de ponto flutuante e
## um total exatamente no limite (ex.: 13,8 s) deve entrar na fase seguinte.
const INTRO_EPSILON: float = 0.0001
## Centro do sprite de 48 px: o original desenha o quadro 1600 com o canto
## esquerdo em x≈-20 (ladrão) e x≈-6 (policiais) no início da fase e anda
## 60/80 px/s. `probe15`: ladrão 1617 em (4,148) a 15,2 s e 1615 em (28,148)
## a 15,6 s; policiais 1611 em (26,149) a 26,8 s e 1609 em (58,149) a 27,2 s.
const INTRO_THIEF_START_X: float = 4.0
const INTRO_THIEF_SPEED: float = 60.0
const INTRO_COPS_START_X: float = 18.0
const INTRO_COPS_SPEED: float = 80.0
const INTRO_SPRITE_WIDTH: int = 48
const INTRO_SPRITE_HEIGHT: int = 49
const INTRO_THIEF_TOP: int = 148
const INTRO_COPS_TOP: int = 149
## Quadros provados em `probe15/f*.png` (comparação pixel a pixel): o ladrão
## cicla quatro poses do grupo 1600 e o trio de policiais, cinco.
const INTRO_THIEF_FRAMES: Array[int] = [1617, 1615, 1613, 1619]
const INTRO_COPS_FRAMES: Array[int] = [1611, 1609, 1607, 1610, 1608]
## Cartaz da ACME (§3.1): o código em `FUN_1000_0998` (0x10998) lê a tabela
## `DS:0x1C1A` (arquivo 0x1B30A) com [2200,2300,2400,2500] e escolhe
## `(segundos % 12) / 3`; o recurso desenhado é o `+1` do grupo. A captura
## `probe2/c_t32` mostra 2201 em `(30,32)` (259x148), com as linhas `narrow`
## em y=18/185, centradas em x=159,5.
const INTRO_FACADE_FIRST_ID: int = 2201
const INTRO_FACADE_STEP: int = 100
const INTRO_FACADE_RECT: Rect2 = Rect2(30, 32, 259, 148)
## `measure_line` soma o passo do último glifo; o centro 160,5 faz a tinta cair
## em 68..250 (topo) e 72..247 (rodapé), como em `probe2/c_t32`.
const INTRO_POSTER_CENTER_X: float = 160.5
const INTRO_POSTER_TOP_Y: int = 18
const INTRO_POSTER_BOTTOM_Y: int = 185
const INTRO_PHASE_SPLASH: String = "splash"
const INTRO_PHASE_BLACK: String = "black"
const INTRO_PHASE_THIEF: String = "thief"
const INTRO_PHASE_COPS: String = "cops"
const INTRO_PHASE_POSTER: String = "poster"

## Geometria do sign-on/atribuição (`ui-layout.md` §3.3).
const HEADER_FRAME: Rect2 = Rect2(1, 12, 146, 30)
const HEADER_INNER: Rect2 = Rect2(4, 16, 138, 22)
const LEFT_FRAME: Rect2 = Rect2(1, 43, 146, 156)
const ART_RECT: Rect2 = Rect2(4, 46, 138, 149)
const RIGHT_FRAME: Rect2 = Rect2(149, 13, 170, 155)
const RIGHT_INNER: Rect2 = Rect2(152, 16, 162, 148)
const HEADER_CENTER_X: float = 73.0
## Papel medido nas capturas `probe4/05_wait.png` e `probe8/03_yesno.png`:
## branco externo em x=15..123, corpo útil x=23..122 e perfurações em x=18..19,
## x=22 e x=123. O texto começa em x=24 e a largura útil é 98 px (fonte
## `narrow`, a que casa com a largura escura da captura).
const PAPER_X: int = 15
const PAPER_W: int = 109
const PAPER_BOTTOM: int = 147
const PAPER_LAST_LINE_TOP: int = 138
const PAPER_TOP_MARGIN: int = 11
const PAPER_TOP_MIN: int = 47
const PAPER_MAX_LINES: int = 10
const PAPER_TEXT_X: int = 24
const PAPER_TEXT_WIDTH: int = 98
const PAPER_LINE_STEP: int = 10
const FOOTER_CENTER_X: float = 234.0
const FOOTER_LINE1_Y: int = 178
const FOOTER_LINE2_Y: int = 188
const DIALOG_YES_RECT: Rect2 = Rect2(150, 176, 80, 13)
const DIALOG_NO_RECT: Rect2 = Rect2(234, 176, 80, 13)
## Cores e sombra medidas nas capturas 1990 (`probe4/05_wait`,
## `probe27`/`probe29`): fundo amarelo `(255,255,85)`, acelerador vermelho
## `(170,0,0)` e sombra cinza `(85,85,85)` deslocada 2 px à direita/1 abaixo.
const DIALOG_SHADOW: Color = Color(0.333, 0.333, 0.333)

const BUTTONS: Array[String] = ["see", "depart", "query", "crime"]
const BUTTON_X: Array[int] = [148, 191, 234, 277]
const BUTTON_Y: int = 168
const BUTTON_W: int = 43
const BUTTON_H: int = 29
const BUTTON_LABELS: Array[String] = ["SEE", "DEPART", "", ""]
## Ícones dos quatro botões da cidade, do grupo 1000 (33x23 cada). As capturas
## `probe_outcome_burst2/t50_007` (HIDE) e `probe_item18_body5/06_result_03`
## (SEE) casam pixel a pixel em `(x+4,172)`: 1005=SEE, 1006=DEPART (com o
## avião), 1007=lupa "?", 1008=monitor CRIME. O 1004 é a variante HIDE do
## primeiro botão. O rótulo SEE/DEPART já faz parte do bitmap.
const BUTTON_ICON_SEE_ID: int = 1005
const BUTTON_ICON_HIDE_ID: int = 1004
const BUTTON_ICON_DEPART_ID: int = 1006
const BUTTON_ICON_QUERY_ID: int = 1007
const BUTTON_ICON_CRIME_ID: int = 1008
const BUTTON_ICON_IDS: Array[int] = [1005, 1006, 1007, 1008]
const BUTTON_ICON_OFFSET: Vector2 = Vector2(4, 4)
const BUTTON_ICON_SIZE: Vector2 = Vector2(33, 23)

## SEE/HIDE (`ui-layout.md` §3.5), medido em `probe9/03_see.png` (Paris, 3
## destinos) e conferido na lista de 4 destinos do BMP `CARMEN10`: a moldura
## branca de 2 px vai de `x=8` a `135`; o topo fica em `y=28` e a base em
## `y=33+11n`; o texto começa em `y=32`, passo 11, centrado em `x=72`.
const SEE_BOX_X: int = 8
const SEE_BOX_W: int = 128
const SEE_BOX_TOP: int = 28
const SEE_LINE_FIRST_TOP: int = 32
const SEE_LINE_STEP: int = 11
const SEE_CENTER_X: float = 72.0

## Investigar (`ui-layout.md` §3.6), medido em `probe9/03_query.png` e
## `probe12/05_return2.png`: popup modal com moldura branca de 2 px em
## `(69,70)-(250,177)`, interior preto `(71,72)-(248,175)`; os três ícones do
## grupo 1200 ficam em `x=75/133/191`, com o do meio 8 px mais alto (topos
## `y=84/76/84`); as linhas de local começam em `y=140`, passo 11, centradas em
## `x=160`; a barra de foco branca cobre `(110,139)-(209,149)`.
const QUERY_FRAME: Rect2 = Rect2(69, 70, 182, 108)
const QUERY_INNER: Rect2 = Rect2(71, 72, 178, 104)
const QUERY_ICON_X: Array[int] = [75, 133, 191]
const QUERY_ICON_Y: Array[int] = [84, 76, 84]
const QUERY_ICON_W: int = 54
const QUERY_ICON_H: int = 32
const QUERY_LINE_FIRST_TOP: int = 140
const QUERY_LINE_STEP: int = 11
const QUERY_CENTER_X: float = 160.0
const QUERY_BAR: Rect2 = Rect2(110, 139, 100, 11)

## Testemunha/suspeito (`ui-layout.md` §3.7), medido em `CARMEN09.png`:
## retrato 34x54 em `(156,98)`, balão branco arredondado `(202,80)-(309,145)`,
## texto preto em `x=208`, primeira linha em `y=84`, passo 10 e quebra ~95 px;
## papel em `x=156`, topo `y=155` (fonte `small`, só maiúsculas). O corpo do
## suspeito (`CARMEN12.png`) fica com a base no rodapé do painel, centrado em
## `x=207`; o 1407 de 46x42 casa em `(184,122)`.
##
## Balão longo: `FUN_1000_27da` (0x127da) conta as linhas do texto quebrado,
## calcula o topo como `base - 6 - 10*n` e desenha todas as linhas; a base é
## fixa (o balão cresce para cima) e não há limite, rolagem nem corte no
## decompilado. A captura `CARMEN09` é o caso n=6 (`topo=80`, texto em `84`);
## a fórmula fecha com as âncoras medidas e é usada para qualquer n.
const WITNESS_PORTRAIT_X: int = 156
const WITNESS_PORTRAIT_Y: int = 98
const WITNESS_BALLOON: Rect2 = Rect2(202, 80, 108, 66)
## Base do balão (exclusiva) e cabeçalho fixo acima da primeira linha:
## `topo = 146 - (6 + 10*n)`. Para n=6 dá o retângulo medido
## `(202,80)-(309,145)`.
const WITNESS_BALLOON_BOTTOM: int = 146
const WITNESS_BALLOON_HEAD: int = 6
const WITNESS_TEXT_X: int = 208
const WITNESS_TEXT_FIRST_TOP: int = 84
const WITNESS_TEXT_STEP: int = 10
## `CARMEN09` usa a fonte `narrow` no balão: a linha "and blue flag on its"
## mede 95 px e a captura a mantém inteira, então a quebra é 96..100; o corpo
## do balão dá 100 px até a borda direita em x=309.
const WITNESS_TEXT_WIDTH: int = 100
const WITNESS_ROLE_X: int = 156
const WITNESS_ROLE_Y: int = 155
const CITY_PANEL_CENTER_X: float = 207.0
const CITY_PANEL_BOTTOM: int = 163
## O grupo 1400 é um único personagem em poses/quadros de animação, não um
## corpo por suspeito. A tela de suspeito vista (`CARMEN12` e a captura viva de
## Singapore) mostra sempre o 1407 (46x42) com a base em `y=163`; os outros
## quadros são da animação de fuga de `FUN_1000_2edd` (0x132cb/0x13369/0x13385:
## faixas 1401-1404, 1405-1409 e 1410-1417). A faixa é sorteada por
## `FUN_1000_3fe9(2)`, não pelo suspeito. Não há tabela suspeito->corpo.
const SUSPECT_BODY_ID: int = 1407

## Investigação (FUN_1000_2edd, `build/1990/report-28.md`): toda confirmação de
## local no popup roda uma transição no painel direito antes do resultado. O
## código (`0x12edd.c:99-134`) monta um Bresenham entre a posição do item
## escolhido e a janela do popup e desenha a arma do grupo 1500 em `local_28`
## passos (6 quando o item é o 2.º, senão 7) com duas poses alternadas. A
## captura `probe28_suspect` mostra a arma entrando pela borda esquerda do
## painel e saindo pela direita, com o centro vertical em y≈133; a escolha da
## arma é `rng(2)` no original (`0x12edd.c:159`), mas o port não consome RNG no
## desenho e deriva a faixa do caso (decisão do port registrada no relatório).
const INVESTIGATE_WEAPON_SETS: Array = [
	[1501, 1502, 1503, 1504],
	[1505, 1506, 1507, 1508],
	[1509],
]
const INVESTIGATE_WEAPON_Y_CENTER: int = 133
## O tick da animação é o PIT reprogramado para 60 Hz (item 33:
## `FUN_0000_6293(0x3c)`, divisor 19886, `int 8` em `0x636f`). O laço direto
## espera `DAT_2c9c = 0x14` = 20 ticks por passo.
const ANIMATION_TICK_SECONDS: float = 1.0 / 60.0
const INVESTIGATE_WEAPON_STEP_TICKS: int = 20
const INVESTIGATE_WEAPON_STEP_SECONDS: float = (
	float(INVESTIGATE_WEAPON_STEP_TICKS) * ANIMATION_TICK_SECONDS
)
const INVESTIGATE_WEAPON_END_INSET: int = 6
## Pausas do ramo cidade do suspeito: 30 ticks antes e depois do script.
const INVESTIGATE_SCRIPT_GAP_TICKS: int = 30
## Primeira visita à cidade anterior leva mais 180 ticks com o texto.
const INVESTIGATE_FIRST_VISIT_TICKS: int = 180
## Scripts de arma (`0x0000`/`0x0036`/`0x0094`), 60 Hz; cada par é
## `[id, ticks]`. A cópia de runtime de `0x17dd` corrige 3 bytes da imagem.
const WEAPON_SCRIPT_TICKS: Array[int] = [68, 86, 29]
const WEAPON_SCRIPT_SEQUENCES: Array = [
	[
		[1501, 6], [1502, 8], [1503, 8], [1504, 8], [1501, 8],
		[1502, 8], [1503, 8], [1504, 8], [1501, 6],
	],
	[
		[1505, 27], [1506, 6], [1507, 6], [1506, 6], [1505, 6],
		[1506, 6], [1505, 29],
	],
	[[1509, 29]],
]
## Velocidade horizontal dos scripts de arma, em px por tick.
const WEAPON_SCRIPT_VELOCITY: Array[float] = [3.0, 2.0, -6.0]
## Suspeito correndo da fuga (`0x12edd.c:202-228`): poses 1410-1417 do grupo
## 1400 (correndo com sacola), escolhidas por `rng(2)` no original. O port usa
## a sequência natural 1410..1417 e deriva a faixa da posição investigada.
const SUSPECT_RUN_FIRST_ID: int = 1410
const SUSPECT_RUN_LAST_ID: int = 1417
## Faixas de fuga escolhidas pelo `rng(2)` do original (`0x12edd.c:202-228`):
## 1401-1404 (busto), 1405-1409 (surpresa), 1410-1417 (correndo).
const SUSPECT_RUN_RANGES: Array[Vector2i] = [
	Vector2i(1401, 1404),
	Vector2i(1405, 1409),
	Vector2i(1410, 1417),
]
## Scripts de fuga (`0x01d7`/`0x0228`/`0x0258`), 60 Hz. A sequência de
## `1405-1409` é construída por `investigation_escape_sequence` (13 ciclos).
const ESCAPE_SCRIPT_TICKS: Array[int] = [280, 429, 315]

## Viagem (ui-layout §3.9), medido em `probe9/03_depart.png` (3 destinos) e
## confirmado no BMP `CARMEN10` (4 destinos). A caixa da lista tem moldura
## branca de 2 px em `x=8..135`, topo `y=28` e base `y=33+11n`; a barra de foco
## é branca em `(11,31+11i)-(132,41+11i)`, o texto (fonte `body`) começa em
## `y=32+11i`, centrado em `x=72`. O mapa é o recurso 1003 em
## `(10,85)-(309,191)` dentro da moldura `(8,83)-(311,193)`.
const TRAVEL_BOX_X: int = 8
const TRAVEL_BOX_W: int = 128
const TRAVEL_BOX_TOP: int = 28
const TRAVEL_BAR_X: int = 11
const TRAVEL_BAR_W: int = 122
const TRAVEL_FIRST_BAR_TOP: int = 31
const TRAVEL_LINE_STEP: int = 11
const TRAVEL_TEXT_FIRST_TOP: int = 32
const TRAVEL_CENTER_X: float = 72.0
const TRAVEL_MAP_FRAME: Rect2 = Rect2(8, 83, 304, 111)
const TRAVEL_MAP_IMAGE: Rect2 = Rect2(10, 85, 300, 107)
const TRAVEL_MAP_CENTER: Vector2 = Vector2(10, 85)
## Rótulo do mapa: marcador 4x4 em `(x-2,y-2)` do ponto e texto na fonte
## `small` em `(x+4,y-3)`; quando o texto passaria da borda direita, o original
## o desenha à esquerda do marcador (`x-3-largura`), como em Port Moresby.
const TRAVEL_MARKER_HALF: int = 2
const TRAVEL_LABEL_DX: int = 4
const TRAVEL_LABEL_DY: int = -3
const TRAVEL_LABEL_FLIP_GAP: int = 3
const TRAVEL_MAP_WIDTH: int = 300

## Computador de mandados (ui-layout §3.8), medido em `probe14/08_computer.png`
## (SEX focado) e `probe14/10_warrant.png` (HAIR focado com "brown"): arte 1001
## em `(4,46)`, 1002 em `(152,16)`, READY. em `(24,128)` na fonte `narrow`;
## formulário no monitor com rótulos em `x=174`, cap-top `24+11i` (SEX..VEHICLE),
## COMPUTE em `90` (a linha 6 fica vazia, como no decompilado), valor em
## `x=228`, tudo na fonte `body`. A barra de foco cobre `(170,23+11i)-(295,33+11i)`
## e, em COMPUTE, `(170,89)-(295,99)`.
const MONITOR_ART: Rect2 = Rect2(152, 16, 162, 148)
const WARRANT_LABEL_X: int = 174
const WARRANT_VALUE_X: int = 228
const WARRANT_FIRST_TOP: int = 24
const WARRANT_ROW_STEP: int = 11
const WARRANT_COMPUTE_TOP: int = 90
const WARRANT_BAR_X: int = 170
const WARRANT_BAR_W: int = 126
const WARRANT_BAR_FIRST_TOP: int = 23
const WARRANT_BAR_COMPUTE_TOP: int = 89
const READY_TEXT_X: int = 24
## Papel da impressora: branco de `x=16..129` na parte alta (`y=117..136`) e
## `x=23..122` na parte baixa, que já vem da arte 1001. Guias pretas contínuas
## em `x=22` e `x=123`; perfurações `x=18..19` e `x=126..127` em `y=paper_top+2`
## a cada 5 px (captura `probe14/08_computer`). A última linha fica em `y=128`;
## o papel cresce para cima como no sign-on quando o resultado ocupa mais
## linhas.
const PRINTER_PAPER_X: int = 16
const PRINTER_PAPER_W: int = 114
const PRINTER_PAPER_BOTTOM: int = 137
const PRINTER_LAST_LINE_TOP: int = 128
const PRINTER_LINE_STEP: int = 10
const PRINTER_MAX_LINES: int = 8

const MENU_LABELS: Array[String] = ["Game", "Options", "Acme", "Dossiers"]
const MENU_X: Array[int] = [5, 41, 91, 127]
const MENU_IDS: Array[String] = ["game", "options", "acme", "dossiers"]
## Os 10 vilões do dropdown `Dossiers`, na ordem da captura
## `probe14/06_menu_d` (que casa com `program.json.suspects`). O shell não
## desenha acelerador neles: no EXE as entradas não têm a marca `\t`/`/`.
const DOSSIER_NAMES: Array[String] = [
	"Carmen Sandiego",
	"Merey LaRoc",
	"Dazzle Annie",
	"Lady Agatha",
	"Len Bulk",
	"Scar Graynolt",
	"Nick Brunch",
	"Fast Eddie B",
	"Ihor Ihorovich",
	"Katherine Drib",
]
const MENU_ITEMS: Dictionary = {
	"game": ["About Carmen...", "New", "Save", "Quit"],
	"options": ["Sound", "Joystick"],
	"acme": ["Detective Roster", "Hall of Fame"],
	"dossiers": DOSSIER_NAMES,
}
## Dropdowns medidos nas capturas: moldura preta de 1 px; o interior branco é
## deslocado 1 px. Item de 11 px, texto com o topo do glifo 1 px abaixo do topo
## da linha; o item focado inverte (fundo preto, texto branco, acelerador ciano)
## e o não focado tem acelerador vermelho sublinhado. Game/Options usam o mesmo
## desenho; a largura foi corrigida pelas capturas `probe14/06_menu_{g,o}`.
const MENU_RECTS: Dictionary = {
	"game": Rect2(4, 11, 119, 46),
	"options": Rect2(40, 11, 64, 24),
	"acme": Rect2(90, 11, 115, 24),
	"dossiers": Rect2(126, 11, 113, 112),
}
const MENU_ITEM_STEP: int = 11
const MENU_TEXT_INSET: int = 10
## A barra e o interior dos dropdowns são brancos puros na captura
## (`probe35/01_title_options`), não o `WHITE` 252 das molduras de painel.
const MENU_SURFACE: Color = Color(1.0, 1.0, 1.0)

## Options (G6), medido em `probe35`/`probe36`/`probe37`. O item Sound mostra
## o glifo 0x80 da fonte `body` (o mesmo `✓` embutido na string do EXE) quando
## ligado; o Joystick abre uma caixa de mensagem fixa em todas as telas,
## `(79,49)-(240,95)`, com duas linhas em `x=84` (topos 54/64) e o botão Ok
## `(180,78)-(235,90)` (sombra cinza 2 px à direita/1 abaixo, como o Yes/No).
## O texto e o rótulo "Ok" vêm do EXE (`options_strings.json`).
const CHECK_GLYPH: int = 0x80
const OPTIONS_MENU_ID: String = "options"
const OPTIONS_SOUND_FALLBACK: String = "Sound"
const OPTIONS_JOYSTICK_FALLBACK: String = "Joystick"
const OPTIONS_LABEL_FALLBACK: String = "Options"
const JOYSTICK_ERROR_FALLBACK: String = (
	"Joystick improperly centered or not present."
)
const JOYSTICK_OK_FALLBACK: String = "Ok"
const JOYSTICK_DIALOG_FRAME: Rect2 = Rect2(79, 49, 162, 47)
const JOYSTICK_DIALOG_PANEL: Rect2 = Rect2(80, 50, 160, 45)
## O interior da caixa é branco puro `(255,255,255)`, não o `WHITE` 252 das
## molduras de painel (`probe35/14_sign_on_joystick_0`).
const JOYSTICK_PANEL_COLOR: Color = Color(1.0, 1.0, 1.0)
const JOYSTICK_TEXT_X: int = 84
const JOYSTICK_TEXT_FIRST_TOP: int = 54
const JOYSTICK_TEXT_STEP: int = 10
const JOYSTICK_TEXT_WIDTH: int = 156
const JOYSTICK_OK_RECT: Rect2 = Rect2(180, 78, 56, 13)

## About Carmen... (G5), medido em `probe27/02_about_*` e `probe34`: caixa
## branca modal com moldura preta de 1 px `(59,39)-(260,94)`; interior
## `(60,40)-(259,93)`. As três primeiras linhas usam a fonte `narrow` (7 px,
## passo 10) em `x=64`, topos `44/54/64`; a linha vermelha `(255,85,85)` fica
## em `y=74`, de `x=64` a `x=256`. Os créditos usam a fonte `small` (5 px,
## passo 6): rótulo alinhado à direita em `x=156`, valor em `x=164`, primeiro
## topo `78`. As cinco páginas se alternam a cada ≈2,5 s e fecham com
## Return/Esc (o original volta à tela anterior sem mudar o jogo).
const ABOUT_FRAME: Rect2 = Rect2(59, 39, 202, 56)
const ABOUT_PANEL: Rect2 = Rect2(60, 40, 200, 54)
const ABOUT_TEXT_X: int = 64
const ABOUT_TITLE_TOPS: Array[int] = [44, 54, 64]
const ABOUT_SEPARATOR: Rect2 = Rect2(64, 74, 193, 1)
const ABOUT_SEPARATOR_COLOR: Color = Color(1.0, 0.333, 0.333)
const ABOUT_CREDIT_FIRST_TOP: int = 78
const ABOUT_CREDIT_STEP: int = 6
const ABOUT_LABEL_RIGHT_X: int = 156
const ABOUT_VALUE_X: int = 164
const ABOUT_PAGE_SECONDS: float = 2.5
const ABOUT_PAGE_COUNT: int = 5
const ABOUT_LABEL_KEYS: Array[String] = [
	"about_design_label",
	"about_programming_label",
	"about_graphic_artists_label",
	"about_music_sound_label",
	"about_product_manager_label",
]
const ABOUT_NAME_KEYS: Array[String] = [
	"about_design_names",
	"about_programming_names",
	"about_graphic_artists_names",
	"about_music_sound_names",
	"about_product_manager_names",
]
## O prompt do próximo caso quebra antes de "next" na captura
## (`probe29/no_02_prompt`: "Ready for your" / "next case, test?"); a fonte
## `narrow` mede 96 px em "Ready for your next", então a largura usada é 96.
const NEXT_CASE_TEXT_WIDTH: int = 96

## Roster (ui-layout.md §3.10), medido em `probe14/05_hall.png` (o arquivo tem
## o roster, apesar do nome): moldura preta de 1 px `(9,27)-(310,184)`, interior
## branco `(10,28)-(309,183)`, barra de título azul `(11,29)-(308,37)`, colunas
## em `y=42`, lista com o primeiro topo em `y=53` e passo 11, barra de seleção
## preta `(14,51)-(289,62)`. A scrollbar ocupa `x=290..304`: trilho cinza
## `y=59..154` e polegar branco de 6 px cujo topo acompanha o índice
## selecionado de 59 a 148 (`probe39`/`probe40`; o polegar não é fixo). Os
## botões têm moldura preta 1 px em `(110,167)-(205,179)` e
## `(210,167)-(305,179)`, fundo amarelo; o rótulo é preto e o nome da tecla
## ("CTRL-D"/"ESC") é amarelo com contorno preto.
const ROSTER_FRAME: Rect2 = Rect2(9, 27, 302, 158)
const ROSTER_INNER: Rect2 = Rect2(10, 28, 300, 156)
const ROSTER_TITLE_BAR: Rect2 = Rect2(11, 29, 298, 9)
const ROSTER_TITLE_CENTER_X: float = 159.5
const ROSTER_TITLE_TOP: int = 29
const ROSTER_SEPARATOR_Y: int = 39
const ROSTER_HEADER_TOP: int = 42
const ROSTER_NAME_CENTER_X: float = 87.0
const ROSTER_RANK_CENTER_X: float = 204.0
const ROSTER_CASES_CENTER_X: float = 270.0
const ROSTER_LIST_FIRST_TOP: int = 53
const ROSTER_ROW_STEP: int = 11
const ROSTER_MAX_ROWS: int = 10
const ROSTER_SELECTION: Rect2 = Rect2(14, 51, 276, 12)
const ROSTER_NAME_X: int = 14
const ROSTER_RANK_RIGHT_X: int = 219
const ROSTER_CASES_RIGHT_X: int = 272
const ROSTER_SCROLL_TROUGH: Rect2 = Rect2(290, 59, 15, 96)
const ROSTER_SCROLL_THUMB_HEIGHT: int = 6
const ROSTER_SCROLL_THUMB_TOP: int = 59
const ROSTER_SCROLL_THUMB_SLIDE: int = 90
const ROSTER_SCROLL_THUMB_MAX_TOP: int = 148
const ROSTER_DELETE_RECT: Rect2 = Rect2(110, 167, 96, 13)
const ROSTER_CANCEL_RECT: Rect2 = Rect2(210, 167, 96, 13)
const ROSTER_DELETE_LABEL: String = "Delete"
const ROSTER_DELETE_KEY: String = "CTRL-D"
const ROSTER_CANCEL_LABEL: String = "Cancel"
const ROSTER_CANCEL_KEY: String = "ESC"
## Gap entre o rótulo e o nome da tecla nos botões dos modais (roster/Hall).
const MODAL_BUTTON_KEY_GAP: int = 3

## Hall (`ui-layout.md` §3.11), medido em `probe16/04_hall.png`. O modal
## visível é 250x150: o recurso 3001 (258x150) é desenhado em `(35,30)` com as
## 8 colunas da direita cortadas pelo original (a coluna direita aparece
## truncada). O título fica numa barra azul com moldura branca e plaqueta
## branca acima do recurso; o botão Cancel ocupa o canto inferior direito.
const HALL_FRAME: Rect2 = Rect2(35, 30, 250, 150)
const HALL_SOURCE_SIZE: Vector2 = Vector2(250, 150)
const HALL_TITLE_BORDER: Rect2 = Rect2(35, 18, 250, 11)
const HALL_TITLE_BAR: Rect2 = Rect2(36, 19, 248, 9)
const HALL_TITLE_TOP: int = 19
const HALL_TITLE_CENTER_X: float = 160.0
const HALL_TITLE_PLAQUE_PAD: int = 2
const HALL_SEPARATOR: Rect2 = Rect2(35, 29, 250, 1)
## Nomes em duas colunas com o topo da caixa em `y=76` e passo 6 (fonte
## `small`, 5 px). A coluna é `index % 2`; a linha é `index / 2`.
const HALL_LEFT_CENTER_X: int = 114
const HALL_RIGHT_CENTER_X: int = 214
const HALL_ROW_FIRST_TOP: int = 76
const HALL_ROW_STEP: int = 6
## `[unk]`: sem captura do Hall vazio; a string do EXE é `0x1B464`.
## Hall vazio (item 30, `probe30b/08_hall_empty`): "THE HALL OF FAME IS EMPTY."
## em `small` amarelo, tinta y=102..106, caixa x=97..221 (centro 159).
const HALL_EMPTY_CENTER_X: float = 159.5
const HALL_EMPTY_TOP: int = 102
const HALL_CANCEL_RECT: Rect2 = Rect2(185, 163, 96, 13)
const HALL_CANCEL_LABEL: String = "Cancel"
const HALL_CANCEL_KEY: String = "ESC"

## Dossiê (`ui-layout.md` §3.12), medido em `probe19/01_card` e
## `probe20/01_card` (Carmen, Merey, Dazzle, Lady, Len, Scar, Nick, Fast
## Eddie, Ihor e Katherine). O card é modal sobre a cidade: painel branco
## `(21,48)-(294,186)`, borda preta de 1 px `(20,47)-(295,187)` e uma borda
## clara/escura de 1 px em cada lado direito e inferior (`x=296/297/298` e
## `y=188/189/190`). O título fica numa aba `(166,36)-(275,47)` com o nome
## curto em caixa alta na fonte `small`, centrado em `x=221`, topo `y=41`.
## O retrato 1301..1310 (64x76) fica em `(31,58)`, com passe-partout branco de
## 2 px `(29,56)-(96,135)`, moldura preta `(28,55)-(97,136)` e sombra preta
## deslocada 2 px à direita/1 px abaixo.
const DOSSIER_FRAME: Rect2 = Rect2(20, 47, 279, 144)
const DOSSIER_PANEL: Rect2 = Rect2(21, 48, 274, 139)
const DOSSIER_TITLE_TAB: Rect2 = Rect2(166, 36, 110, 12)
const DOSSIER_TITLE_INNER: Rect2 = Rect2(167, 37, 108, 11)
const DOSSIER_TITLE_CENTER_X: int = 221
const DOSSIER_TITLE_TOP: int = 41
const DOSSIER_PORTRAIT_FRAME: Rect2 = Rect2(28, 55, 70, 82)
const DOSSIER_PORTRAIT_MATTE: Rect2 = Rect2(29, 56, 68, 80)
const DOSSIER_PORTRAIT_SHADOW: Rect2 = Rect2(30, 57, 70, 81)
const DOSSIER_PORTRAIT: Rect2 = Rect2(31, 58, 64, 76)
const DOSSIER_PORTRAIT_FIRST_ID: int = 1301
## Campos do card: os seis primeiros usam a coluna `x=107` (à direita do
## retrato); Feature e Other começam em `x=31` e usam a largura toda. O topo
## da caixa do rótulo (fonte `body`) e o passo de 10 px dentro do bloco foram
## medidos; os topos são fixos mesmo quando o valor quebra em duas linhas. Os
## valores usam a fonte `narrow` e quebram antes de `x=294` (oito colunas do
## `body`/`narrow` foram conferidas contra os 10 cards).
const DOSSIER_RIGHT_COLUMN_X: int = 107
const DOSSIER_FULL_COLUMN_X: int = 31
const DOSSIER_FULL_FIRST_FIELD: int = 6
const DOSSIER_LABELS: Array[String] = [
	"Name",
	"Sex",
	"Occupation",
	"Hobby",
	"Hair Color",
	"Auto",
	"Feature",
	"Other",
]
## Chaves de `dossier_strings.json`, na ordem dos oito rótulos do EXE.
const DOSSIER_RECORD_KEYS: Array[String] = [
	"name",
	"sex",
	"occupation",
	"hobby",
	"hair_color",
	"auto",
	"feature",
	"other",
]
const DOSSIER_FIELD_TOPS: Array[int] = [58, 70, 82, 106, 118, 130, 142, 166]
const DOSSIER_LINE_STEP: int = 10
const DOSSIER_WRAP_RIGHT: int = 294

## Desfecho 1990 (`ui-layout.md` §3.13, G3 fechado pelo burst do timeout):
## a tela é a do sign-on com o cabeçalho da cidade, o papel à esquerda, a jaula
## 1630 centrada no painel direito (`(172,30)`, 124x121) e o texto impresso no
## papel. O `outcome_strings.json` traz os textos do EXE; o 1990 imprime os
## blocos sozinho (pausas de 2 s/1 s) e a pergunta do próximo caso entra no
## mesmo papel, com o Yes/No medido no item 13.
const OUTCOME_JAIL_RECT: Rect2 = Rect2(172, 30, 124, 121)
## Preso na jaula (item 29, capturas `probe29/10_outcome_129` e `185`):
## 1631 = sem algemas (pré-papel), 1632 = algemado (tela final do epílogo),
## ambos 45x67 centrados na janela gradeada da 1630. O timeout não desenha
## nenhum dos dois (a jaula fica vazia).
const OUTCOME_INMATE_RECT: Rect2 = Rect2(211, 60, 45, 67)
const OUTCOME_PAPER_BOTTOM: int = 147
const OUTCOME_PAPER_MIN_TOP: int = 47
const OUTCOME_PAPER_MAX_LINES: int = 9
const OUTCOME_PAPER_MARGIN: int = 11
const OUTCOME_TEXT_WIDTH: int = 92
const OUTCOME_CHAR_SECONDS: float = 0.02
const OUTCOME_PROMPT_DELAY: float = 2.0
## Manchete "There goes the suspect!" (item 29, `probe29/10_outcome_035`):
## branca, fonte `body`, duas linhas centralizadas no painel direito em x=232,5,
## topos 129/139, ~4 s antes de o papel começar a imprimir.
const OUTCOME_HEADLINE_CENTER_X: float = 232.5
const OUTCOME_HEADLINE_TOPS: Array[int] = [129, 139]
const OUTCOME_HEADLINE_SECONDS: float = 4.0
## Fallback conservador quando o pack não traz `outcome_strings.json` (o
## `GameScreen1990` só o usa se o fluxo não estiver no estilo 1990).
const OUTCOME_ART: Rect2 = Rect2(8, 16, 124, 121)
const OUTCOME_TEXT_X: int = 140
const OUTCOME_TEXT_TOP: int = 20
const OUTCOME_FALLBACK_TEXT_WIDTH: int = 172
const OUTCOME_NEXT_TEXT_X: int = 16
const OUTCOME_NEXT_TEXT_WIDTH: int = 288
const OUTCOME_FOOTER_TOP: int = 178

## Teclado gráfico de toque: mesmas linhas do 1986, com a geometria do rodapé
## 1990 (a primeira linha começa em y=148, logo abaixo da linha de entrada).
const TOUCH_ROWS: Array = [
	"ABCDEFGHIJ",
	"KLMNOPQRST",
	"UVWXYZ",
]

var state: int = State.TITLE
var menu_open: String = ""
## Foco do dropdown (índice do item). Separado do foco dos 4 botões da cidade
## (`focus_index`), que começa em `?` (índice 2), provado em `probe40/c00`.
var menu_index: int = -1
## Roster 1990 (G7): linha selecionada (0-based, na lista inteira) e primeira
## linha visível. O original abre com a linha 0 e rola a lista quando a seleção
## passa da décima (`probe39/r05_pagedown`, `probe41/11_down_20`).
var _roster_index: int = 0
var _roster_offset: int = 0
## Options > Sound: o estado provado é o check do menu (ligado por padrão em
## cada lançamento; não há persistência em `ACME.DAT`/`DESKTOPD.CFG`, provado
## por `probe35`/`probe37`). O `SoundBoard` 1990 é o dono da reprodução; o
## shell só sincroniza o flag. `joystick_dialog` é a caixa modal de mensagem
## aberta por Options > Joystick (`probe35`).
var sound: SoundBoardScript = null
var sound_enabled: bool = true
var joystick_dialog: bool = false
## Diálogo modal aberto pelo menu Game: `""`, `about`. O New usa o próprio
## `flow.screen == NEXT_CASE` (mesma tela do fim do caso). O Save é silencioso,
## como no original, e o Quit pede a volta ao menu inicial.
var menu_dialog: String = ""
var _about_page: int = 0
var _about_elapsed: float = 0.0
var quit_requested: bool = false
var focus_index: int = 2
var last_action: StringName = &""
var city_id: int = 100
var flow: FlowScript = null
var saves: SaveStoreScript = null
var sign_on_dialog: String = ""
## Cidades da sessão no formato do `GameFlow`; `restore_saved_case` precisa da
## mesma lista usada no `start` para retomar o caso salvo (item 20).
var _flow_cities: Array = []

## Estado da tela da cidade. `_city_panel` é o conteúdo do painel direito
## (`""` = descrição, `witness`, `suspect`); `_map_result_kind` guarda o
## `kind` devolvido por `flow.map_confirm()` para o desenho da testemunha ou do
## suspeito. O desfecho usa o `flow.screen` (`OUTCOME`/`NEXT_CASE`).
var _city_panel: String = ""
var _map_result_kind: String = ""
## Transição de investigação (FUN_1000_2edd): só apresentação. O estado do caso
## e o `GameFlow` não mudam; a animação cobre o painel direito e termina no
## resultado já calculado. `_chase_after_outcome` segura a tela do desfecho
## (papel + 1630) até a arma terminar, como no original.
var _chase_active: bool = false
var _chase_elapsed: float = 0.0
var _chase_kind: String = ""
var _chase_location_index: int = 0
var _chase_weapon_set: int = 0
var _chase_steps: int = 7
var _chase_after_outcome: bool = false
var _chase_run_frames: bool = false
var _chase_run_city: int = -1
var _chase_run_variant: int = 2
var _chase_first_visit: bool = false
var _chase_textures: Dictionary = {}
## Dossiê aberto pelo dropdown: o `GameFlow` é o dono dos nomes/atributos; o
## shell guarda só o índice selecionado. `_dossier_open` sobrevive ao menu.
var _dossier_open: bool = false
var _dossier_index: int = 0

var _pack: ResourcePack1990Script = null
var _title_texture: Texture2D = null
var _city_texture: Texture2D = null
var _desk_texture: Texture2D = null
var _monitor_texture: Texture2D = null
var _map_texture: Texture2D = null
var _hall_texture: Texture2D = null
var _jail_texture: Texture2D = null
var _inmate_free_texture: Texture2D = null
var _inmate_cuffed_texture: Texture2D = null
## Ícones 1004–1008 do grupo 1000, carregados por id (o índice do botão escolhe
## SEE ou HIDE na hora do desenho).
var _button_textures: Dictionary = {}
## Estado da impressão contínua do epílogo 1990: bloco atual, caracteres já
## revelados e a pausa restante (as pausas vêm dos blocos do `GameFlow`).
var _outcome_block_index: int = 0
var _outcome_char_index: int = 0
var _outcome_wait: float = 0.0
var _outcome_printing: bool = false
var _outcome_transcript: String = ""
## Manchete do desfecho no painel direito (item 29): tempo restante antes de o
## papel começar a imprimir.
var _outcome_headline_remaining: float = 0.0
var _outcome_headline_active: bool = false
var _computer_strings: Dictionary = {}
var _city_name: String = ""
var _city_description: String = ""
var _font: Font = null
var _body_font: BitmapFont1990Script = null
var _small_font: BitmapFont1990Script = null
var _narrow_font: BitmapFont1990Script = null
var _strings: Dictionary = {}
var _about_strings: Dictionary = {}
var _options_strings: Dictionary = {}
var _resume_strings: Dictionary = {}
var _paper_lines: Array = []
var _assignment_appended: int = 0
var _touch_mode: bool = false

## Splash/intro: `_intro_elapsed` conta do início do splash; as fases são
## derivadas dele a cada quadro para o avanço por teste (`advance_intro`) e o
## `_process` usarem o mesmo cálculo determinístico.
var _splash_texture: Texture2D = null
var _flicker_textures: Dictionary = {}
var _intro_textures: Dictionary = {}
var _intro_elapsed: float = 0.0
var _intro_phase: String = ""
## Id do quadro do grupo 1600 desenhado na fase de caminhada (0 = nenhum).
var _intro_frame_id: int = 0
var _intro_phase_time: float = 0.0
## Fachada do cartaz da ACME: recurso 2201/2301/2401/2501 escolhido no início.
var _intro_facade_id: int = INTRO_FACADE_FIRST_ID
var _intro_facade_texture: Texture2D = null


## `load_profile` separa o app do runner: o app carrega roster/Hall persistidos
## do variant 1990; os testes de UI passam `false` e mantêm o caso determinístico.
func setup(pack: ResourcePack1990Script, load_profile: bool = true) -> bool:
	_pack = pack
	menu_open = ""
	menu_index = -1
	menu_dialog = ""
	_about_page = 0
	_about_elapsed = 0.0
	quit_requested = false
	focus_index = 2
	_roster_index = 0
	_roster_offset = 0
	last_action = &""
	sign_on_dialog = ""
	_touch_mode = false
	_dossier_open = false
	_dossier_index = 0
	_resume_strings = {}
	_chase_active = false
	_chase_elapsed = 0.0
	_chase_kind = ""
	_chase_after_outcome = false
	_chase_run_frames = false
	_chase_run_city = -1
	_chase_run_variant = 2
	_chase_first_visit = false
	_chase_textures = {}
	# O original começa cada lançamento com o som ligado (check presente em
	# `probe35/01_title_options`); o estado não vai para disco (probe37).
	sound_enabled = true
	joystick_dialog = false
	_splash_texture = null
	_intro_textures = {}
	_intro_elapsed = 0.0
	_intro_phase = ""
	_intro_frame_id = 0
	_intro_phase_time = 0.0
	_intro_facade_id = INTRO_FACADE_FIRST_ID
	_intro_facade_texture = null
	_font = ThemeDB.fallback_font
	if pack.has_fonts():
		_body_font = _load_font(pack, "body")
		_small_font = _load_font(pack, "small")
		_narrow_font = _load_font(pack, "narrow")
	_title_texture = pack.load_resource_texture(2101)
	_desk_texture = pack.load_resource_texture(1001)
	_monitor_texture = pack.load_resource_texture(1002)
	_map_texture = pack.load_resource_texture(1003)
	_hall_texture = pack.load_resource_texture(3001)
	_jail_texture = pack.load_resource_texture(1630)
	_inmate_free_texture = pack.load_resource_texture(1631)
	_inmate_cuffed_texture = pack.load_resource_texture(1632)
	_button_textures = {}
	for icon_id: int in [BUTTON_ICON_HIDE_ID] + BUTTON_ICON_IDS:
		var icon_texture: Texture2D = pack.load_resource_texture(icon_id)
		if icon_texture != null:
			_button_textures[icon_id] = icon_texture
	if pack.has_strings():
		_strings = pack.get_strings()
	if pack.has_about_strings():
		_about_strings = pack.get_about_strings()
	if pack.has_options_strings():
		_options_strings = pack.get_options_strings()
	if pack.has_resume_strings():
		_resume_strings = pack.get_resume_strings()
	if pack.has_computer_strings():
		_computer_strings = pack.get_computer_strings()
	if not _start_flow():
		push_warning("1990: program.json de 1986 ausente ou inválido; sem sign-on")
	else:
		_attach_saves(load_profile)
		_load_city(city_id)
	queue_redraw()
	return _title_texture != null


## Saves 1990: mesmo esquema do 1986, arquivos `carmen-1990-*` no mesmo root.
## O perfil salvo é roster + Hall; o caso é gravado/retomado pelos mesmos
## `_autosave_case`/`restore_saved_case` do fluxo.
func _attach_saves(load_profile: bool) -> void:
	if flow == null:
		return
	saves = SaveStoreScript.new(SaveStoreScript.default_root(), "1990")
	flow.attach_save_store(saves)
	if load_profile:
		flow.load_saved_profile()


func _load_font(pack: ResourcePack1990Script, name: String) -> BitmapFont1990Script:
	var data: Dictionary = pack.find_font(name)
	if data.is_empty():
		return null
	var font: BitmapFont1990Script = BitmapFont1990Script.new()
	font.load_font(data)
	font.build_atlas()
	return font


# -- fluxo -----------------------------------------------------------------

func _start_flow() -> bool:
	var source: Dictionary = _load_program_source()
	if source.is_empty():
		return false
	var program_data: Dictionary = _build_program_data(source)
	var cities: Array = []
	for city_value: Variant in _pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		var id: int = int(city.get("id", -1))
		if id < 0:
			continue
		cities.append({
			"stem": str(id),
			"name": str(city.get("name", str(id))),
			# O grafo 1990 usa o ponto do mapa para o filtro de rótulos
			# (`FUN_0000_F31E`); o 1986 ignora a chave extra.
			"map": city.get("map", {}),
		})
	flow = FlowScript.new()
	flow.configure(program_data)
	flow.set_case_data(build_city_case_data(_pack))
	_flow_cities = cities
	if not flow.start(SESSION_SEED, cities):
		flow = null
		return false
	state = flow.state
	_touch_mode = false
	sign_on_dialog = ""
	_city_panel = ""
	_map_result_kind = ""
	if flow.city_stem.is_valid_int():
		city_id = int(flow.city_stem)
	return true


## Monta o mapa de cidades no formato do `CaseEngine` 1986 a partir do pack
## 1990. Fica estático para o runner conferir as 30 cidades sem passar pela
## cena; o caminho 1986 (`game_screen.gd`) continua lendo os JSON `.CIT`.
static func build_city_case_data(pack: ResourcePack1990Script) -> Dictionary:
	var result: Dictionary = {}
	if pack == null:
		return result
	for city_value: Variant in pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		var id: int = int(city.get("id", -1))
		if id < 0:
			continue
		result[str(id)] = ResourcePack1990Script.case_city_data(city)
	return result


## O pack 1990 ainda não tem dados de programa próprios. Usa o `program.json`
## 1986 (ranks, suspeitos, nomes de dia, strings de suporte) e troca somente os
## textos do sign-on/atribuição pelas strings originais do EXE 1990.
func _load_program_source() -> Dictionary:
	var path: String = ResourcePackScript.DEFAULT_PACK_PATH.path_join(
		ResourcePackScript.PROGRAM_DATA_PATH
	)
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


func _build_program_data(source: Dictionary) -> Dictionary:
	var data: Dictionary = source.duplicate(true)
	var strings_value: Variant = data.get("strings", {})
	var strings: Dictionary = {}
	if typeof(strings_value) == TYPE_DICTIONARY:
		strings = (strings_value as Dictionary).duplicate(true)
	var overrides: Dictionary = _flow_string_overrides()
	for key_value: Variant in overrides.keys():
		var key: String = str(key_value)
		strings[key] = str(overrides.get(key, ""))
	data["strings"] = strings
	return extend_program_1990(
		data,
		_pack.get_locations(),
		_pack.get_clue_strings(),
		_pack.get_computer_strings(),
		_pack.get_outcome_strings(),
		_pack.get_rank_thresholds(),
		_pack.get_attribute_thresholds()
	)


## Ponte 1990 (itens 20/22) sobre os dados de programa 1986: os nomes de local
## vêm do pack, as três formas de pronome do 1986 ganham a 4.ª (objeto, `@3`)
## e as tabelas da testemunha (papéis, prefixos, respostas genéricas, fala da
## cidade do suspeito e atributos) vêm do `clue_strings.json` 1990. O arquivo
## `data/program.json` de 1986 não é tocado e o caminho 1986 não chama esta
## função.
##
## `attribute_thresholds` (item 17): a tabela 1990 foi extraída do EXE em
## `0x1BD9E` (12 categorias x 5 atributos, lida por `FUN_1000_2B42` em
## `0x12C88` como `byte[DS:0x26A9 + 5*categoria + atributo]`). Ela é a
## transposta exata da tabela 1986, então o motor continua recebendo o layout
## attribute-major de 5x12 sem mudança de regra; a igualdade está provada em
## `reference/1990/README.md` §5.10. Um pack antigo sem o arquivo cai na
## tabela 1986, que é numericamente a mesma.
static func extend_program_1990(
	data: Dictionary,
	locations: Array,
	clue_strings: Dictionary = {},
	computer_strings: Dictionary = {},
	outcome_strings: Dictionary = {},
	rank_thresholds: Array = [],
	attribute_thresholds: Array = []
) -> Dictionary:
	if not computer_strings.is_empty():
		_apply_computer_strings(data, computer_strings)
	if not outcome_strings.is_empty():
		_apply_outcome_strings(data, outcome_strings)
	if not rank_thresholds.is_empty():
		var levels: Array = _rank_levels_from_thresholds(rank_thresholds)
		if not levels.is_empty():
			data["rank_levels"] = levels
	var clue_tables_value: Variant = data.get("clue_tables", {})
	if typeof(clue_tables_value) != TYPE_DICTIONARY:
		return data
	var clue_tables: Dictionary = (clue_tables_value as Dictionary).duplicate(true)
	clue_tables["locations"] = locations.duplicate()
	clue_tables["pronouns"] = {
		"male": ["He", "he", "his", "him"],
		"female": ["She", "she", "her", "her"],
	}
	if not clue_strings.is_empty():
		for key: String in [
			"roles",
			"at_previous_city",
			"at_suspect_city",
			"generic",
			"attribute_phrases",
		]:
			if clue_strings.has(key):
				clue_tables[key] = _convert_clue_value(clue_strings.get(key))
		data["clue_style"] = "1990"
	# A tabela 1990 é 12x5 (categoria x atributo); o motor espera 5x12
	# (atributo x categoria). A transposição só entra quando o pack traz a
	# tabela extraída e o formato confere; senão o programa 1986 fica como
	# está, e os valores são os mesmos de qualquer forma.
	var attribute_major: Array = _attribute_thresholds_1990(attribute_thresholds)
	if not attribute_major.is_empty():
		clue_tables["attribute_thresholds"] = attribute_major
	data["case_style"] = "1990"
	data["clue_tables"] = clue_tables
	return data


## Converte a tabela 1990 (12 linhas de categoria x 5 atributos) no layout do
## motor (5 atributos x 12 categorias). Valores fora de 0..64 ou não múltiplos
## de 8 são recusados, como a tabela provada; qualquer formato inesperado
## devolve `[]` e o chamador mantém a tabela 1986.
static func _attribute_thresholds_1990(rows: Array) -> Array:
	if rows.size() != 12:
		return []
	var transposed: Array = []
	for attribute: int in range(5):
		var column: Array = []
		for category: int in range(12):
			var row_value: Variant = rows[category]
			if typeof(row_value) != TYPE_ARRAY:
				return []
			var row: Array = row_value as Array
			if row.size() != 5:
				return []
			var value: int = int(row[attribute])
			if value < 0 or value > 64 or value % 8 != 0:
				return []
			column.append(value)
		transposed.append(column)
	return transposed


## Rótulos e mensagens do computador de mandados 1990 no formato que o
## `GameFlow` consome. O 1986 mantém AUTO e as mensagens próprias; este caminho
## só roda quando o pack 1990 traz `computer_strings.json`. As três mensagens
## são montadas com os separadores que o fluxo acrescenta, para o papel da
## impressora receber os parágrafos do original:
## resultado 1 = eliminação + "No warrant has been issued."; 2 = o modelo com
## o nome duas vezes; 3 = "Wait..." + "Suspects:" + nomes.
static func _apply_computer_strings(data: Dictionary, strings: Dictionary) -> void:
	var labels: Array = []
	for key: String in ["sex", "hobby", "hair", "feature", "vehicle"]:
		var label: String = str(strings.get(key, "")).strip_edges()
		if not label.is_empty():
			labels.append(label)
	if labels.size() == 5:
		data["warrant_labels"] = labels
	# As mensagens vivem em `data.strings`, que é o dicionário que o
	# `GameFlow._string()` lê no `configure`; o resto do programa 1986 fica
	# intacto.
	var target_value: Variant = data.get("strings", {})
	var target: Dictionary = {}
	if typeof(target_value) == TYPE_DICTIONARY:
		target = (target_value as Dictionary).duplicate(true)
	var eliminated: String = str(strings.get("eliminated", "")).strip_edges()
	var no_warrant: String = str(strings.get("no_warrant", "")).strip_edges()
	if not eliminated.is_empty() and not no_warrant.is_empty():
		target["warrant_eliminated"] = eliminated + "\r\r" + no_warrant + "\r"
	var wait: String = str(strings.get("wait", "")).strip_edges()
	if not wait.is_empty():
		target["warrant_wait"] = wait + "\r"
	var suspects: String = str(strings.get("suspects", "")).strip_edges()
	if not suspects.is_empty():
		target["warrant_suspects"] = suspects
	var one_template: String = str(strings.get("suspect_one", "")).strip_edges()
	if not one_template.is_empty():
		target["warrant_one_template"] = one_template + "\r"
	var issued: String = str(strings.get("issued", "")).strip_edges()
	if not issued.is_empty():
		target["warrant_issued"] = issued
	data["strings"] = target
	data["warrant_style"] = "1990"


## Textos do epílogo 1990 (G3) no dicionário que o `GameFlow._string()` lê.
## Cada chave ganha o prefixo `outcome_` para não colidir com as chaves do
## programa 1986 (o caminho comum continua intacto). `outcome_style` só é
## ligado quando o bloco essencial do EXE está presente.
static func _apply_outcome_strings(data: Dictionary, strings: Dictionary) -> void:
	if not strings.has("timeout_text") or not strings.has("success_police"):
		return
	var target_value: Variant = data.get("strings", {})
	var target: Dictionary = {}
	if typeof(target_value) == TYPE_DICTIONARY:
		target = (target_value as Dictionary).duplicate(true)
	for key: String in strings.keys():
		target["outcome_" + key] = str(strings.get(key, ""))
	data["strings"] = target
	data["outcome_style"] = "1990"


## Converte a tabela 1990 de limiares (0/1/5/12/20/30) no `rank_levels`
## per-caso que o motor consome. Para cada total resolvido, o nível é o maior
## limiar já alcançado (1..5); o 1986 usa a tabela per-caso original e não
## passa por aqui.
static func _rank_levels_from_thresholds(thresholds: Array) -> Array:
	if thresholds.size() < 2:
		return []
	var last: int = int(thresholds[thresholds.size() - 1])
	var levels: Array = []
	for solved: int in range(0, last + 1):
		var level: int = 1
		for index: int in range(1, thresholds.size()):
			if solved >= int(thresholds[index - 1]) and index <= 5:
				level = index
		levels.append(level)
	return levels


## Converte os tokens 1990 (`0x80..0x83`) em `@0..@3` em qualquer nível das
## tabelas de pista. Papéis, prefixos e respostas não têm tokens; os atributos
## têm (`\x80had\x82driver along` → `@0 had @2 driver along`).
static func _convert_clue_value(value: Variant) -> Variant:
	if typeof(value) == TYPE_ARRAY:
		var result: Array = []
		for item: Variant in value as Array:
			result.append(_convert_clue_value(item))
		return result
	if typeof(value) == TYPE_STRING:
		return ResourcePack1990Script.convert_clue_tokens(str(value))
	return value


## Monta as chaves que `GameFlow._build_pages()` espera a partir dos templates
## 1990, sem texto literal novo: cada pedaço sai de um `%s`/`%Fs` da string
## original. O fluxo 1986 não lê este dicionário.
func _flow_string_overrides() -> Dictionary:
	var result: Dictionary = {}

	var identified: String = _string("sign_on_identified")
	var identified_parts: PackedStringArray = identified.split("%s")
	result["sign_on_identified"] = str(identified_parts[0])
	result["sign_on_period"] = (
		str(identified_parts[1]) if identified_parts.size() > 1 else "."
	) + "\r\r"
	result["sign_on_rank"] = _string("sign_on_rank").get_slice("%Fs", 0)

	var stolen_prefix: String = _string("assignment_treasure_stolen").get_slice("%s", 0)
	result["assignment_flash"] = (
		_string("assignment_flash") + "\r\r" + stolen_prefix
	)
	result["assignment_treasure"] = (
		"\r" + _string("assignment_treasure").get_slice("%s", 0)
	)

	var suspect_template: String = _string("assignment_suspect_template")
	result["assignment_male"] = (
		suspect_template.replace("%s", _string("assignment_suspect_male")) + "\r"
	)
	result["assignment_female"] = (
		suspect_template.replace("%s", _string("assignment_suspect_female")) + "\r"
	)

	var track: String = _string("assignment_track")
	var track_parts: PackedStringArray = track.split("%s")
	result["assignment_header"] = (
		"\r" + _string("assignment_header") + "\r"
		+ (str(track_parts[0]) if track_parts.size() > 0 else "")
	)
	if track_parts.size() >= 4:
		result["assignment_his"] = (
			track_parts[1] + _string("pronoun_his") + track_parts[2]
			+ _string("pronoun_him") + track_parts[3] + "\r"
		)
		result["assignment_her"] = (
			track_parts[1] + _string("pronoun_her_possessive") + track_parts[2]
			+ _string("pronoun_her_objective") + track_parts[3] + "\r"
		)
	else:
		result["assignment_his"] = ""
		result["assignment_her"] = ""

	result["assignment_deadline"] = (
		"\r" + _string("assignment_deadline") + "\r\r"
		+ _string("assignment_good_luck").get_slice("%Fs", 0)
	)
	result["assignment_space"] = " "

	# Game > New usa a pergunta 1990 (`0x1BCCD`), não a string 1986. O
	# `GameFlow` compõe prefixo + nome + sufixo.
	var next_case_prompt: String = _about_string("next_case_prompt")
	var next_case_parts: PackedStringArray = next_case_prompt.split("%s", true)
	if next_case_parts.size() >= 2:
		result["next_case_prefix"] = str(next_case_parts[0])
		result["next_case_suffix"] = str(next_case_parts[1])
	return result


func get_state() -> int:
	return state


func get_last_action() -> StringName:
	return last_action


func get_city_id() -> int:
	return city_id


func get_focus_index() -> int:
	return focus_index


## Linha selecionada do roster 1990 (0-based na lista inteira).
func get_roster_index() -> int:
	return _roster_index


## Primeira linha visível do roster 1990 (0-based).
func get_roster_offset() -> int:
	return _roster_offset


func get_menu_open() -> String:
	return menu_open


func get_menu_index() -> int:
	return menu_index


## Diálogo modal do menu Game (`""` ou `about`), para os testes de clique.
func get_menu_dialog() -> String:
	return menu_dialog


## Itens do dropdown aberto (o Options lê `options_strings.json`).
func get_menu_items() -> Array:
	return _menu_items(menu_open)


func get_saves() -> SaveStoreScript:
	return saves


## O `main_1990` é o dono do `SoundBoard` 1990 (o `setup()` da cena não cria
## áudio, para os testes/snapshots continuarem mudos e determinísticos).
## `set_sound_board` só sincroniza o estado provado do menu com o board.
func set_sound_board(board: SoundBoardScript) -> void:
	sound = board
	# Não desbloqueia o áudio no boot: o board começa mudo e a primeira
	# interação (ou o toggle) o libera. Só o estado desligado é aplicado já.
	if sound != null and not sound_enabled:
		sound.set_enabled(false)


## Estado de Options > Sound como o check do menu (ligado por padrão).
func get_sound_enabled() -> bool:
	return sound_enabled


## Alterna a reprodução do áudio 1990 pelo `SoundBoard`. O original não grava
## a opção em disco: o estado vale só para a sessão (probe35/probe37).
func toggle_sound() -> bool:
	sound_enabled = not sound_enabled
	if sound != null:
		sound.set_enabled(sound_enabled)
	last_action = &"sound_on" if sound_enabled else &"sound_off"
	queue_redraw()
	return sound_enabled


func has_joystick_dialog() -> bool:
	return joystick_dialog


func get_joystick_message() -> String:
	return _options_string("joystick_error")


## Rótulo do EXE usado pelo menu Options (`options`, `sound`, `joystick`) ou
## pela caixa do Joystick (`joystick_error`, `ok`). Packs antigos sem
## `options_strings.json` mantêm o mesmo texto em inglês como fallback.
func get_options_string(key: String) -> String:
	return _options_string(key)


## About Carmen... (G5): diálogo aberto, página de crédito corrente e as linhas
## da página. `advance_about` é determinístico (não usa relógio real).
func has_about_strings() -> bool:
	return not _about_strings.is_empty()


func is_about_open() -> bool:
	return menu_dialog == "about"


func get_about_page() -> int:
	return _about_page


func get_about_page_count() -> int:
	if _about_strings.is_empty():
		return 0
	return ABOUT_PAGE_COUNT


func get_about_credit_label(page: int = -1) -> String:
	var index: int = _about_page if page < 0 else page
	if index < 0 or index >= ABOUT_LABEL_KEYS.size():
		return ""
	return _about_string(ABOUT_LABEL_KEYS[index])


func get_about_credit_lines(page: int = -1) -> PackedStringArray:
	var index: int = _about_page if page < 0 else page
	var result: PackedStringArray = PackedStringArray()
	if index < 0 or index >= ABOUT_NAME_KEYS.size():
		return result
	for line: String in _about_string(ABOUT_NAME_KEYS[index]).split("\r", true):
		result.append(line)
	return result


func get_next_case_prompt_text() -> String:
	if flow == null:
		return ""
	return flow.next_case_prompt_text()


func advance_about(seconds: float) -> void:
	if menu_dialog != "about" or seconds <= 0.0:
		return
	_about_elapsed += seconds
	var page: int = int(floor(_about_elapsed / ABOUT_PAGE_SECONDS)) % ABOUT_PAGE_COUNT
	if page != _about_page:
		_about_page = page
		queue_redraw()


func set_about_page(page: int) -> void:
	if menu_dialog != "about" or ABOUT_PAGE_COUNT <= 0:
		return
	_about_page = posmod(page, ABOUT_PAGE_COUNT)
	_about_elapsed = float(_about_page) * ABOUT_PAGE_SECONDS
	queue_redraw()


## O `main_1990` consome o pedido de Quit uma vez e troca a cena para o menu
## inicial. Fora da árvore (testes), o pedido fica só registrado.
func consume_quit_request() -> bool:
	var requested: bool = quit_requested
	quit_requested = false
	return requested


func is_dossier_open() -> bool:
	return _dossier_open


func get_dossier_index() -> int:
	return _dossier_index


func get_dossier_name() -> String:
	if flow == null or not _dossier_open:
		return ""
	return str(flow.get_suspect_record(_dossier_index).get("name", ""))


## Retrato do vilão: grupo 1300 (64x76), 1301..1310 na ordem do dropdown.
func get_dossier_portrait_id() -> int:
	if not _dossier_open:
		return 0
	return DOSSIER_PORTRAIT_FIRST_ID + _dossier_index


func get_flow() -> FlowScript:
	return flow


func get_sign_on_dialog() -> String:
	return sign_on_dialog


func get_paper_line_count() -> int:
	return _paper_lines.size()


## SEE/HIDE ativo (o dono é o `GameFlow.connections_visible`).
func get_connections_visible() -> bool:
	return flow != null and flow.connections_visible


## Painel direito atual da cidade: `""`, `witness` ou `suspect`.
func get_city_panel() -> String:
	return _city_panel


## `kind` devolvido pela última investigação (`suspicious`, `henchman`,
## `suspect_fled`, ...), para testes e para o desfecho futuro.
func get_map_result_kind() -> String:
	return _map_result_kind


## Transição de investigação ativa (FUN_1000_2edd). `get_investigation_animation_kind`
## é o `kind` que a disparou; `""` quando não há animação.
func is_investigation_animation_active() -> bool:
	return _chase_active


func get_investigation_animation_kind() -> String:
	return _chase_kind


func get_investigation_weapon_set() -> int:
	return _chase_weapon_set


func get_investigation_run_variant() -> int:
	return _chase_run_variant


## Duração total determinística da transição: passos da arma + a pose do
## suspeito (presente) ou a corrida (cidade anterior). O `_process` avança pelo
## delta e os testes podem chamar `advance_investigation_animation` direto.
func get_investigation_animation_duration() -> float:
	if not _chase_active:
		return 0.0
	var total_ticks: int = _chase_steps * INVESTIGATE_WEAPON_STEP_TICKS
	if _is_suspect_hold():
		total_ticks += INVESTIGATE_SCRIPT_GAP_TICKS
		total_ticks += weapon_script_ticks(_chase_weapon_set)
		total_ticks += INVESTIGATE_SCRIPT_GAP_TICKS
	elif _chase_run_frames:
		total_ticks += INVESTIGATE_SCRIPT_GAP_TICKS
		total_ticks += escape_script_ticks(_chase_run_variant)
		if _chase_first_visit:
			total_ticks += INVESTIGATE_FIRST_VISIT_TICKS
	return float(total_ticks) * ANIMATION_TICK_SECONDS


static func weapon_script_ticks(variant: int) -> int:
	var index: int = clampi(variant, 0, WEAPON_SCRIPT_TICKS.size() - 1)
	return WEAPON_SCRIPT_TICKS[index]


static func escape_script_ticks(variant: int) -> int:
	var index: int = clampi(variant, 0, ESCAPE_SCRIPT_TICKS.size() - 1)
	return ESCAPE_SCRIPT_TICKS[index]


## Finaliza a transição e devolve o foco ao desenho normal (painel/desfecho).
func finish_investigation_animation() -> bool:
	if not _chase_active:
		return false
	_chase_active = false
	_chase_elapsed = 0.0
	queue_redraw()
	return true


## Avanço determinístico da transição (sem relógio real). Devolve `true`
## enquanto a animação está ativa.
func advance_investigation_animation(seconds: float) -> bool:
	if not _chase_active:
		return false
	_chase_elapsed += maxf(seconds, 0.0)
	if _chase_elapsed >= get_investigation_animation_duration():
		finish_investigation_animation()
		return false
	queue_redraw()
	return true


## Subestado da cidade: `travel`, `warrant` ou `""` (hub normal). O dono é o
## `GameFlow.screen`; o shell só desenha o overlay correspondente.
func get_city_overlay() -> String:
	if flow == null or state != State.CITY:
		return ""
	var name: String = flow.get_screen_name()
	if name == "travel" or name == "warrant":
		return name
	return ""


## `READY.` e as linhas do resultado no papel da impressora. O `GameFlow` é o
## dono da mensagem (`warrant_message`); aqui só se acrescenta o READY. e se
## quebram as linhas na largura do papel.
func get_warrant_transcript_lines() -> Array:
	var lines: Array = []
	if _computer_strings.has("ready"):
		lines.append(str(_computer_strings.get("ready", "")))
	if flow == null or flow.warrant_message.is_empty():
		return lines
	for raw: String in flow.warrant_message.split("\r", true):
		var wrapped: PackedStringArray = _wrap_printer_line(raw)
		for line: String in wrapped:
			lines.append(line)
	while lines.size() > 1 and str(lines[lines.size() - 1]).is_empty():
		lines.pop_back()
	return lines


func get_computer_string(key: String) -> String:
	return str(_computer_strings.get(key, ""))


## Cap-top de uma linha do formulário (0..4 = SEX..VEHICLE, 5 = COMPUTE). A
## linha 6 do widget do original fica vazia; por isso COMPUTE está em 90 e não
## em 79 (probe14/09_down_4: barra em 89..99).
static func warrant_row_top(index: int) -> int:
	if index >= 5:
		return WARRANT_COMPUTE_TOP
	return WARRANT_FIRST_TOP + index * WARRANT_ROW_STEP


## Barra de foco de uma linha: branca, 126x11, um pixel acima do cap-top
## (`23+11i` nas linhas 0..4 e `89` em COMPUTE).
static func warrant_bar_rect(index: int) -> Rect2:
	var top: int = WARRANT_BAR_COMPUTE_TOP
	if index < 5:
		top = WARRANT_BAR_FIRST_TOP + index * WARRANT_ROW_STEP
	return Rect2(WARRANT_BAR_X, float(top), WARRANT_BAR_W, 11)


## Marcador de cidade no mapa (coordenadas locais do 1003): quadrado 4x4 com
## borda preta e miolo 2x2 branco/amarelo, canto em `(x-2,y-2)` do ponto.
static func map_marker_rect(point: Vector2i) -> Rect2:
	return Rect2(
		float(point.x - TRAVEL_MARKER_HALF),
		float(point.y - TRAVEL_MARKER_HALF),
		4,
		4
	)


## Barra de foco de um destino: branca `(11,31+11i)-(132,41+11i)`.
static func travel_bar_rect(index: int) -> Rect2:
	return Rect2(
		TRAVEL_BAR_X,
		TRAVEL_FIRST_BAR_TOP + index * TRAVEL_LINE_STEP,
		TRAVEL_BAR_W,
		TRAVEL_LINE_STEP
	)


## Moldura da lista de destinos: `(8,28)` com altura `6+11n` (`n=3` termina em
## 66 e `n=4` em 77, como nas capturas e no BMP `CARMEN10`).
static func travel_box_rect(count: int) -> Rect2:
	return Rect2(
		TRAVEL_BOX_X,
		TRAVEL_BOX_TOP,
		TRAVEL_BOX_W,
		6 + TRAVEL_LINE_STEP * maxi(count, 0)
	)


## Interior preto da lista: 2 px de moldura, altura `2+11n`.
static func travel_interior_rect(count: int) -> Rect2:
	return Rect2(
		TRAVEL_BOX_X + 2,
		TRAVEL_BOX_TOP + 2,
		TRAVEL_BOX_W - 4,
		2 + TRAVEL_LINE_STEP * maxi(count, 0)
	)


## Origem do rótulo (fonte `small`, coordenadas locais do mapa). O padrão é
## `(x+4,y-3)`; se o texto passar da borda direita, vai para a esquerda do
## marcador em `x-3-largura`, como Port Moresby na captura.
static func map_label_origin(point: Vector2i, text_width: int) -> Vector2i:
	var x: int = point.x + TRAVEL_LABEL_DX
	if x + text_width > TRAVEL_MAP_WIDTH - 1:
		x = point.x - TRAVEL_LABEL_FLIP_GAP - text_width
	return Vector2i(x, point.y + TRAVEL_LABEL_DY)


## Rótulo do botão na posição `index`; o primeiro vira HIDE com o SEE aberto.
## O texto visível vem do bitmap 1004/1005, mas o rótulo continua exposto para
## testes e para o teclado virtual de toque.
func get_button_label(index: int) -> String:
	if index == 0 and get_connections_visible():
		return "HIDE"
	if index < 0 or index >= BUTTON_LABELS.size():
		return ""
	return BUTTON_LABELS[index]


## Recurso do grupo 1000 desenhado no botão `index` (1004 HIDE quando a lista
## de conexões está aberta, senão 1005 SEE).
func get_button_icon_id(index: int) -> int:
	if index == 0 and get_connections_visible():
		return BUTTON_ICON_HIDE_ID
	if index < 0 or index >= BUTTON_ICON_IDS.size():
		return 0
	return BUTTON_ICON_IDS[index]


## Verdadeiro quando o ícone do botão `index` foi carregado do pack.
func has_button_icon_texture(index: int) -> bool:
	return _button_textures.has(get_button_icon_id(index))


## Retângulo do ícone 33x23 dentro do botão `index`; a captura mostra o bitmap
## em `(botão.x + 4, 172)` nos quatro botões.
static func button_icon_rect(index: int) -> Rect2:
	var x: int = BUTTON_X[clampi(index, 0, BUTTON_X.size() - 1)]
	return Rect2(
		Vector2(x + BUTTON_ICON_OFFSET.x, BUTTON_Y + BUTTON_ICON_OFFSET.y),
		BUTTON_ICON_SIZE
	)


# -- entrada ---------------------------------------------------------------

func handle_key(event: InputEventKey) -> void:
	_notify_audio_interaction()
	var key: int = int(event.keycode)
	if key == KEY_NONE:
		key = int(event.physical_keycode)
	# Splash/intro: qualquer tecla (inclusive Esc) pula para o título.
	if state == State.SPLASH or state == State.INTRO:
		skip_intro()
		return
	# Caixa do Joystick (`probe35`/`probe36`): modal. Fecha com Return (botão
	# padrão), Esc e o acelerador O (o "Ok" vermelho); Space não fecha.
	if joystick_dialog:
		if (
			key == KEY_ENTER
			or key == KEY_KP_ENTER
			or key == KEY_ESCAPE
			or key == KEY_O
		):
			_close_joystick_dialog()
		return
	# About Carmen...: **qualquer tecla** fecha e é consumida (item 30, probe30c:
	# Space, letra e as quatro setas voltam ao título idêntico). O clique também
	# fecha, mas não é consumido e chega à tela de trás.
	if menu_dialog == "about":
		_close_about()
		return
	if event.alt_pressed:
		if key == KEY_G:
			_open_menu("game")
			return
		if key == KEY_O:
			_open_menu("options")
			return
		if key == KEY_A:
			_open_menu("acme")
			return
		if key == KEY_D:
			_open_menu("dossiers")
			return
	if menu_open != "":
		if key == KEY_ESCAPE:
			menu_open = ""
			menu_index = -1
			queue_redraw()
			return
		var items: Array = _menu_items(menu_open)
		var count: int = maxi(1, items.size())
		# probe40: a navegação é linear e para nas pontas. O menu abre em -1
		# (sem destaque); Down vai a 0 e para no último; Up volta a 0 e depois
		# para -1 (não dá a volta).
		if key == KEY_DOWN:
			menu_index = mini(menu_index + 1, count - 1)
			queue_redraw()
			return
		if key == KEY_UP:
			menu_index = maxi(menu_index - 1, -1)
			queue_redraw()
			return
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			_choose_menu_item(menu_index)
			return
		return
	# Modais da cidade. O Hall 1990 fecha só com Esc (probe17/02); Return,
	# Space e letras não fecham (probe16/06, probe18). O roster 1990 tem
	# navegação própria (G7, probe39/probe40/probe41): Esc fecha; Up/Down e
	# PageUp/PageDown andam; Ctrl-D apaga; Return, Space, letras e Delete não
	# fazem nada.
	if state == State.CITY and flow != null:
		if flow.roster_open:
			_handle_roster_key(event, key)
			return
		if flow.hall_of_fame_open:
			if key == KEY_ESCAPE:
				_close_hall()
			return
		if _dossier_open:
			# O card do dossiê fecha com qualquer tecla (`probe21`: x, espaço,
			# Return, Esc, q, d), não só com Esc.
			_close_dossier()
			return
	match state:
		State.TITLE:
			_start_sign_on()
		State.SIGN_ON:
			_handle_sign_on_key(event, key)
		State.ASSIGNMENT:
			_advance_assignment()
		State.CITY:
			_handle_city_key(key)


func _handle_sign_on_key(event: InputEventKey, key: int) -> void:
	if flow == null:
		return
	if flow.sign_on_waiting_key:
		flow.dismiss_sign_on_notice()
		queue_redraw()
		return
	if sign_on_dialog == "resume":
		# `probe43`: Return escolhe Yes e N escolhe No; o `(Y/N)` é ecoado.
		# Esc alterna o menu Game e a pergunta continua na tela.
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_Y:
			_mark_resume_choice(" Y")
			_answer_resume(true)
			return
		if key == KEY_N:
			_answer_resume(false)
			return
		if key == KEY_ESCAPE:
			_open_menu("game")
		return
	if sign_on_dialog == "resume_error":
		# Qualquer tecla dispensa o "Sorry..." e segue o caso novo.
		_dismiss_resume_error()
		return
	if sign_on_dialog != "":
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_answer_new_here(true)
			return
		if key == KEY_BACKSPACE:
			flow.backspace_name()
			queue_redraw()
			return
		_type_sign_on_character(event, key)
		return
	if key == KEY_BACKSPACE:
		flow.backspace_name()
		queue_redraw()
		return
	if key == KEY_ENTER or key == KEY_KP_ENTER:
		_submit_sign_on()
		return
	_type_sign_on_character(event, key)


func _type_sign_on_character(event: InputEventKey, key: int) -> void:
	if flow == null:
		return
	if event.unicode > 0:
		if flow.type_character(String.chr(int(event.unicode))):
			queue_redraw()
		return
	if key >= KEY_A and key <= KEY_Z:
		flow.type_character(String.chr(key))
	elif key >= KEY_0 and key <= KEY_9:
		flow.type_character(String.chr(key))
	elif key == KEY_SPACE:
		flow.type_character(" ")
	queue_redraw()


func _handle_city_key(key: int) -> void:
	# A transição de investigação é apresentação: qualquer tecla a encerra e o
	# mesmo evento segue para o estado normal (o original não tem captura de
	# tecla durante a arma; decisão do port).
	if _chase_active:
		finish_investigation_animation()
	if flow != null:
		if flow.screen == FlowScript.Screen.OUTCOME:
			_advance_outcome()
			return
		if flow.screen == FlowScript.Screen.NEXT_CASE:
			_handle_next_case_key(key)
			return
	# Viagem: Up/Down percorre os destinos, Return confirma, Esc volta à
	# cidade (§3.9). O foco inicial é o primeiro destino.
	if get_city_overlay() == "travel":
		if key == KEY_ESCAPE:
			_close_city_overlay(&"travel_close")
			return
		if key == KEY_UP:
			flow.travel_move(-1)
			queue_redraw()
			return
		if key == KEY_DOWN:
			flow.travel_move(1)
			queue_redraw()
			return
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_confirm_travel()
		return
	# Computador: Up/Down percorre as 6 linhas; Return troca o valor de um
	# atributo (probe14: HAIR vira "brown") ou executa COMPUTE; Esc volta.
	# Left/Right percorrem os valores do atributo focado (G7: `probe39/w03..w08`
	# prova brown -> vazio (Left) -> brown -> blond), como o `warrant_change`.
	if get_city_overlay() == "warrant":
		if key == KEY_ESCAPE:
			_close_city_overlay(&"warrant_close")
			return
		if key == KEY_LEFT:
			if flow.warrant_field_index < 5:
				flow.warrant_change(-1)
				last_action = &"warrant_field"
				queue_redraw()
			return
		if key == KEY_RIGHT:
			if flow.warrant_field_index < 5:
				flow.warrant_change(1)
				last_action = &"warrant_field"
				queue_redraw()
			return
		if key == KEY_UP:
			flow.warrant_move(-1)
			queue_redraw()
			return
		if key == KEY_DOWN:
			flow.warrant_move(1)
			queue_redraw()
			return
		if key == KEY_ENTER or key == KEY_KP_ENTER:
			_confirm_warrant()
		return
	# Investigate é modal: Esc fecha, Return confirma a linha focada. As setas
	# percorrem as três linhas com volta (G7: `probe40/q00..q13`: Down no
	# último vai ao primeiro e Up no primeiro vai ao último).
	if _query_open():
		if key == KEY_ESCAPE:
			_close_query()
			return
		if key == KEY_UP:
			flow.map_move(-1)
			queue_redraw()
			return
		if key == KEY_DOWN:
			flow.map_move(1)
			queue_redraw()
			return
		if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
			_confirm_map(flow.map_index)
			return
		return
	# Testemunha/suspeito: qualquer tecla volta ao painel normal (estado da
	# tabela de `ui-layout.md` §2.2).
	if _city_panel != "":
		_city_panel = ""
		last_action = &"city_panel_back"
		queue_redraw()
		return
	if key == KEY_ESCAPE:
		# G7 (`probe40/e01..e03`, `probe41/01..04`): no menu da cidade Esc
		# alterna o dropdown Game; ele NÃO esconde o SEE/HIDE (isso é só o
		# botão) nem volta ao título. O menu aberto é fechado no bloco acima.
		_open_menu("game")
		return
	if key == KEY_LEFT:
		focus_index = (focus_index - 1 + BUTTONS.size()) % BUTTONS.size()
		queue_redraw()
		return
	if key == KEY_RIGHT:
		focus_index = (focus_index + 1) % BUTTONS.size()
		queue_redraw()
		return
	if key == KEY_SPACE:
		# G7 (`probe39/c05..c06`): Space anda o foco para o próximo botão
		# (com volta), como Right; quem ativa é Return. Down/Up não movem o
		# foco dos quatro botões (`probe39/c03..c04`).
		focus_index = (focus_index + 1) % BUTTONS.size()
		queue_redraw()
		return
	if key == KEY_ENTER or key == KEY_KP_ENTER:
		_activate_button(focus_index)


## Roster 1990 (G7). Esc fecha; Up/Down e PageUp/PageDown movem a seleção;
## Ctrl-D apaga a linha selecionada. Return, Space, letras e Delete não fazem
## nada (`probe41/21..24`), diferente do fechamento por qualquer tecla do 1986.
func _handle_roster_key(event: InputEventKey, key: int) -> void:
	if flow == null:
		return
	if key == KEY_ESCAPE:
		_close_roster()
		return
	if key == KEY_UP:
		_roster_move(-1)
		return
	if key == KEY_DOWN:
		_roster_move(1)
		return
	if key == KEY_PAGEUP:
		_roster_page(-1)
		return
	if key == KEY_PAGEDOWN:
		_roster_page(1)
		return
	if event.ctrl_pressed and key == KEY_D:
		_roster_delete_selected()


## Quantidade de registros que o roster 1990 desenha (o `get_roster_lines`
## limita ao máximo de linhas do original, 28).
func _roster_count() -> int:
	if flow == null:
		return 0
	return flow.get_roster_lines().size()


func _roster_max_offset(count: int) -> int:
	return maxi(0, count - ROSTER_MAX_ROWS)


## Mantém a seleção visível rolando o mínimo necessário. A lista de 17
## registros de `probe39/r05_pagedown` mostra o deslocamento de 2 linhas com a
## seleção na última visível.
func _ensure_roster_visible() -> void:
	var count: int = _roster_count()
	_roster_offset = clampi(_roster_offset, 0, _roster_max_offset(count))
	if _roster_index < _roster_offset:
		_roster_offset = _roster_index
	elif _roster_index >= _roster_offset + ROSTER_MAX_ROWS:
		_roster_offset = _roster_index - ROSTER_MAX_ROWS + 1
	_roster_offset = clampi(_roster_offset, 0, _roster_max_offset(count))


## Up/Down param nas pontas (`probe40/r01_up_at_top`, `probe41/11_down_*`).
func _roster_move(delta: int) -> void:
	var count: int = _roster_count()
	if count <= 0:
		return
	var new_index: int = clampi(_roster_index + delta, 0, count - 1)
	if new_index == _roster_index:
		return
	_roster_index = new_index
	_ensure_roster_visible()
	queue_redraw()


## PageUp/PageDown andam uma página (10 linhas). Para baixo a seleção fica na
## última linha visível (offset = índice - 9); para cima, na primeira
## (offset = índice), como `probe39/r05` e `r06`.
func _roster_page(delta: int) -> void:
	var count: int = _roster_count()
	if count <= 0:
		return
	if delta > 0:
		_roster_index = mini(_roster_index + ROSTER_MAX_ROWS, count - 1)
		_roster_offset = clampi(
			_roster_index - (ROSTER_MAX_ROWS - 1),
			0,
			_roster_max_offset(count)
		)
	else:
		_roster_index = maxi(_roster_index - ROSTER_MAX_ROWS, 0)
		_roster_offset = clampi(
			_roster_index, 0, _roster_max_offset(count)
		)
	queue_redraw()


## Ctrl-D / botão Delete: apaga a linha selecionada e grava o perfil. A barra
## continua visível e passa para o próximo registro (ou para o último, quando
## o apagado era o fim da lista), como `probe39/r09` e `probe40/r13`.
func _roster_delete_selected() -> void:
	var count: int = _roster_count()
	if count <= 0 or _roster_index < 0 or _roster_index >= count:
		return
	if flow == null or not flow.roster_remove_at(_roster_index):
		return
	var remaining: int = _roster_count()
	if remaining <= 0:
		_roster_index = 0
		_roster_offset = 0
	else:
		_roster_index = mini(_roster_index, remaining - 1)
		_ensure_roster_visible()
	last_action = &"roster_delete"
	queue_redraw()


func handle_touch(local: Vector2, is_real_touch: bool = true) -> void:
	_notify_audio_interaction()
	if not Rect2(Vector2.ZERO, Vector2(SCREEN_SIZE)).has_point(local):
		return
	# Clique/toque durante o splash/intro pula para o título; o menu só abre
	# depois que a intro terminou.
	if state == State.SPLASH or state == State.INTRO:
		skip_intro()
		return
	# Caixa do Joystick: modal; só o botão Ok fecha (`probe37/04_after_click`).
	if joystick_dialog:
		if JOYSTICK_OK_RECT.has_point(local):
			_close_joystick_dialog()
		return
	# About: o original fecha por tecla; no toque o port fecha com qualquer
	# clique na tela do diálogo (adaptação de entrada, `[unk]` no original).
	if menu_dialog == "about":
		_close_about()
		return
	if menu_open != "":
		var rect: Rect2 = MENU_RECTS.get(menu_open, Rect2())
		# G7 (`probe39/m06..m11`, `probe40/i00..i03`): no mouse original o
		# clique num item só fecha o dropdown, sem escolher; a barra também
		# não abre menu por clique. No toque o port mantém a adaptação de
		# escolher o item (não há mouse no original).
		if is_real_touch and rect.has_point(local):
			var index: int = int((local.y - rect.position.y - 2.0) / float(MENU_ITEM_STEP))
			menu_index = clampi(index, 0, maxi(0, _menu_items(menu_open).size() - 1))
			_choose_menu_item(menu_index)
			return
		menu_open = ""
		menu_index = -1
		queue_redraw()
		return
	for index: int in range(MENU_X.size()):
		var label_width: int = 40
		if _body_font != null:
			label_width = _body_font.measure_line(_menu_label(index)) + 4
		var label_rect: Rect2 = Rect2(MENU_X[index] - 2, 0, label_width, 11)
		if label_rect.has_point(local):
			# O clique no rótulo não abriu o menu nas capturas (probe39/m01..m05,
			# com clique rápido, lento e duplo); o toque mantém o atalho do port.
			if is_real_touch:
				_open_menu(MENU_IDS[index])
			return
	if state == State.CITY and flow != null:
		if flow.roster_open:
			if ROSTER_CANCEL_RECT.has_point(local):
				_close_roster()
				return
			if ROSTER_DELETE_RECT.has_point(local):
				# G7 (`probe39/r12_delete_click`): o botão Delete apaga a linha
				# selecionada e grava, como Ctrl-D.
				_roster_delete_selected()
				return
			# Clique numa linha seleciona (`probe40/r10`, `r11`); o resto do
			# painel não fecha o roster.
			var count: int = _roster_count()
			if (
				count > 0
				and local.x >= ROSTER_NAME_X
				and local.x < ROSTER_SCROLL_TROUGH.position.x
			):
				var row: int = int(
					(local.y - ROSTER_SELECTION.position.y) / ROSTER_ROW_STEP
				)
				if row >= 0 and row < ROSTER_MAX_ROWS:
					var index: int = _roster_offset + row
					if index < count:
						_roster_index = index
						queue_redraw()
			return
		if flow.hall_of_fame_open:
			# Só o botão Cancel fecha; clique no painel não fecha (probe18).
			if HALL_CANCEL_RECT.has_point(local):
				_close_hall()
			return
		if _dossier_open:
			# O card fecha com qualquer clique (`probe21`: centro, retrato,
			# título e nome), não só com uma tecla.
			_close_dossier()
			return
	match state:
		State.TITLE:
			_start_sign_on()
		State.SIGN_ON:
			_handle_sign_on_touch(local, is_real_touch)
		State.ASSIGNMENT:
			_advance_assignment()
		State.CITY:
			_handle_city_touch(local)


func _handle_sign_on_touch(local: Vector2, is_real_touch: bool) -> void:
	if sign_on_dialog == "resume":
		if DIALOG_YES_RECT.has_point(local):
			_mark_resume_choice(" Y")
			_answer_resume(true)
		elif DIALOG_NO_RECT.has_point(local):
			_answer_resume(false)
		return
	if sign_on_dialog == "resume_error":
		_dismiss_resume_error()
		return
	if sign_on_dialog != "":
		if DIALOG_YES_RECT.has_point(local):
			_answer_new_here(true)
		elif DIALOG_NO_RECT.has_point(local):
			_answer_new_here(false)
		return
	if not _touch_mode:
		# Só toque real abre o teclado. Clique de mouse no sign-on é consumido
		# sem digitar, como no 1986 (F15).
		if is_real_touch:
			_touch_mode = true
			queue_redraw()
		return
	for key_rect: Rect2 in _touch_key_rects():
		if key_rect.has_point(local):
			var label: String = _touch_label_at(key_rect)
			if label == "DEL":
				flow.backspace_name()
			elif label == "ENTER":
				_submit_sign_on()
				return
			elif label == "SPACE":
				flow.type_character(" ")
			elif label.length() == 1:
				flow.type_character(label)
			queue_redraw()
			return


func _handle_city_touch(local: Vector2) -> void:
	if _chase_active:
		finish_investigation_animation()
	if flow != null:
		if flow.screen == FlowScript.Screen.OUTCOME:
			_advance_outcome()
			return
		if flow.screen == FlowScript.Screen.NEXT_CASE:
			if DIALOG_YES_RECT.has_point(local):
				_answer_next_case(true)
			elif DIALOG_NO_RECT.has_point(local):
				_answer_next_case(false)
			return
	# Viagem: a linha de destino é o alvo do clique (§4.1); confirma direto.
	if get_city_overlay() == "travel" and flow != null:
		for index: int in range(flow.get_travel_count()):
			if _travel_line_rect(index).has_point(local):
				flow.travel_index = index
				_confirm_travel()
				return
		return
	# Computador: clicar numa linha foca; clicar em COMPUTE executa (§4.1) e
	# clicar em CRIME fecha a tela (§3.8).
	if get_city_overlay() == "warrant" and flow != null:
		for index: int in range(6):
			if warrant_bar_rect(index).grow(2).has_point(local):
				flow.warrant_field_index = index
				if index >= 5:
					_confirm_warrant()
					return
				last_action = &"warrant_focus"
				queue_redraw()
				return
		if Rect2(BUTTON_X[3], BUTTON_Y, BUTTON_W, BUTTON_H).has_point(local):
			_close_city_overlay(&"warrant_close")
		return
	if _query_open():
		var clue_count: int = flow.get_clue_count()
		for index: int in range(mini(clue_count, 3)):
			if _query_line_rect(index).has_point(local):
				_confirm_map(index)
				return
			if _query_icon_rect(index).has_point(local):
				_confirm_map(index)
				return
		return
	if _city_panel != "":
		_city_panel = ""
		last_action = &"city_panel_back"
		queue_redraw()
		return
	for index: int in range(BUTTON_X.size()):
		var rect: Rect2 = Rect2(BUTTON_X[index], BUTTON_Y, BUTTON_W, BUTTON_H)
		if rect.has_point(local):
			focus_index = index
			_activate_button(index)
			return


# -- transições do fluxo ---------------------------------------------------

func _start_sign_on() -> void:
	if flow == null:
		return
	if not flow.advance_to_sign_on():
		return
	state = State.SIGN_ON
	sign_on_dialog = ""
	_touch_mode = false
	_paper_lines.clear()
	_assignment_appended = 0
	last_action = &"sign_on"
	queue_redraw()


func _submit_sign_on() -> void:
	if flow == null:
		return
	flow.detective_name = flow.detective_name.strip_edges()
	if flow.detective_name.is_empty():
		return
	if flow.has_detective(flow.detective_name):
		if _resume_available():
			_start_resume_prompt()
			return
		_enter_assignment(_sign_on_lines())
	else:
		sign_on_dialog = "new_here"
		last_action = &"sign_on_new_here"
		queue_redraw()


## O original pergunta a retomada quando o nome já está no roster e o registro
## aponta para um save (captura `probe43`): o `GAME0.SAV` guarda o nome do
## detetive. O port usa o `SaveStore` 1990: só pergunta se o caso salvo existe
## e pertence ao nome digitado.
func _resume_available() -> bool:
	if flow == null or not flow.has_saved_case():
		return false
	if not pack_has_resume_strings():
		return false
	return (
		flow.saved_case_detective_name().to_upper()
		== flow.detective_name.strip_edges().to_upper()
	)


func pack_has_resume_strings() -> bool:
	return not _resume_strings.is_empty()


func _resume_string(key: String) -> String:
	return str(_resume_strings.get(key, ""))


## Mantém o papel do sign-on (prompt + nome + identificação/rank) e imprime a
## pergunta com o `(Y/N)`, como na captura `probe43/10_no_12_prompt`. A shell
## fica em `SIGN_ON` enquanto o diálogo está aberto; o fluxo já preparou as
## páginas de atribuição para o ramo No.
func _start_resume_prompt() -> void:
	if flow == null or not flow.submit_name():
		sign_on_dialog = ""
		last_action = &"sign_on_refused"
		queue_redraw()
		return
	_paper_lines = _sign_on_lines()
	if not flow.pages.is_empty():
		_paper_lines.append_array(_wrap_lines(str(flow.pages[0])))
	_append_resume_paragraph()
	sign_on_dialog = "resume"
	state = State.SIGN_ON
	_touch_mode = false
	last_action = &"sign_on_resume"
	queue_redraw()


## Parágrafo em branco antes da pergunta, mas sem duplicar o vazio que a
## página de identificação já deixa no fim do papel.
func _append_resume_paragraph() -> void:
	if not _paper_lines.is_empty() and str(_paper_lines[_paper_lines.size() - 1]) != "":
		_paper_lines.append("")
	_paper_lines.append_array(_wrap_lines(_resume_string("resume_prompt")))
	_paper_lines.append(_resume_string("resume_yes_no"))


func _answer_resume(yes: bool) -> void:
	if flow == null or sign_on_dialog != "resume":
		return
	if yes:
		if flow.restore_saved_case(_flow_cities):
			# O original também apaga o `GAME%d.SA` depois de retomar (o save é
			# de uso único; `probe43/20_yes` termina sem arquivo).
			flow.clear_saved_case()
			sign_on_dialog = ""
			_enter_city()
			last_action = &"sign_on_resume_yes"
			return
		# Arquivo ausente/corrompido: o original imprime o aviso no papel e
		# espera uma tecla; o próximo key segue para o caso novo (`probe43`).
		flow.clear_saved_case()
		sign_on_dialog = "resume_error"
		_paper_lines.append("")
		_paper_lines.append_array(_wrap_lines(_resume_string("resume_failed")))
		# O original deixa uma linha em branco depois do aviso (a impressão do
		# parágrafo termina com CR); a captura `probe43` mostra o papel com um
		# slot vazio no rodapé.
		_paper_lines.append("")
		last_action = &"sign_on_resume_failed"
		queue_redraw()
		return
	# No: apaga o save (o texto avisa) e segue a atribuição do caso novo.
	_mark_resume_choice(" N")
	flow.clear_saved_case()
	_finish_resume_new_case()
	last_action = &"sign_on_resume_no"


## Dismiss do aviso de falha: mesmo destino do No, sem repetir o eco.
func _dismiss_resume_error() -> void:
	if sign_on_dialog != "resume_error":
		return
	flow.clear_saved_case()
	_finish_resume_new_case()
	last_action = &"sign_on_resume_failed_dismiss"


func _mark_resume_choice(suffix: String) -> void:
	if not _paper_lines.is_empty():
		_paper_lines[_paper_lines.size() - 1] = (
			str(_paper_lines[_paper_lines.size() - 1]) + suffix
		)


## Continua a atribuição a partir da página 1 (o flash) num papel limpo: a
## captura `probe43/10_no_after_03` mostra o original apagando a pergunta e
## imprimindo `*** FLASH ***` no topo depois do No.
func _finish_resume_new_case() -> void:
	sign_on_dialog = ""
	state = State.ASSIGNMENT
	if flow != null:
		flow.page_index = mini(1, maxi(flow.pages.size() - 1, 0))
		_paper_lines = []
		_assignment_appended = flow.page_index
		_sync_assignment_text()
	last_action = &"sign_on_resume_no"
	queue_redraw()


func _answer_new_here(yes: bool) -> void:
	if flow == null or sign_on_dialog != "new_here":
		return
	if yes:
		var lines: Array = _sign_on_lines()
		if not lines.is_empty():
			lines[lines.size() - 1] = str(lines[lines.size() - 1]) + " Y"
		_enter_assignment(lines)
		return
	# Ramo "No" não capturado (G8): volta ao prompt com o nome limpo e sem
	# inventar a pergunta de retomada de save.
	sign_on_dialog = ""
	flow.detective_name = ""
	flow.sign_on_input_fresh = false
	last_action = &"sign_on_no"
	queue_redraw()


func _enter_assignment(transcript: Array) -> void:
	if flow == null:
		return
	if not flow.submit_name():
		# Hall/roster cheio (G8, não capturado): não deixa o diálogo preso.
		# O fluxo mantém o aviso em `sign_on_paper`; o shell volta ao prompt
		# sem inventar o texto de recusa.
		sign_on_dialog = ""
		last_action = &"sign_on_refused"
		queue_redraw()
		return
	sign_on_dialog = ""
	state = State.ASSIGNMENT
	_paper_lines = []
	for line: Variant in transcript:
		_paper_lines.append(str(line))
	_assignment_appended = 0
	last_action = &"assignment"
	_sync_assignment_text()
	queue_redraw()


func _advance_assignment() -> void:
	if flow == null:
		return
	flow.advance()
	if flow.state == State.ASSIGNMENT:
		_sync_assignment_text()
		last_action = &"assignment_page"
		queue_redraw()
		return
	if flow.state == State.CITY:
		_enter_city()


func _sync_assignment_text() -> void:
	if flow == null:
		return
	while (
		_assignment_appended <= flow.page_index
		and _assignment_appended < flow.pages.size()
	):
		var page_text: String = str(flow.pages[_assignment_appended])
		_paper_lines.append_array(_wrap_lines(page_text))
		_assignment_appended += 1


func _enter_city() -> void:
	state = State.CITY
	_touch_mode = false
	_city_panel = ""
	_map_result_kind = ""
	if flow != null and flow.city_stem.is_valid_int():
		_load_city(int(flow.city_stem))
	else:
		_load_city(city_id)
	last_action = &"city"
	queue_redraw()


func _load_city(id: int) -> void:
	if _pack == null:
		return
	var city: Dictionary = _pack.find_city(id)
	if city.is_empty():
		return
	city_id = id
	# A fuga do suspeito só anima uma vez por cidade (`0x399e` no original);
	# trocar de cidade libera a próxima.
	_chase_run_city = -1
	_chase_active = false
	_chase_elapsed = 0.0
	_city_texture = _pack.load_city_texture(id)
	_city_name = str(city.get("name", ""))
	_city_description = ""
	# O motor é a autoridade da descrição depois que o caso começou (sorteio
	# entre as três da cidade); antes disso o hub usa a primeira.
	if flow != null and flow.engine != null and flow.engine.get_city_stem() == str(id):
		_city_description = flow.engine.city_description
	if _city_description.is_empty():
		var descriptions_value: Variant = city.get("descriptions", [])
		if typeof(descriptions_value) == TYPE_ARRAY:
			var descriptions: Array = descriptions_value as Array
			if not descriptions.is_empty():
				_city_description = str(descriptions[0])


# -- splash e intro --------------------------------------------------------

## O `main_1990` chama `start_intro()` depois do `setup()`. O `_process` só
## avança a intro enquanto ela está ativa; fora dela, nenhum quadro é gasto.
func _process(delta: float) -> void:
	if menu_dialog == "about":
		advance_about(delta)
	if _chase_active:
		# A transição de investigação segura a impressão do desfecho até a arma
		# terminar (o original anima antes de `FUN_1000_17c8`).
		advance_investigation_animation(delta)
	elif state == State.CITY and flow != null and flow.screen == FlowScript.Screen.OUTCOME:
		advance_outcome_print(delta)
	if state != State.SPLASH and state != State.INTRO:
		return
	advance_intro(delta)


## Entrada explícita na intro (o `setup()` continua abrindo no título). Carrega
## o splash 2001, os quadros 1600 e a fachada do cartaz; sem pack, não prende o
## fluxo. `facade_index` fixa a fachada nos testes/snapshots; -1 usa o segundo
## do relógio como o original (`FUN_1000_0998`).
func start_intro(facade_index: int = -1) -> void:
	_intro_elapsed = 0.0
	_intro_phase = INTRO_PHASE_SPLASH
	_intro_frame_id = 0
	_intro_phase_time = 0.0
	_splash_texture = null
	_intro_textures = {}
	_intro_facade_texture = null
	if facade_index < 0:
		var now: Dictionary = Time.get_time_dict_from_system()
		facade_index = intro_facade_index_for_second(int(now.get("second", 0)))
	_intro_facade_id = intro_facade_id(facade_index)
	if _pack != null:
		_splash_texture = _pack.load_resource_texture(SPLASH_RESOURCE_ID)
		for frame_id: int in INTRO_THIEF_FRAMES + INTRO_COPS_FRAMES:
			var texture: Texture2D = _pack.load_resource_texture(frame_id)
			if texture != null:
				_intro_textures[frame_id] = texture
		_intro_facade_texture = _pack.load_resource_texture(_intro_facade_id)
	if _splash_texture == null:
		# Sem o recurso 2001 não há splash para desenhar; o título continua
		# acessível e o jogo não fica em tela preta.
		_finish_intro()
		return
	state = State.SPLASH
	last_action = &"splash"
	queue_redraw()


## Avanço determinístico usado pelo `_process` e pelos testes/snapshots. O
## tempo total é recalculado a cada chamada, então pular de uma vez para o fim
## também funciona.
func advance_intro(seconds: float) -> void:
	if state != State.SPLASH and state != State.INTRO:
		return
	if seconds > 0.0:
		_intro_elapsed += seconds
	_update_intro()
	queue_redraw()


## Qualquer tecla, clique ou Esc durante o splash/intro vai direto ao título.
func skip_intro() -> void:
	if state == State.SPLASH or state == State.INTRO:
		_finish_intro()


func get_intro_phase() -> String:
	return _intro_phase


## Id do quadro atual da caminhada (1601..1629), ou 0 fora dela.
func get_intro_frame_id() -> int:
	return _intro_frame_id


## Fachada do cartaz carregada (2201/2301/2401/2501).
func get_intro_facade_id() -> int:
	return _intro_facade_id


func has_intro_facade_texture() -> bool:
	return _intro_facade_texture != null


## Índice 0..3 da fachada para um segundo do relógio: o original usa
## `(segundos % 12) / 3` em `FUN_1000_0998`.
static func intro_facade_index_for_second(second: int) -> int:
	return posmod(second, 12) / 3


## Id do recurso da fachada a partir do índice 0..3.
static func intro_facade_id(facade_index: int) -> int:
	return INTRO_FACADE_FIRST_ID + INTRO_FACADE_STEP * clampi(facade_index, 0, 3)


## Id do quadro da caminhada para `index` dentro da fase.
static func intro_walk_frame_id(phase: String, index: int) -> int:
	if phase == INTRO_PHASE_THIEF:
		return INTRO_THIEF_FRAMES[posmod(index, INTRO_THIEF_FRAMES.size())]
	if phase == INTRO_PHASE_COPS:
		return INTRO_COPS_FRAMES[posmod(index, INTRO_COPS_FRAMES.size())]
	return 0


func has_splash_texture() -> bool:
	return _splash_texture != null


static func splash_rect() -> Rect2:
	return SPLASH_RECT


func _finish_intro() -> void:
	if flow != null:
		flow.return_to_title()
	state = State.TITLE
	_intro_phase = ""
	_intro_frame_id = 0
	_intro_phase_time = 0.0
	sign_on_dialog = ""
	_touch_mode = false
	_city_panel = ""
	_map_result_kind = ""
	last_action = &"title"
	queue_redraw()


## Deriva a fase, o quadro e o tempo local a partir de `_intro_elapsed`. A ordem
## e as durações vêm de `probe15` (§3.1): splash, preto, ladrão, preto,
## policiais e cartaz da ACME antes do título.
func _update_intro() -> void:
	if _intro_elapsed < INTRO_SPLASH_SECONDS - INTRO_EPSILON:
		state = State.SPLASH
		_intro_phase = INTRO_PHASE_SPLASH
		_intro_frame_id = 0
		_intro_phase_time = _intro_elapsed
		return
	state = State.INTRO
	var elapsed: float = maxf(0.0, _intro_elapsed - INTRO_SPLASH_SECONDS)
	if elapsed < INTRO_SPLASH_BLACK_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_BLACK
		_intro_frame_id = 0
		_intro_phase_time = elapsed
		return
	elapsed = maxf(0.0, elapsed - INTRO_SPLASH_BLACK_SECONDS)
	if elapsed < INTRO_THIEF_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_THIEF
		_intro_phase_time = elapsed
		var frame_index: int = int(floor(
			(elapsed + INTRO_EPSILON) / INTRO_POSE_SECONDS
		))
		_intro_frame_id = intro_walk_frame_id(INTRO_PHASE_THIEF, frame_index)
		return
	elapsed = maxf(0.0, elapsed - INTRO_THIEF_SECONDS)
	if elapsed < INTRO_GAP_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_BLACK
		_intro_frame_id = 0
		_intro_phase_time = elapsed
		return
	elapsed = maxf(0.0, elapsed - INTRO_GAP_SECONDS)
	if elapsed < INTRO_COPS_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_COPS
		_intro_phase_time = elapsed
		var frame_index: int = int(floor(
			(elapsed + INTRO_EPSILON) / INTRO_POSE_SECONDS
		))
		_intro_frame_id = intro_walk_frame_id(INTRO_PHASE_COPS, frame_index)
		return
	elapsed = maxf(0.0, elapsed - INTRO_COPS_SECONDS)
	if elapsed < INTRO_COPS_GAP_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_BLACK
		_intro_frame_id = 0
		_intro_phase_time = elapsed
		return
	elapsed = maxf(0.0, elapsed - INTRO_COPS_GAP_SECONDS)
	if elapsed < INTRO_POSTER_SECONDS - INTRO_EPSILON:
		_intro_phase = INTRO_PHASE_POSTER
		_intro_frame_id = 0
		_intro_phase_time = elapsed
		return
	_finish_intro()


## Centro horizontal do sprite na fase de caminhada. As posições foram medidas
## a cada 0,4 s em `probe15`: o ladrão anda a ≈60 px/s e o trio a ≈80 px/s.
static func intro_center_x(phase: String, phase_time: float) -> float:
	if phase == INTRO_PHASE_THIEF:
		return INTRO_THIEF_START_X + INTRO_THIEF_SPEED * phase_time
	if phase == INTRO_PHASE_COPS:
		return INTRO_COPS_START_X + INTRO_COPS_SPEED * phase_time
	return 0.0


## Retângulo do sprite 1600 na fase de caminhada (48x49), com o canto esquerdo
## no centro medido. O topo vem da captura: 148 no ladrão e 149 nos policiais.
static func intro_sprite_rect(phase: String, phase_time: float) -> Rect2:
	var top: int = INTRO_COPS_TOP if phase == INTRO_PHASE_COPS else INTRO_THIEF_TOP
	var center: float = intro_center_x(phase, phase_time)
	return Rect2(
		round(center - INTRO_SPRITE_WIDTH * 0.5),
		float(top),
		float(INTRO_SPRITE_WIDTH),
		float(INTRO_SPRITE_HEIGHT)
	)


# -- menus -----------------------------------------------------------------

func _open_menu(menu_id: String) -> void:
	if not MENU_ITEMS.has(menu_id):
		last_action = StringName("menu:%s" % menu_id)
		menu_open = ""
		menu_index = -1
		queue_redraw()
		return
	menu_open = menu_id
	# A captura `probe14/01_acme` abre o dropdown sem item destacado; o foco só
	# aparece depois de Down/Up.
	menu_index = -1
	queue_redraw()


func _menu_items(menu_id: String) -> Array:
	# Options (G6): Sound e Joystick vêm de `options_strings.json`; packs
	# antigos usam o mesmo texto do EXE como fallback.
	if menu_id == OPTIONS_MENU_ID:
		return [_options_string("sound"), _options_string("joystick")]
	# O Dossiers é dado do programa: a tabela `suspects` é a fonte dos 10 nomes.
	# A lista capturada fica como referência/fallback quando o fluxo ainda não
	# existe (título ou pack sem programa).
	if menu_id == "dossiers" and flow != null:
		var suspects: Array = []
		for index: int in range(flow.get_suspect_count()):
			var name: String = str(flow.get_suspect_record(index).get("name", ""))
			if not name.is_empty():
				suspects.append(name)
		if suspects.size() == DOSSIER_NAMES.size():
			return suspects
	var value: Variant = MENU_ITEMS.get(menu_id, [])
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _choose_menu_item(index: int) -> void:
	var items: Array = _menu_items(menu_open)
	if index < 0 or index >= items.size():
		return
	var item: String = str(items[index])
	var opened: String = ""
	if menu_open == "game":
		# G5: About/New/Save/Quit. O About e o Quit funcionam em qualquer
		# tela; New e Save exigem um caso em andamento (no sign-on o Save
		# aparece desabilitado na captura `probe25/04_save_focus`).
		match index:
			0:
				if _open_about():
					opened = "about"
			1:
				if _open_new_case():
					opened = "new_prompt"
			2:
				if _save_game():
					opened = "save"
			3:
				if _quit_game():
					opened = "quit"
	elif menu_open == OPTIONS_MENU_ID:
		# Sound alterna o check e a reprodução 1990; Joystick abre a caixa de
		# mensagem do original (o DOSBox não tem joystick: `probe35`).
		if index == 0:
			opened = "sound_on" if toggle_sound() else "sound_off"
		elif index == 1:
			joystick_dialog = true
			opened = "joystick_dialog"
	elif state == State.CITY and flow != null:
		if menu_open == "acme":
			if index == 0 and flow.open_roster():
				_roster_index = 0
				_roster_offset = 0
				opened = "roster"
			elif index == 1 and flow.open_hall_of_fame():
				opened = "hall"
		elif menu_open == "dossiers":
			_dossier_open = true
			_dossier_index = clampi(index, 0, maxi(flow.get_suspect_count() - 1, 0))
			opened = "dossier"
	if not opened.is_empty():
		last_action = StringName(opened)
	elif menu_open != "game":
		# No Game os helpers registram a própria ação (inclusive as
		# indisponíveis); não sobrescrever com `menu:game:<item>`.
		last_action = StringName("menu:%s:%s" % [menu_open, item])
	menu_open = ""
	menu_index = -1
	queue_redraw()


## Abre o About Carmen... em qualquer tela (probe25 mostra o diálogo também
## no sign-on). Sem `about_strings.json` no pack antigo, a ação fica explícita
## e o diálogo não abre.
func _open_about() -> bool:
	if not has_about_strings():
		last_action = &"about_unavailable"
		return false
	menu_dialog = "about"
	_about_page = 0
	_about_elapsed = 0.0
	last_action = &"about"
	return true


func _close_about() -> void:
	if menu_dialog != "about":
		return
	menu_dialog = ""
	_about_page = 0
	_about_elapsed = 0.0
	last_action = &"about_close"
	queue_redraw()


func _close_joystick_dialog() -> void:
	if not joystick_dialog:
		return
	joystick_dialog = false
	last_action = &"joystick_close"
	queue_redraw()


## Primeira interação libera o áudio (política de autoplay do Web). Se o som
## está desligado pelo menu, o board é liberado já mudo.
func _notify_audio_interaction() -> void:
	if sound == null:
		return
	if sound_enabled:
		sound.notify_interaction()
	else:
		sound.set_enabled(false)


## Game > New: mostra a pergunta do próximo caso no mesmo estado do fim do
## caso (`NEXT_CASE`), com a tela medida em `probe29`: cabeçalho e descrição da
## cidade, arte 1001 à esquerda e o papel com a pergunta. O fluxo é o dono do
## sim/não (`next_case_answer`).
func _open_new_case() -> bool:
	if not has_about_strings():
		last_action = &"new_unavailable"
		return false
	if state != State.CITY or flow == null or flow.engine == null:
		last_action = &"new_unavailable"
		return false
	if flow.screen != FlowScript.Screen.CITY_MENU:
		last_action = &"new_unavailable"
		return false
	flow.screen = FlowScript.Screen.NEXT_CASE
	last_action = &"new_prompt"
	return true


## Game > Save: o original grava o primeiro slot livre `GAME%d.SAV` (102 bytes,
## `FUN_1000_464e`) sem diálogo. O port usa o `SaveStore` do variant 1990 no
## caso/perfil atual; o resultado visível também é silencioso.
func _save_game() -> bool:
	if state != State.CITY or flow == null or flow.engine == null:
		last_action = &"save_unavailable"
		return false
	if flow.save_current_case():
		last_action = &"save"
		return true
	last_action = &"save_failed"
	return false


## Game > Quit: o original sai para o DOS imediatamente (probe27/08_quit_00,
## sem confirmação). No app Godot o equivalente é voltar ao menu inicial; o
## `main_1990` lê `consume_quit_request()` e troca a cena.
func _quit_game() -> bool:
	quit_requested = true
	last_action = &"quit"
	return true


func _close_roster() -> void:
	if flow != null and flow.close_roster():
		last_action = &"roster_close"
		queue_redraw()


func _close_hall() -> void:
	if flow != null and flow.close_hall_of_fame():
		last_action = &"hall_close"
		queue_redraw()


func _close_dossier() -> void:
	if _dossier_open:
		_dossier_open = false
		last_action = &"dossier_close"
		queue_redraw()


func _activate_button(index: int) -> void:
	if index < 0 or index >= BUTTONS.size():
		return
	# SEE/HIDE: o dono do estado é o `GameFlow`; o botão 0 alterna.
	if index == 0:
		if flow != null and not flow.city_menu_activate(0).is_empty():
			last_action = &"hide" if not flow.connections_visible else &"see"
		queue_redraw()
		return
	# ?: abre o Investigate (popup de 3 locais).
	if index == 2:
		if flow != null and flow.city_menu_activate(2) == "map":
			last_action = &"query"
		queue_redraw()
		return
	# DEPART: a tela de viagem substitui a ilustração e o cabeçalho; o dono do
	# grafo é o `GameFlow` (`travel_confirm`).
	if index == 1:
		if flow != null:
			_city_panel = ""
			flow.close_connections()
			if flow.city_menu_activate(1) == "travel":
				last_action = &"travel"
		queue_redraw()
		return
	# CRIME: computador de mandados in-place; o `GameFlow` guarda o foco e o
	# resultado (`warrant_compute`).
	if index == 3:
		if flow != null:
			_city_panel = ""
			flow.close_connections()
			if flow.city_menu_activate(3) == "warrant":
				last_action = &"warrant"
		queue_redraw()
		return
	last_action = StringName(BUTTONS[index])
	queue_redraw()


func _query_open() -> bool:
	return flow != null and flow.screen == FlowScript.Screen.MAP


## Desfecho: cada tecla/clique avança a etapa ou a página pelo dono
## (`GameFlow.outcome_advance`). Quando as páginas acabam, o fluxo entra em
## `NEXT_CASE`; o shell passa a desenhar a pergunta do próximo caso.
## Desfecho: no 1990 o papel imprime sozinho; uma tecla/clique adianta a
## impressão até o fim (decisão do port, o original não foi testado com entrada
## durante a impressão). Quando o papel termina, o fluxo entra em `NEXT_CASE` e
## o shell desenha a pergunta no mesmo papel. O 1986 mantém
## `GameFlow.outcome_advance` por página.
func _advance_outcome() -> void:
	if flow == null or flow.screen != FlowScript.Screen.OUTCOME:
		return
	if flow.outcome_is_1990():
		advance_outcome_print(1000000.0)
		last_action = (
			&"next_case" if flow.screen == FlowScript.Screen.NEXT_CASE else &"outcome"
		)
		queue_redraw()
		return
	flow.outcome_advance()
	last_action = (
		&"next_case" if flow.screen == FlowScript.Screen.NEXT_CASE else &"outcome"
	)
	queue_redraw()


## Próximo caso: Return/Y começa o caso seguinte; N cancela e reinicia o
## attract no splash (item 30, `probe30j`); Esc **não** cancela, abre o menu
## Game sobre a pergunta (`probe30k`). O dono do estado é `GameFlow`.
func _handle_next_case_key(key: int) -> void:
	if key == KEY_Y or key == KEY_ENTER or key == KEY_KP_ENTER:
		_answer_next_case(true)
	elif key == KEY_N:
		_answer_next_case(false)
	elif key == KEY_ESCAPE:
		_open_menu("game")


func _answer_next_case(yes: bool) -> void:
	if flow == null or flow.screen != FlowScript.Screen.NEXT_CASE:
		return
	if not flow.next_case_answer(yes):
		return
	if yes:
		flow.refresh_assignment_pages()
		state = State.ASSIGNMENT
		sign_on_dialog = ""
		_touch_mode = false
		_paper_lines.clear()
		_assignment_appended = 0
		_sync_assignment_text()
		last_action = &"next_case_yes"
	else:
		state = State.TITLE
		sign_on_dialog = ""
		_touch_mode = false
		_city_panel = ""
		_map_result_kind = ""
		_paper_lines.clear()
		last_action = &"next_case_no"
		# O original ecoa "N", esconde o Yes/No e, após ~4-5 s, reinicia o
		# attract no splash (`probe30j`). O port pula a espera (o temporizador
		# exato do attract não está provado) e entra direto no splash.
		start_intro()
	queue_redraw()


func _close_query() -> void:
	if flow == null:
		return
	if flow.close_screen():
		last_action = &"query_close"
		queue_redraw()


## Fecha Viagem/Computador pelo dono (`GameFlow.close_screen`) e volta ao hub.
func _close_city_overlay(action: StringName) -> void:
	if flow == null:
		return
	if flow.close_screen():
		last_action = action
		queue_redraw()


## Confirma o destino focado. O `GameFlow` avança o relógio e troca a cidade;
## o shell recarrega textura, nome e descrição da nova cidade.
func _confirm_travel() -> void:
	if flow == null or get_city_overlay() != "travel":
		return
	if not flow.travel_confirm():
		return
	_city_panel = ""
	_map_result_kind = ""
	if flow.city_stem.is_valid_int():
		_load_city(int(flow.city_stem))
	last_action = &"travel_confirm"
	queue_redraw()


## Return numa linha de atributo troca o valor (probe14: HAIR -> brown); em
## COMPUTE chama o fluxo, que calcula o mandado e imprime o resultado.
func _confirm_warrant() -> void:
	if flow == null or get_city_overlay() != "warrant":
		return
	if flow.warrant_field_index < 5:
		flow.warrant_change(1)
		last_action = &"warrant_field"
		queue_redraw()
		return
	flow.warrant_compute()
	last_action = &"warrant_compute"
	queue_redraw()


func _travel_line_rect(index: int) -> Rect2:
	return Rect2(
		TRAVEL_BOX_X,
		float(30 + index * TRAVEL_LINE_STEP),
		TRAVEL_BOX_W,
		float(TRAVEL_LINE_STEP)
	)


## Investiga o local escolhido no popup, como o clique/Return do original.
## `map_confirm` volta ao menu da cidade e deixa a fala no `map_message`; o
## painel direito passa a mostrar testemunha ou suspeito conforme o `kind`.
func _confirm_map(index: int) -> void:
	if flow == null or not _query_open():
		return
	flow.map_index = index
	var result: Dictionary = flow.map_confirm()
	_map_result_kind = str(result.get("kind", ""))
	_city_panel = ""
	if _map_result_kind == "suspect_fled":
		_city_panel = "suspect"
	elif _map_result_kind == "henchman" or _map_result_kind == "suspicious":
		_city_panel = "witness"
	# FUN_1000_2edd: a arma do grupo 1500 cruza o painel antes do resultado.
	# No original ela também precede o desfecho de prisão (`FUN_1000_17c8`);
	# aqui o fluxo já está em OUTCOME, então a apresentação segura a tela.
	_start_investigation_animation(_map_result_kind, index, result)
	last_action = &"query_location"
	queue_redraw()


## Inicia a transição de investigação sem tocar no estado do caso. O `kind` já
## veio do `GameFlow`; a animação só decide o que desenhar no painel direito.
func _start_investigation_animation(
	kind: String, location_index: int, result: Dictionary = {}
) -> void:
	if _pack == null or state != State.CITY:
		return
	if kind.is_empty() or kind == "invalid" or kind == "finished":
		return
	var suspect_index: int = 0
	if flow != null:
		suspect_index = flow.suspect_index
	_chase_kind = kind
	_chase_location_index = clampi(location_index, 0, 2)
	_chase_steps = investigation_weapon_steps(_chase_location_index)
	var weapon_variant: int = int(result.get("weapon_variant", -1))
	if weapon_variant >= 0:
		_chase_weapon_set = clampi(weapon_variant, 0, INVESTIGATE_WEAPON_SETS.size() - 1)
	else:
		_chase_weapon_set = investigation_weapon_set(_chase_location_index, suspect_index)
	var escape_variant: int = int(result.get("escape_pose", -1))
	_chase_run_variant = (
		clampi(escape_variant, 0, SUSPECT_RUN_RANGES.size() - 1)
		if escape_variant >= 0 else SUSPECT_RUN_RANGES.size() - 1
	)
	_chase_elapsed = 0.0
	_chase_after_outcome = kind == "arrest"
	_chase_run_frames = false
	_chase_first_visit = false
	if kind != "suspect_fled" and kind != "arrest" and _is_previous_suspect_city():
		if _chase_run_city != _current_city_index():
			_chase_run_frames = true
			_chase_first_visit = true
			_chase_run_city = _current_city_index()
	_chase_active = true


## Cidade atual == cidade anterior do suspeito (`0x39a0`): o ramo de fuga de
## `FUN_1000_2edd` (`0x12edd.c:194-244`). A condição `0x399e` do original é
## substituída por "uma vez por cidade" (`_chase_run_city`).
func _is_previous_suspect_city() -> bool:
	if flow == null or flow.engine == null:
		return false
	var previous: int = flow.engine.previous_suspect_city_index
	return previous >= 0 and flow.engine.city_index == previous


func _current_city_index() -> int:
	if flow == null or flow.engine == null:
		return -1
	return flow.engine.city_index


## O suspeito aparece no fim da arma quando o resultado é a visão dele
## (`suspect_fled`) ou a prisão no esconderijo (`arrest`); o timeout não.
func _is_suspect_hold() -> bool:
	return _chase_active and (_chase_kind == "suspect_fled" or _chase_kind == "arrest")


func _chase_run_range() -> Vector2i:
	return SUSPECT_RUN_RANGES[
		clampi(_chase_run_variant, 0, SUSPECT_RUN_RANGES.size() - 1)
	] as Vector2i


## Sequência `[id, ticks]` do script de arma da variante (1501-1504,
## 1505-1508 ou 1509), extraída de `0x0000`/`0x0036`/`0x0094` a 60 Hz.
static func weapon_script_sequence(variant: int) -> Array:
	return WEAPON_SCRIPT_SEQUENCES[
		clampi(variant, 0, WEAPON_SCRIPT_SEQUENCES.size() - 1)
	] as Array


## Sequência `[id, ticks]` da fuga. As faixas 1405-1409 e 1410-1417 repetem
## ciclos do script (`0x0228`: 13×33 ticks; `0x0258`: 7×45 ticks).
static func escape_script_sequence(variant: int) -> Array:
	match clampi(variant, 0, 2):
		0:
			return [
				[1402, 124], [1403, 30], [1404, 30], [1401, 30], [1404, 66]
			]
		1:
			var result: Array = []
			for _cycle: int in range(13):
				result.append_array([
					[1406, 12], [1406, 3], [1407, 3], [1408, 3],
					[1409, 3], [1408, 3], [1407, 3], [1406, 3]
				])
			return result
		_:
			var result: Array = []
			for _cycle: int in range(7):
				result.append([1410, 3])
				for frame_id: int in range(1411, 1418):
					result.append([frame_id, 6])
			return result


## Quadro exibido em `ticks` (0-based) de uma sequência `[id, ticks]`.
static func script_frame_at(sequence: Array, ticks: int) -> int:
	var cursor: int = 0
	for entry_value: Variant in sequence:
		var entry: Array = entry_value as Array
		var duration: int = int(entry[1])
		cursor += duration
		if ticks < cursor:
			return int(entry[0])
	return int((sequence[sequence.size() - 1] as Array)[0]) if not sequence.is_empty() else 0


func _query_line_rect(index: int) -> Rect2:
	var top: int = QUERY_LINE_FIRST_TOP + index * QUERY_LINE_STEP - 1
	return Rect2(QUERY_INNER.position.x, float(top), QUERY_INNER.size.x, 12.0)


func _query_icon_rect(index: int) -> Rect2:
	if index < 0 or index >= QUERY_ICON_X.size():
		return Rect2()
	return Rect2(
		QUERY_ICON_X[index],
		QUERY_ICON_Y[index],
		QUERY_ICON_W,
		QUERY_ICON_H
	)


# -- desenho ---------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(SCREEN_SIZE)), BLACK, true)
	if _font == null:
		_font = ThemeDB.fallback_font
	match state:
		State.SPLASH:
			_draw_splash()
		State.INTRO:
			_draw_intro()
		State.TITLE:
			_draw_title()
		State.SIGN_ON:
			_draw_sign_on()
		State.ASSIGNMENT:
			_draw_assignment()
		State.CITY:
			_draw_city()
	if state == State.CITY and flow != null:
		if flow.roster_open:
			_draw_roster()
		elif flow.hall_of_fame_open:
			_draw_hall()
		elif _dossier_open:
			_draw_dossier()
	_draw_menu_bar()
	if menu_dialog == "about":
		_draw_about()
	if menu_open != "":
		_draw_menu()
	if joystick_dialog:
		_draw_joystick_dialog()


## Splash (§3.1): o logo 2001 (245x142) em `(36,35)`, fundo preto abaixo da
## barra. O texto "Brøderbund Software Presents" faz parte do recurso.
func _draw_splash() -> void:
	if _splash_texture != null:
		draw_texture_rect(_splash_texture, SPLASH_RECT, false)
	var flicker: Dictionary = splash_flicker_frame(_intro_elapsed)
	if flicker.is_empty():
		return
	var frame_id: int = int(flicker.get("id", 0))
	var texture: Texture2D = _flicker_texture(frame_id)
	if texture == null:
		return
	var position: Vector2i = flicker.get("position", Vector2i.ZERO) as Vector2i
	draw_texture_rect(
		texture, Rect2(Vector2(position), texture.get_size()), false
	)


## Fase da cintilação do splash para o tempo desde o início da intro. Devolve
## `{"id", "position"}` ou vazio fora das duas rajadas de 7 passos.
static func splash_flicker_frame(elapsed: float) -> Dictionary:
	var local_time: float = elapsed - SPLASH_FLICKER_START_SECONDS
	if local_time < 0.0:
		return {}
	var index: int = int(floor(
		(local_time + INTRO_EPSILON) / SPLASH_FLICKER_STEP_SECONDS
	))
	if index < 0 or index >= 21:
		return {}
	var position_index: int = 0
	var phase_index: int = index
	if index >= SPLASH_FLICKER_TRACK_STEPS:
		position_index = 1
		phase_index = index - SPLASH_FLICKER_TRACK_STEPS
	if phase_index >= SPLASH_FLICKER_IDS.size():
		return {}
	return {
		"id": SPLASH_FLICKER_IDS[phase_index],
		"position": SPLASH_FLICKER_POSITIONS[position_index],
	}


func _flicker_texture(frame_id: int) -> Texture2D:
	if frame_id <= 0 or _pack == null:
		return null
	if _flicker_textures.has(frame_id):
		return _flicker_textures[frame_id] as Texture2D
	var texture: Texture2D = _pack.load_resource_texture(frame_id)
	_flicker_textures[frame_id] = texture
	return texture


## Intro (§3.1): os quadros 1600 (48x49) são desenhados inteiros no centro
## medido; o preto do bitmap é o mesmo fundo da fase. No cartaz da ACME a
## fachada 2201/2301/2401/2501 vai em `(30,32)` com as duas linhas `narrow`.
func _draw_intro() -> void:
	if _intro_phase == INTRO_PHASE_POSTER:
		_draw_intro_poster()
		return
	if _intro_phase != INTRO_PHASE_THIEF and _intro_phase != INTRO_PHASE_COPS:
		return
	if _intro_frame_id == 0:
		return
	var texture_value: Variant = _intro_textures.get(_intro_frame_id, null)
	if texture_value == null:
		return
	draw_texture_rect(
		texture_value as Texture2D,
		intro_sprite_rect(_intro_phase, _intro_phase_time),
		false
	)


## Cartaz da ACME (§3.1): a fachada no retângulo medido e as linhas do EXE
## acima/abaixo, na fonte `narrow` e centradas em x=159,5.
func _draw_intro_poster() -> void:
	if _intro_facade_texture != null:
		draw_texture_rect(_intro_facade_texture, INTRO_FACADE_RECT, false)
	var top_text: String = _string("intro_caper")
	var bottom_text: String = _string("intro_crack")
	_center_narrow_line(top_text, INTRO_POSTER_CENTER_X, INTRO_POSTER_TOP_Y, WHITE)
	_center_narrow_line(bottom_text, INTRO_POSTER_CENTER_X, INTRO_POSTER_BOTTOM_Y, WHITE)


func _draw_title() -> void:
	if _title_texture != null:
		draw_texture_rect(_title_texture, Rect2(0, 12, 320, 188), false)


func _draw_sign_on() -> void:
	_draw_sign_on_base()
	var resume_dialog: bool = (
		sign_on_dialog == "resume" or sign_on_dialog == "resume_error"
	)
	if resume_dialog:
		_draw_paper(_paper_lines, false)
	else:
		_draw_paper(_sign_on_lines(), true)
	if sign_on_dialog == "resume":
		_draw_dialog()
		return
	if sign_on_dialog == "resume_error":
		_draw_footer()
		return
	if sign_on_dialog != "":
		_draw_dialog()
		return
	if _touch_mode:
		_draw_touch_keyboard()


func _draw_assignment() -> void:
	_draw_sign_on_base()
	_draw_paper(_paper_lines, false)
	_draw_footer()


## Base comum do sign-on e da atribuição: cabeçalho, arte 1001 no painel
## esquerdo e painel direito preto.
func _draw_sign_on_base() -> void:
	draw_rect(HEADER_FRAME, WHITE, true)
	draw_rect(HEADER_INNER, BLACK, true)
	_center_body_line(_string("headquarters"), HEADER_CENTER_X, 17)
	var header_time: String = ""
	if flow != null:
		header_time = flow.get_header_time_text()
	_center_body_line(header_time, HEADER_CENTER_X, 28)
	draw_rect(LEFT_FRAME, WHITE, true)
	if _desk_texture != null:
		draw_texture_rect(_desk_texture, ART_RECT, false)
	draw_rect(RIGHT_FRAME, WHITE, true)
	draw_rect(RIGHT_INNER, BLACK, true)


## Papel do sign-on/atribuição. O texto cresce para cima a partir de
## `PAPER_BOTTOM`; quando passa de `PAPER_MAX_LINES`, as linhas mais antigas
## saem pelo topo (o papel rola). `show_cursor` desenha o cursor de bloco na
## linha digitada, não na última linha do diálogo.
func _draw_paper(lines: Array, show_cursor: bool) -> void:
	var count: int = lines.size()
	var shown: int = mini(count, PAPER_MAX_LINES)
	var dropped: int = count - shown
	# A última linha fica sempre em PAPER_LAST_LINE_TOP; o papel cresce para
	# cima com uma margem de 11 px até o limite físico em PAPER_TOP_MIN
	# (capturas `probe8/01_signon_ready`, `probe8/02_typed` e `probe4/05_wait`).
	var text_top: int = PAPER_LAST_LINE_TOP - (shown - 1) * PAPER_LINE_STEP
	if shown <= 0:
		text_top = PAPER_LAST_LINE_TOP
	var paper_top: int = maxi(PAPER_TOP_MIN, text_top - PAPER_TOP_MARGIN)
	draw_rect(
		Rect2(PAPER_X, paper_top, PAPER_W, PAPER_BOTTOM - paper_top),
		WHITE,
		true
	)
	# Perfurações laterais do papel, medidas na captura: colunas em x=18..19,
	# x=22 e x=123, com passo de 5 px. O texto (x=24..122) não as toca.
	var hole_y: int = paper_top + 1
	while hole_y < PAPER_BOTTOM - 2:
		draw_rect(Rect2(PAPER_X + 3, hole_y, 2, 2), BLACK, true)
		draw_rect(Rect2(PAPER_X + 7, hole_y, 1, 2), BLACK, true)
		draw_rect(Rect2(PAPER_X + PAPER_W - 1, hole_y, 1, 2), BLACK, true)
		hole_y += 5
	for index: int in range(shown):
		var line: String = str(lines[dropped + index])
		if line.is_empty():
			continue
		if _narrow_font != null:
			_narrow_font.draw_text(
				self,
				Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP),
				line,
				BLACK
			)
		elif _body_font != null:
			_body_font.draw_text(
				self,
				Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP),
				line,
				BLACK
			)
		else:
			_draw_text(line, Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP + 7), 7, BLACK)
	if not show_cursor or flow == null:
		return
	var prompt_lines: int = _wrap_lines(_string("sign_on_prompt")).size()
	var cursor_line: int = prompt_lines - dropped
	if cursor_line < 0 or cursor_line >= shown:
		return
	var typed: String = ""
	if not flow.sign_on_input_fresh:
		typed = flow.detective_name
	if typed.is_empty():
		return
	var measured: int = 0
	if _narrow_font != null:
		measured = _narrow_font.measure_line(typed)
	elif _body_font != null:
		measured = _body_font.measure_line(typed)
	_draw_block_cursor(PAPER_TEXT_X + measured, text_top + cursor_line * PAPER_LINE_STEP)


func _draw_block_cursor(x: int, y: int) -> void:
	draw_rect(Rect2(x + 1, y + 1, 4, 7), BLACK, true)
	draw_rect(Rect2(x + 2, y + 2, 2, 5), WHITE, true)


func _draw_footer() -> void:
	_center_narrow_line(_string("footer_continue_line1"), FOOTER_CENTER_X, FOOTER_LINE1_Y)
	_center_narrow_line(_string("footer_continue_line2"), FOOTER_CENTER_X, FOOTER_LINE2_Y)


func _center_narrow_line(
	text: String, center_x: float, top: int, color: Color = TEXT
) -> void:
	if text.is_empty():
		return
	if _narrow_font != null:
		var measured: float = float(_narrow_font.measure_line(text))
		_narrow_font.draw_text(
			self,
			Vector2(center_x - measured * 0.5, float(top)),
			text,
			color
		)
		return
	_center_body_line_color(text, center_x, top, color)


func _draw_dialog() -> void:
	# Só o Yes tem a sombra: ele é o botão padrão do original (Return escolhe
	# Yes). O No é uma moldura preta simples (captura probe29/no_02_prompt).
	_draw_dialog_button(DIALOG_YES_RECT, "Yes", true)
	_draw_dialog_button(DIALOG_NO_RECT, "No", false)


func _draw_dialog_button(rect: Rect2, label: String, with_shadow: bool = false) -> void:
	# Sombra cinza 2 px à direita/1 abaixo, moldura preta e interior amarelo
	# (capturas 1990). O primeiro caractere é o acelerador vermelho; o resto do
	# rótulo é preto.
	if with_shadow:
		draw_rect(
			Rect2(rect.position + Vector2(2, 1), rect.size), DIALOG_SHADOW, true
		)
	draw_rect(rect, BLACK, true)
	draw_rect(
		Rect2(rect.position + Vector2(1, 1), rect.size - Vector2(2, 2)),
		DIALOG_YELLOW,
		true
	)
	var measured: int = 0
	if _body_font != null:
		measured = _body_font.measure_line(label)
	else:
		measured = label.length() * 7
	var x: float = rect.position.x + (rect.size.x - float(measured)) * 0.5
	var y: float = rect.position.y + 2.0
	if _body_font != null:
		if label.is_empty():
			return
		var first: String = label.substr(0, 1)
		var rest: String = label.substr(1)
		_body_font.draw_text(self, Vector2(x, y), first, DIALOG_RED)
		_body_font.draw_text(
			self, Vector2(x + float(_body_font.advance_of_char(first)), y), rest, BLACK
		)
	else:
		_draw_text(label, Vector2(x, y + 7.0), 7, DIALOG_RED)


## Caixa de mensagem de Options > Joystick (G6), identica nas telas de título,
## sign-on e cidade (`probe35`): moldura preta 1 px `(79,49)-(240,95)`, interior
## branco, texto `body` em `x=84` (topos 53/63) e o botão Ok `(180,78)` com a
## sombra do Yes/No. O texto e o "Ok" vêm do EXE (`options_strings.json`).
func _draw_joystick_dialog() -> void:
	draw_rect(JOYSTICK_DIALOG_FRAME, BLACK, true)
	draw_rect(JOYSTICK_DIALOG_PANEL, JOYSTICK_PANEL_COLOR, true)
	var message: String = _options_string("joystick_error")
	if _body_font != null and not message.is_empty():
		var lines: PackedStringArray = _body_font.wrap_text(
			message, JOYSTICK_TEXT_WIDTH
		)
		for index: int in range(mini(lines.size(), 3)):
			_body_font.draw_text(
				self,
				Vector2(
					float(JOYSTICK_TEXT_X),
					float(JOYSTICK_TEXT_FIRST_TOP + index * JOYSTICK_TEXT_STEP)
				),
				lines[index],
				BLACK
			)
	var label: String = _options_string("ok")
	_draw_dialog_button(JOYSTICK_OK_RECT, label if not label.is_empty() else "Ok", true)


func _sign_on_lines() -> Array:
	var lines: Array = []
	lines.append_array(_wrap_lines(_string("sign_on_prompt")))
	if flow != null and not flow.sign_on_input_fresh and not flow.detective_name.is_empty():
		lines.append(flow.detective_name)
	if sign_on_dialog == "new_here":
		# Captura `probe4/05_wait`: parágrafo em branco depois do nome, aviso,
		# outro parágrafo em branco e a pergunta com o `(Y/N)`.
		lines.append("")
		lines.append_array(_wrap_lines(_string("sign_on_no_record")))
		lines.append("")
		lines.append_array(_wrap_lines(_string("sign_on_new_here")))
		lines.append(_string("sign_on_yes_no"))
	return lines


func _wrap_lines(raw: String) -> Array:
	var result: Array = []
	if raw.is_empty():
		return result
	if _narrow_font != null:
		for line: String in _narrow_font.wrap_text(raw, PAPER_TEXT_WIDTH):
			result.append(line)
		return result
	if _body_font != null:
		for line: String in _body_font.wrap_text(raw, PAPER_TEXT_WIDTH):
			result.append(line)
		return result
	for part: String in raw.replace("\r", "\n").split("\n", true):
		result.append(part)
	return result


func _draw_city() -> void:
	# Transição de investigação (FUN_1000_2edd): a arma cobre o painel direito
	# enquanto o resto da cidade continua desenhado; o resultado (inclusive o
	# desfecho) só aparece quando a animação termina.
	if _chase_active:
		_draw_city_base(true, false)
		_draw_investigation_animation()
		return
	if flow != null and flow.screen == FlowScript.Screen.OUTCOME:
		_draw_outcome()
		return
	if flow != null and flow.screen == FlowScript.Screen.NEXT_CASE:
		_draw_next_case()
		return
	_draw_city_base()
	var overlay: String = get_city_overlay()
	if overlay == "travel":
		_draw_travel()
		return
	if overlay == "warrant":
		_draw_warrant()
		return
	# A lista de conexões sobe sobre o cabeçalho e o topo da ilustração; no
	# 1986 ela fica no meio da tela (§3.5).
	if get_connections_visible():
		_draw_connections()
	# O Investigate é modal e cobre inclusive o topo dos botões (§3.6).
	if _query_open():
		_draw_query()


## Chrome da cidade: cabeçalho, ilustração, painel direito e os 4 botões. A
## Viagem e o Computador desenham por cima deste base (§3.8/§3.9).
func _draw_city_base(draw_buttons: bool = true, draw_panel: bool = true) -> void:
	draw_rect(Rect2(1, 12, 145, 29), WHITE, true)
	draw_rect(Rect2(3, 14, 141, 25), BLACK, true)
	# SEE esconde a data: o cabeçalho mostra só o nome da cidade (§3.5).
	_center_body_line(_city_name, 73.0, 18)
	if not get_connections_visible():
		var header_time: String = ""
		if flow != null:
			header_time = flow.get_header_time_text()
		else:
			header_time = "Monday, 9 a.m."
		_center_body_line(header_time, 73.0, 28)
	draw_rect(Rect2(1, 43, 145, 155), WHITE, true)
	draw_rect(Rect2(3, 45, 141, 151), BLACK, true)
	if _city_texture != null:
		draw_texture_rect(_city_texture, Rect2(4, 46, 138, 149), false)
	draw_rect(Rect2(149, 13, 170, 155), WHITE, true)
	draw_rect(Rect2(152, 16, 162, 148), BLACK, true)
	if draw_panel:
		_draw_city_panel()
	if not draw_buttons:
		return
	for index: int in range(BUTTONS.size()):
		_draw_button(index)


## Painel direito da cidade: descrição, testemunha ou suspeito.
func _draw_city_panel() -> void:
	if _city_panel == "witness":
		_draw_witness()
		return
	if _city_panel == "suspect":
		_draw_suspect()
		return
	if _body_font != null:
		var description_lines: PackedStringArray = _body_font.wrap_text(
			_city_description, 152
		)
		for index: int in range(description_lines.size()):
			_body_font.draw_text(
				self,
				Vector2(156, 20 + index * _body_font.line_height),
				description_lines[index],
				TEXT
			)
	else:
		_draw_wrapped(_city_description, Vector2(156, 20), 152.0, 8)


## Viagem (§3.9): a ilustração da cidade é apagada, a lista de destinos ocupa
## o cabeçalho esquerdo e o mapa 1003 cobre o miolo; a descrição do painel
## direito e os 4 botões continuam visíveis nas bordas.
func _draw_travel() -> void:
	if flow == null:
		return
	draw_rect(Rect2(4, 46, 138, 149), BLACK, true)
	_draw_travel_list()
	_draw_travel_map()


## Lista de destinos: moldura `(8,28)-(135,33+11n)`, barra de foco branca
## `(11,31+11i)-(132,41+11i)`, texto `body` centrado em `x=72`, topo `32+11i`.
func _draw_travel_list() -> void:
	var entries: Array = flow.get_travel_entries()
	var count: int = entries.size()
	if count <= 0:
		return
	draw_rect(travel_box_rect(count), WHITE, true)
	draw_rect(travel_interior_rect(count), BLACK, true)
	var focused: int = clampi(flow.travel_index, 0, count - 1)
	for index: int in range(count):
		if index == focused:
			draw_rect(travel_bar_rect(index), WHITE, true)
		var name: String = str((entries[index] as Dictionary).get("name", ""))
		var color: Color = BLACK if index == focused else WHITE
		_center_body_line_color(
			name, TRAVEL_CENTER_X, TRAVEL_TEXT_FIRST_TOP + index * TRAVEL_LINE_STEP, color
		)


## Mapa 1003 na moldura `(8,83)-(311,193)` com a imagem em `(10,85)`. Só a
## cidade atual e os destinos recebem marcador e rótulo (capturas
## `probe9/03_depart` e `probe12/03_return`; o resto do mapa fica limpo).
func _draw_travel_map() -> void:
	draw_rect(TRAVEL_MAP_FRAME, WHITE, true)
	if _map_texture != null:
		draw_texture_rect(_map_texture, TRAVEL_MAP_IMAGE, false)
	# A borda direita do painel no base do item 20 é mais larga que a captura;
	# a faixa que o mapa cobre é preenchida de preto como no original.
	draw_rect(Rect2(312, 83, 7, 111), BLACK, true)
	if flow == null or _pack == null:
		return
	if flow.city_stem.is_valid_int():
		var current: Dictionary = _pack.find_city(int(flow.city_stem))
		if not current.is_empty():
			_draw_map_city(str(current.get("name", "")), current.get("map", {}), true)
	for entry_value: Variant in flow.get_travel_entries():
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var stem: String = str(entry.get("stem", ""))
		if not stem.is_valid_int():
			continue
		var city: Dictionary = _pack.find_city(int(stem))
		if city.is_empty():
			continue
		_draw_map_city(str(city.get("name", "")), city.get("map", {}), false)


## Marcador 4x4 e rótulo em caixa alta na fonte `small` com contorno preto. A
## cidade atual é branca; os destinos são amarelos.
func _draw_map_city(name: String, map: Dictionary, current: bool) -> void:
	if name.is_empty() or map.is_empty():
		return
	var point: Vector2i = Vector2i(int(map.get("x", 0)), int(map.get("y", 0)))
	var marker: Rect2 = map_marker_rect(point)
	var marker_screen: Vector2 = marker.position + TRAVEL_MAP_CENTER
	draw_rect(Rect2(marker_screen, marker.size), BLACK, true)
	var fill: Color = WHITE if current else UI_YELLOW
	draw_rect(
		Rect2(marker_screen + Vector2(1, 1), Vector2(2, 2)), fill, true
	)
	var text: String = name.to_upper()
	var width: int = 0
	if _small_font != null:
		width = _small_font.measure_line(text)
	else:
		width = 5 * text.length()
	var origin: Vector2i = map_label_origin(point, width)
	var position: Vector2 = Vector2(
		float(origin.x) + TRAVEL_MAP_CENTER.x,
		float(origin.y) + TRAVEL_MAP_CENTER.y
	)
	var color: Color = WHITE if current else UI_YELLOW
	_draw_small_outlined(text, position, color)


## Texto da fonte `small` com contorno preto de 1 px (8 vizinhos), como os
## rótulos do mapa na captura.
func _draw_small_outlined(text: String, position: Vector2, color: Color) -> void:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			_draw_small_top(text, position + Vector2(dx, dy), BLACK)
	_draw_small_top(text, position, color)


## Computador de mandados (§3.8): arte 1001 à esquerda com READY./resultado no
## papel e arte 1002 à direita com o formulário de 5 atributos + COMPUTE. O
## cabeçalho, a descrição e os botões do base continuam nas bordas.
func _draw_warrant() -> void:
	if flow == null:
		return
	if _desk_texture != null:
		draw_texture_rect(_desk_texture, Rect2(4, 46, 138, 149), false)
	if _monitor_texture != null:
		draw_texture_rect(_monitor_texture, MONITOR_ART, false)
	_draw_printer()
	_draw_warrant_form()


## Papel da impressora: READY. e o resultado do `GameFlow`, alinhados por baixo
## em `y=128` e crescendo para cima (mesmo modelo do papel do sign-on). O
## resultado do COMPUTE não tem captura; a posição no papel vem do decompilado
## (`FUN_0000_df8f` imprime READY. e `FUN_0000_e001` os avisos) e é a lacuna
## registrada no BACKLOG.
func _draw_printer() -> void:
	var lines: Array = get_warrant_transcript_lines()
	if lines.is_empty():
		lines.append("")
	var count: int = maxi(lines.size(), 1)
	var shown: int = mini(count, PRINTER_MAX_LINES)
	var dropped: int = count - shown
	var text_top: int = PRINTER_LAST_LINE_TOP - (shown - 1) * PRINTER_LINE_STEP
	var paper_top: int = maxi(47, text_top - 11)
	draw_rect(
		Rect2(
			PRINTER_PAPER_X,
			paper_top,
			PRINTER_PAPER_W,
			PRINTER_PAPER_BOTTOM - paper_top
		),
		WHITE,
		true
	)
	# Guias contínuas em x=22/x=123 e perfurações x=18..19/x=126..127.
	draw_rect(Rect2(22, paper_top, 1, PRINTER_PAPER_BOTTOM - paper_top), BLACK, true)
	draw_rect(Rect2(123, paper_top, 1, PRINTER_PAPER_BOTTOM - paper_top), BLACK, true)
	var hole_y: int = paper_top + 2
	while hole_y < PRINTER_PAPER_BOTTOM - 1:
		draw_rect(Rect2(18, hole_y, 2, 2), BLACK, true)
		draw_rect(Rect2(126, hole_y, 2, 2), BLACK, true)
		hole_y += 5
	for index: int in range(shown):
		var line: String = str(lines[dropped + index])
		if line.is_empty():
			continue
		var position: Vector2 = Vector2(
			READY_TEXT_X, float(text_top + index * PRINTER_LINE_STEP)
		)
		if _narrow_font != null:
			_narrow_font.draw_text(self, position, line, BLACK)
		else:
			_draw_text(line, position + Vector2(0, 7), 7, BLACK)


## Formulário no monitor: 6 linhas (SEX..VEHICLE + COMPUTE), rótulo em `x=174`,
## valor em `x=228`, barra branca na linha focada e texto azul nela; fora do
## foco, rótulo e valor são amarelos.
func _draw_warrant_form() -> void:
	if flow == null:
		return
	for index: int in range(6):
		var focused: bool = flow.warrant_field_index == index
		if focused:
			draw_rect(warrant_bar_rect(index), WHITE, true)
		var color: Color = UI_BLUE if focused else UI_YELLOW
		var top: int = warrant_row_top(index)
		if index < 5:
			var label: String = flow.get_warrant_field_label(index) + ":"
			_body_font_top(label, Vector2(WARRANT_LABEL_X, float(top)), color)
			var value: String = flow.get_warrant_field_text(index)
			if not value.is_empty():
				# O valor usa a fonte `narrow` (5 px): em `10_warrant`,
				# "brown" mede 26 px e o 'b' tem 1 px na primeira coluna.
				if _narrow_font != null:
					_narrow_font.draw_text(
						self, Vector2(WARRANT_VALUE_X, float(top)), value, color
					)
				else:
					_body_font_top(
						value, Vector2(WARRANT_VALUE_X, float(top)), color
					)
		else:
			_body_font_top(
				get_computer_string("compute"),
				Vector2(WARRANT_LABEL_X, float(top)),
				color
			)


## SEE/HIDE: caixa branca `(8,28)-(135,33+11n)` com interior preto e uma linha
## por conexão do `flow`, centrada em `x=72`, primeira em `y=32`, passo 11.
func _draw_connections() -> void:
	if flow == null:
		return
	var connections: Array = flow.get_connections()
	var count: int = connections.size()
	if count <= 0:
		return
	draw_rect(
		Rect2(SEE_BOX_X, SEE_BOX_TOP, SEE_BOX_W, 6 + SEE_LINE_STEP * count),
		WHITE,
		true
	)
	draw_rect(
		Rect2(SEE_BOX_X + 2, SEE_BOX_TOP + 2, SEE_BOX_W - 4, 2 + SEE_LINE_STEP * count),
		BLACK,
		true
	)
	for index: int in range(count):
		var name: String = str((connections[index] as Dictionary).get("name", ""))
		_center_body_line(
			name, SEE_CENTER_X, SEE_LINE_FIRST_TOP + index * SEE_LINE_STEP
		)


## Investigate: popup modal `(69,70)-(250,177)` com três ícones 1200 e três
## linhas; a linha focada ganha barra branca com texto preto.
func _draw_query() -> void:
	if flow == null:
		return
	draw_rect(QUERY_FRAME, WHITE, true)
	draw_rect(QUERY_INNER, BLACK, true)
	var count: int = mini(flow.get_clue_count(), 3)
	for index: int in range(count):
		var category: int = flow.get_clue_category(index)
		if category >= 1 and category <= 12:
			var icon: Texture2D = _pack.load_resource_texture(1200 + category)
			if icon != null:
				draw_texture_rect(icon, _query_icon_rect(index), false)
		var top: int = QUERY_LINE_FIRST_TOP + index * QUERY_LINE_STEP
		var label: String = flow.get_clue_location(index)
		var measured: int = 0
		if _body_font != null:
			measured = _body_font.measure_line(label)
		var x: float = QUERY_CENTER_X - float(measured) * 0.5
		if index == flow.map_index:
			draw_rect(
				Rect2(QUERY_BAR.position.x, float(top - 1), QUERY_BAR.size.x, QUERY_BAR.size.y),
				WHITE,
				true
			)
			_body_font_draw(label, Vector2(x, float(top)), BLACK)
		else:
			_body_font_draw(label, Vector2(x, float(top)), TEXT)


## Testemunha: retrato 1100 à esquerda, balão branco com a fala em `narrow` e o
## papel/cargo em `small`. A fala vem de `flow.get_clue_text` (tabelas 1990); o
## cargo é a primeira linha do texto ("Role:\r...").
##
## O balão acompanha o número de linhas: `FUN_1000_27da` mantém a base fixa e
## sobe `6 + 10*n` pixels, desenhando todas as linhas (sem rolar nem cortar).
## O caso de 6 linhas é o da captura; a fórmula cobre a fala longa.
func _draw_witness() -> void:
	if flow == null or _pack == null:
		return
	var clue_index: int = clampi(flow.map_index, 0, maxi(flow.get_clue_count() - 1, 0))
	var category: int = flow.get_clue_category(clue_index)
	var clue_text: String = flow.get_clue_text(clue_index)
	var role: String = ""
	var speech: String = clue_text
	var split: PackedStringArray = clue_text.split("\r", true)
	if split.size() > 1 and split[0].ends_with(":"):
		role = split[0].substr(0, split[0].length() - 1)
		var speech_parts: PackedStringArray = split.slice(1)
		speech = "\r".join(speech_parts)
	var role_index: int = flow.get_clue_role_index(clue_index)
	var portrait_id: int = witness_portrait_id_for(category, role_index)
	var portrait: Texture2D = _pack.load_resource_texture(portrait_id)
	if portrait != null:
		draw_texture_rect(
			portrait,
			Rect2(WITNESS_PORTRAIT_X, WITNESS_PORTRAIT_Y, 34, 54),
			false
		)
	var lines: PackedStringArray = PackedStringArray()
	var bubble_font: BitmapFont1990Script = _narrow_font
	if bubble_font == null:
		bubble_font = _body_font
	if bubble_font != null:
		lines = bubble_font.wrap_text(speech, WITNESS_TEXT_WIDTH)
	var balloon: Rect2 = witness_balloon_rect(lines.size())
	_draw_rounded_rect(balloon, 6, WHITE)
	if bubble_font != null:
		var first_top: int = int(balloon.position.y) + 4
		for index: int in range(lines.size()):
			bubble_font.draw_text(
				self,
				Vector2(WITNESS_TEXT_X, float(first_top + index * WITNESS_TEXT_STEP)),
				lines[index],
				BLACK
			)
	if not role.is_empty() and _small_font != null:
		_small_font.draw_text(
			self,
			Vector2(WITNESS_ROLE_X, WITNESS_ROLE_Y),
			role.to_upper(),
			WHITE
		)


## Altura do balão para `line_count` linhas: `6 + 10*n` (cabeçalho + passo).
## Igual ao `FUN_1000_27da`; n=6 reproduz os 66 px da captura.
static func witness_balloon_height(line_count: int) -> int:
	return WITNESS_BALLOON_HEAD + WITNESS_TEXT_STEP * maxi(line_count, 0)


## Retângulo do balão: largura fixa, base fixa em `y=146` e topo subindo com o
## número de linhas. O n=6 devolve exatamente `(202,80,108,66)`.
static func witness_balloon_rect(line_count: int) -> Rect2:
	var height: int = witness_balloon_height(line_count)
	return Rect2(
		WITNESS_BALLOON.position.x,
		float(WITNESS_BALLOON_BOTTOM - height),
		WITNESS_BALLOON.size.x,
		float(height)
	)


## Suspeito visto: corpo 1400 com a base no rodapé do painel, centrado em
## `x=207` (CARMEN12 usa o 1407 de 46x42 em `(184,122)`). O índice do suspeito
## não escolhe o corpo: o grupo 1400 é um personagem só, em poses; ver a nota
## de `SUSPECT_BODY_ID`.
func _draw_suspect() -> void:
	if flow == null or _pack == null:
		return
	var body_id: int = suspect_body_id_for(flow.suspect_index)
	var body: Texture2D = _pack.load_resource_texture(body_id)
	if body == null:
		return
	var resource: Dictionary = _pack.find_resource(body_id)
	var width: int = int(resource.get("width", 46))
	var height: int = int(resource.get("height", 42))
	var x: float = CITY_PANEL_CENTER_X - float(width) * 0.5
	var y: float = float(CITY_PANEL_BOTTOM - height + 1)
	draw_texture_rect(body, Rect2(Vector2(x, y), Vector2(width, height)), false)


## Transição de investigação (FUN_1000_2edd): arma do grupo 1500 cruzando o
## painel e, conforme o ramo, o corpo 1407 parado ou as poses 1410-1417 da
## fuga. O resultado em si é desenhado pelo caminho normal depois que
## `advance_investigation_animation` encerra a transição.
func _draw_investigation_animation() -> void:
	draw_rect(RIGHT_INNER, BLACK, true)
	var elapsed_ticks: int = int(floor(_chase_elapsed / ANIMATION_TICK_SECONDS))
	var loop_ticks: int = _chase_steps * INVESTIGATE_WEAPON_STEP_TICKS
	if elapsed_ticks < loop_ticks:
		# O laço direto desenha um sprite inline de `DS:0x15fe` (4x3) que o
		# port ainda não reproduz; o popup fecha ao fim do laço.
		return
	var after_loop: int = elapsed_ticks - loop_ticks
	if after_loop < INVESTIGATE_SCRIPT_GAP_TICKS:
		return
	var script_ticks: int = after_loop - INVESTIGATE_SCRIPT_GAP_TICKS
	if _is_suspect_hold():
		_draw_investigation_weapon_script(script_ticks)
	elif _chase_run_frames:
		_draw_investigation_escape_script(script_ticks)


## Script de arma (`0x0000`/`0x0036`/`0x0094`) depois do laço direto:
## sequência de quadros a 60 Hz, deslocamento horizontal por tick e a "bala"
## 1508 na camada 1 do script 1505-1508.
func _draw_investigation_weapon_script(script_ticks: int) -> void:
	var total: int = weapon_script_ticks(_chase_weapon_set)
	if script_ticks >= total + INVESTIGATE_SCRIPT_GAP_TICKS:
		_draw_chase_body(SUSPECT_BODY_ID, 0.0)
		return
	if script_ticks >= total:
		return
	var sequence: Array = weapon_script_sequence(_chase_weapon_set)
	var frame_id: int = script_frame_at(sequence, script_ticks)
	var texture: Texture2D = _chase_texture(frame_id)
	if texture != null:
		var size: Vector2 = texture.get_size()
		var velocity: float = WEAPON_SCRIPT_VELOCITY[
			clampi(_chase_weapon_set, 0, WEAPON_SCRIPT_VELOCITY.size() - 1)
		]
		var start_x: float = (
			RIGHT_INNER.position.x + RIGHT_INNER.size.x
			if velocity < 0.0 else RIGHT_INNER.position.x - size.x
		)
		draw_texture_rect(
			texture,
			Rect2(
				Vector2(
					start_x + velocity * float(script_ticks),
					float(INVESTIGATE_WEAPON_Y_CENTER) - size.y * 0.5
				),
				size
			),
			false
		)
	# Camada 1 do script 1505-1508: a bala 1508 varre a +4 px/tick.
	if _chase_weapon_set == 1 and script_ticks >= 57:
		var bullet: Texture2D = _chase_texture(1508)
		if bullet != null:
			var bullet_size: Vector2 = bullet.get_size()
			draw_texture_rect(
				bullet,
				Rect2(
					Vector2(
						RIGHT_INNER.position.x + 50.0
							+ 4.0 * float(script_ticks - 57),
						float(INVESTIGATE_WEAPON_Y_CENTER)
							- bullet_size.y * 0.5
					),
					bullet_size
				),
				false
			)


## Script de fuga (`0x01d7`/`0x0228`/`0x0258`): sequência de poses a 60 Hz.
func _draw_investigation_escape_script(script_ticks: int) -> void:
	var total: int = escape_script_ticks(_chase_run_variant)
	if script_ticks >= total:
		return
	var sequence: Array = escape_script_sequence(_chase_run_variant)
	var frame_id: int = script_frame_at(sequence, script_ticks)
	var velocity: float = 2.0 if _chase_run_variant == 1 else (
		-2.0 if _chase_run_variant == 2 else 0.0
	)
	_draw_chase_body(frame_id, velocity * float(script_ticks))


## Corpo/pose 1400 com a base no rodapé do painel (mesmo lugar do suspeito
## estático) deslocado `dx` pixels para a direita.
func _draw_chase_body(frame_id: int, dx: float) -> void:
	var texture: Texture2D = _chase_texture(frame_id)
	if texture == null:
		return
	var size: Vector2 = texture.get_size()
	var x: float = CITY_PANEL_CENTER_X - size.x * 0.5 + dx
	var y: float = float(CITY_PANEL_BOTTOM) - size.y + 1.0
	draw_texture_rect(texture, Rect2(Vector2(x, y), size), false)


## Textura do grupo 1500/1400 carregada sob demanda e guardada para os quadros
## seguintes da mesma transição.
func _chase_texture(frame_id: int) -> Texture2D:
	if frame_id <= 0 or _pack == null:
		return null
	if _chase_textures.has(frame_id):
		return _chase_textures[frame_id] as Texture2D
	var texture: Texture2D = _pack.load_resource_texture(frame_id)
	_chase_textures[frame_id] = texture
	return texture


## Corpo/pose fixo da tela de suspeito visto. A captura estática (`CARMEN12`)
## e a captura viva de Singapore casam pixel a pixel com o 1407 na posição
## `(184,122)`; nenhuma das 10 fichas de suspeito muda o corpo. `[unk]` fica
## apenas a pose dos quadros intermediários da animação de fuga, que não é a
## tela estática.
static func suspect_body_id_for(_suspect_index: int) -> int:
	return SUSPECT_BODY_ID


## Passos da arma na transição de investigação: `0x12edd.c:99-104` usa 6 quando
## o item confirmado é o segundo (`local_12 == 2`) e 7 nos demais.
static func investigation_weapon_steps(location_index: int) -> int:
	return 6 if location_index == 1 else 7


## Faixa de arma (0..2) derivada do caso, sem consumir RNG no desenho. O
## original sorteia com `rng(2)` (`0x12edd.c:159`); a escolha é só de
## apresentação, então o port a fixa por `location_index` + `suspect_index`.
static func investigation_weapon_set(location_index: int, suspect_index: int) -> int:
	var total: int = maxi(location_index, 0) + maxi(suspect_index, 0)
	return total % INVESTIGATE_WEAPON_SETS.size()


## Quadro da arma no passo `step`: duas poses alternadas da faixa (a tabela
## `DS:0x15fe` tem duas entradas por item, ambas iguais na faixa de 4 quadros).
static func investigation_weapon_frame_id(weapon_set: int, step: int) -> int:
	var frames_value: Variant = INVESTIGATE_WEAPON_SETS[
		clampi(weapon_set, 0, INVESTIGATE_WEAPON_SETS.size() - 1)
	]
	var frames: Array = frames_value as Array
	if frames.is_empty():
		return 0
	return int(frames[posmod(step, 2) % frames.size()])


## Retângulo da arma no passo `step`: entra pela borda esquerda do painel
## direito e sai pela direita, com o centro vertical em
## `INVESTIGATE_WEAPON_Y_CENTER` (captura `probe28_suspect/03_frames_*`). O
## jitter de ±2 px por passo vem de `DS:0x2720/0x2722`, 6 registros (x,y)
## indexados por `2*local_4 + paridade` (`0x12edd.c:112-117`).
static func investigation_weapon_rect(
	step: int, steps: int, width: int, height: int, location_index: int = 0
) -> Rect2:
	var safe_steps: int = maxi(steps, 1)
	var index: int = clampi(step, 0, safe_steps - 1)
	var start_x: float = float(RIGHT_INNER.position.x - width)
	var end_x: float = float(
		RIGHT_INNER.position.x + RIGHT_INNER.size.x
		- INVESTIGATE_WEAPON_END_INSET - width
	)
	var t: float = 0.0 if safe_steps == 1 else float(index) / float(safe_steps - 1)
	var y: float = float(INVESTIGATE_WEAPON_Y_CENTER) - float(height) * 0.5
	var jitter: Vector2i = investigation_weapon_jitter(
		location_index, (safe_steps - index) & 1
	)
	return Rect2(
		start_x + (end_x - start_x) * t + float(jitter.x),
		y + float(jitter.y),
		float(width),
		float(height)
	)


## Jitter (x,y) da tabela `DS:0x2720/0x2722` (arquivo `0x1BE10`):
## `(0,2) (1,0) (0,-2) (0,2) (0,-2) (1,0)`.
static func investigation_weapon_jitter(location_index: int, parity: int) -> Vector2i:
	var index: int = clampi(location_index, 0, 2) * 2 + clampi(parity, 0, 1)
	var table: Array = [
		Vector2i(0, 2),
		Vector2i(1, 0),
		Vector2i(0, -2),
		Vector2i(0, 2),
		Vector2i(0, -2),
		Vector2i(1, 0),
	]
	return table[index] as Vector2i


## Quadro da fuga do suspeito na faixa escolhida por `rng(2)`: 1401-1404,
## 1405-1409 ou 1410-1417 (ui-layout §3.7; item 27 expõe `escape_pose`).
static func investigation_run_frame_id(frame_index: int, variant: int = 2) -> int:
	var run_range: Vector2i = SUSPECT_RUN_RANGES[
		clampi(variant, 0, SUSPECT_RUN_RANGES.size() - 1)
	] as Vector2i
	return run_range.x + clampi(frame_index, 0, run_range.y - run_range.x)


## Três retratos por categoria (36 no grupo 1100). A captura de Airport mostra
## o papel "BAGGAGE CLERK" (3.º papel de Airport, índice 2) e o retrato 1118 =
## 1101 + (6-1)*3 + 2: a variante acompanha o índice do papel escolhido pelo
## motor. A tabela de papéis 1990 vem do `clue_strings.json`.
static func witness_portrait_id_for(category: int, role_index: int) -> int:
	var safe_category: int = clampi(category, 1, 12)
	var safe_role: int = clampi(role_index, 0, 2)
	return 1101 + (safe_category - 1) * 3 + safe_role


## Retângulo branco com cantos arredondados (o balão da testemunha).
func _draw_rounded_rect(rect: Rect2, radius: int, color: Color) -> void:
	var safe_radius: int = clampi(radius, 0, int(rect.size.y * 0.5))
	for row: int in range(int(rect.size.y)):
		var inset: int = 0
		if row < safe_radius:
			var dy: int = safe_radius - row
			inset = safe_radius - int(sqrt(float(safe_radius * safe_radius - dy * dy)))
		elif row >= int(rect.size.y) - safe_radius:
			var dy: int = row - (int(rect.size.y) - safe_radius) + 1
			inset = safe_radius - int(sqrt(float(safe_radius * safe_radius - dy * dy)))
		draw_rect(
			Rect2(rect.position.x + inset, rect.position.y + row, rect.size.x - 2 * inset, 1),
			color,
			true
		)


func _body_font_draw(text: String, position: Vector2, color: Color) -> void:
	if _body_font != null:
		_body_font.draw_text(self, position, text, color)
	else:
		_draw_text(text, Vector2(position.x, position.y + 7), 7, color)


func _draw_button(index: int) -> void:
	var x: int = BUTTON_X[index]
	var rect: Rect2 = Rect2(x, BUTTON_Y, BUTTON_W, BUTTON_H)
	if index == focus_index:
		draw_rect(Rect2(x - 2, BUTTON_Y - 2, BUTTON_W + 4, BUTTON_H + 4), GREEN, true)
	draw_rect(rect, WHITE, true)
	draw_rect(Rect2(x + 1, BUTTON_Y + 1, BUTTON_W - 2, BUTTON_H - 2), BLACK, true)
	# O ícone do grupo 1000 já traz o rótulo SEE/HIDE/DEPART e o desenho do
	# "?"/CRIME; desenhá-lo inteiro evita divergir do original (§6.2, G10).
	var icon_id: int = get_button_icon_id(index)
	var icon_value: Variant = _button_textures.get(icon_id, null)
	if icon_value != null:
		draw_texture_rect(icon_value as Texture2D, button_icon_rect(index), false)


## ---- roster, Hall, dossiê e desfecho (item 22) --------------------------

## Texto da fonte `narrow` com o topo do glifo em `position`.
func _draw_narrow_top(text: String, position: Vector2, color: Color) -> void:
	if _narrow_font != null:
		_narrow_font.draw_text(self, position, text, color)
	else:
		_body_font_top(text, position, color)


## Texto `narrow` alinhado à direita em `right_x`.
func _draw_narrow_right(text: String, right_x: int, top: int, color: Color) -> void:
	var width: int = 0
	if _narrow_font != null:
		width = _narrow_font.measure_line(text)
	elif _body_font != null:
		width = _body_font.measure_line(text)
	_draw_narrow_top(text, Vector2(float(right_x - width), float(top)), color)





## Roster modal (§3.10). Geometria medida em `probe14/05_hall.png`; a primeira
## linha aparece selecionada (barra preta). Scrollbar e botões são desenho da
## moldura: a captura mostra a barra e os rótulos, mas não a navegação interna
## (G7), então o port só fecha por tecla/Esc e Cancel.
func _draw_roster() -> void:
	draw_rect(ROSTER_FRAME, BLACK, true)
	draw_rect(ROSTER_INNER, WHITE, true)
	draw_rect(ROSTER_TITLE_BAR, UI_BLUE, true)
	_center_body_line_color(
		_string("roster_title"), ROSTER_TITLE_CENTER_X, ROSTER_TITLE_TOP, WHITE
	)
	draw_rect(Rect2(ROSTER_INNER.position.x, ROSTER_SEPARATOR_Y, ROSTER_INNER.size.x, 1), BLACK, true)
	_center_body_line_color(_string("roster_name"), ROSTER_NAME_CENTER_X, ROSTER_HEADER_TOP, BLACK)
	_center_body_line_color(_string("roster_rank"), ROSTER_RANK_CENTER_X, ROSTER_HEADER_TOP, BLACK)
	_center_body_line_color(_string("roster_cases"), ROSTER_CASES_CENTER_X, ROSTER_HEADER_TOP, BLACK)
	var records: Array = flow.get_roster_lines() if flow != null else []
	var total: int = records.size()
	if total <= 0:
		_roster_index = 0
		_roster_offset = 0
	else:
		_roster_index = clampi(_roster_index, 0, total - 1)
		_roster_offset = clampi(_roster_offset, 0, _roster_max_offset(total))
	var shown: int = mini(total - _roster_offset, ROSTER_MAX_ROWS)
	for row: int in range(maxi(shown, 0)):
		var index: int = _roster_offset + row
		var record: Dictionary = records[index] as Dictionary
		var top: int = ROSTER_LIST_FIRST_TOP + row * ROSTER_ROW_STEP
		var color: Color = BLACK
		if index == _roster_index:
			draw_rect(
				Rect2(
					ROSTER_SELECTION.position.x,
					float(top - 2),
					ROSTER_SELECTION.size.x,
					ROSTER_SELECTION.size.y
				),
				BLACK,
				true
			)
			color = WHITE
		_draw_narrow_top(
			str(record.get("name", "")), Vector2(float(ROSTER_NAME_X), float(top)), color
		)
		_draw_narrow_right(str(record.get("rank", "")), ROSTER_RANK_RIGHT_X, top, color)
		_draw_narrow_right(str(int(record.get("cases", 0))), ROSTER_CASES_RIGHT_X, top, color)
	_draw_roster_scrollbar(total)
	_draw_modal_button(ROSTER_DELETE_RECT, ROSTER_DELETE_LABEL, ROSTER_DELETE_KEY)
	_draw_modal_button(ROSTER_CANCEL_RECT, ROSTER_CANCEL_LABEL, ROSTER_CANCEL_KEY)


## Topo do polegar branco da scrollbar: acompanha a linha selecionada de 59 a
## 148, proporcional a `index/(count-1)`. Medido em `probe39`/`probe40`
## (índices 0, 1, 3, 4, 6, 11 e 16).
static func roster_scrollbar_top(index: int, count: int) -> int:
	if count <= 1:
		return ROSTER_SCROLL_THUMB_TOP
	var value: int = ROSTER_SCROLL_THUMB_TOP + int(round(
		float(index) * float(ROSTER_SCROLL_THUMB_SLIDE) / float(count - 1)
	))
	return clampi(value, ROSTER_SCROLL_THUMB_TOP, ROSTER_SCROLL_THUMB_MAX_TOP)


func _draw_roster_scrollbar(count: int) -> void:
	# Trilho branco da moldura; o trilho cinza e o polegar branco ficam por
	# cima, como nas capturas (o polegar é branco, não cinza).
	draw_rect(Rect2(290, 51, 15, 111), WHITE, true)
	draw_rect(ROSTER_SCROLL_TROUGH, Color(0.667, 0.667, 0.667), true)
	var thumb_top: int = roster_scrollbar_top(_roster_index, count)
	draw_rect(
		Rect2(290, float(thumb_top), 15, float(ROSTER_SCROLL_THUMB_HEIGHT)),
		Color(1.0, 1.0, 1.0),
		true
	)
	draw_rect(Rect2(305, 51, 1, 111), BLACK, true)
	draw_rect(Rect2(306, 52, 2, 111), Color(0.333, 0.333, 0.333), true)
	draw_colored_polygon(
		PackedVector2Array([Vector2(293, 57), Vector2(297, 52), Vector2(301, 57)]),
		BLACK
	)
	draw_colored_polygon(
		PackedVector2Array([Vector2(293, 156), Vector2(297, 161), Vector2(301, 156)]),
		BLACK
	)


## Botão dos modais (roster e Hall): moldura preta de 1 px, fundo amarelo,
## rótulo em `body` preto no topo `y+2` e o nome da tecla em `small` amarelo
## com contorno preto. Medido em `probe14/05_hall.png` (roster) e
## `probe16/04_hall.png` (Cancel do Hall).
func _draw_modal_button(rect: Rect2, label: String, key_label: String) -> void:
	var label_top: int = int(rect.position.y) + 2
	draw_rect(rect, BLACK, true)
	draw_rect(Rect2(rect.position + Vector2(1, 1), rect.size - Vector2(2, 2)), UI_YELLOW, true)
	var label_width: int = _body_font.measure_line(label) if _body_font != null else 0
	var key_width: int = _small_font.measure_line(key_label) if _small_font != null else 0
	var group_width: int = label_width + MODAL_BUTTON_KEY_GAP + key_width
	var x: float = rect.position.x + (rect.size.x - float(group_width)) * 0.5
	_body_font_top(label, Vector2(x, float(label_top)), BLACK)
	# O nome da tecla é amarelo com contorno preto, como na captura.
	_draw_small_outlined(
		key_label,
		Vector2(x + float(label_width + MODAL_BUTTON_KEY_GAP), float(label_top)),
		UI_YELLOW
	)


## Hall da Fama (§3.11), medido em `probe16/04_hall.png`: o 3001 aparece em
## `(35,30)` recortado em 250 px (o original corta as 8 colunas da direita), a
## barra de título fica acima do recurso e os nomes usam a fonte `small`
## (minúsculas saem como maiúsculas). O fundo do jogo continua visível em volta
## do modal, sem retângulo preto de fundo.
func _draw_hall() -> void:
	_draw_hall_title()
	draw_rect(HALL_SEPARATOR, BLACK, true)
	if _hall_texture != null:
		draw_texture_rect_region(
			_hall_texture, HALL_FRAME, Rect2(Vector2.ZERO, HALL_SOURCE_SIZE)
		)
	else:
		draw_rect(HALL_FRAME, UI_BLUE, true)
	var names: PackedStringArray = (
		flow.get_hall_of_fame_lines() if flow != null else PackedStringArray()
	)
	if names.is_empty():
		var empty_text: String = _string("hall_empty")
		var empty_width: int = (
			_small_font.measure_line(empty_text) if _small_font != null
			else empty_text.length() * 5
		)
		_draw_small_top(
			empty_text,
			Vector2(
				round(HALL_EMPTY_CENTER_X - float(empty_width) * 0.5),
				float(HALL_EMPTY_TOP)
			),
			UI_YELLOW
		)
	else:
		for index: int in range(names.size()):
			_draw_small_top(
				names[index], get_hall_name_position(index, names[index]), UI_YELLOW
			)
	_draw_modal_button(HALL_CANCEL_RECT, HALL_CANCEL_LABEL, HALL_CANCEL_KEY)


## Barra de título do Hall: moldura branca de 1 px em volta da barra azul, com
## plaqueta branca atrás do título preto em `body` (captura probe16).
func _draw_hall_title() -> void:
	draw_rect(HALL_TITLE_BORDER, WHITE, true)
	draw_rect(HALL_TITLE_BAR, UI_BLUE, true)
	var title: String = _string("hall_title")
	var measured: int = _body_font.measure_line(title) if _body_font != null else 0
	var plaque_width: int = measured + HALL_TITLE_PLAQUE_PAD * 2
	draw_rect(
		Rect2(
			round(HALL_TITLE_CENTER_X - float(plaque_width) * 0.5),
			HALL_TITLE_BAR.position.y,
			float(plaque_width),
			HALL_TITLE_BAR.size.y
		),
		WHITE,
		true
	)
	_center_body_line_color(title, HALL_TITLE_CENTER_X, HALL_TITLE_TOP, BLACK)


## Topo da caixa do nome `index` no Hall, em coordenadas da tela. A ordem é por
## coluna: 0 na esquerda/linha 0, 1 na direita/linha 0, 2 na esquerda/linha 1,
## como na captura (Ben, zygy, Hana, Hannah). O `x` centraliza pela largura da
## fonte `small` com divisão inteira, reproduzindo os pixels medidos.
func get_hall_name_position(index: int, name: String) -> Vector2:
	var center_x: int = HALL_LEFT_CENTER_X if index % 2 == 0 else HALL_RIGHT_CENTER_X
	var measured: int = name.length() * 5
	if _small_font != null:
		measured = _small_font.measure_line(name)
	var top: int = HALL_ROW_FIRST_TOP + (index / 2) * HALL_ROW_STEP
	return Vector2(float(center_x - measured / 2), float(top))


## Dossiê (§3.12, G4): card medido em `probe19/01_card` e `probe20/01_card`.
## O painel, a aba do título, o retrato e a posição/rótulo dos oito campos são
## os pixels da captura; os valores vêm de `dossier_strings.json` (registros do
## EXE 1990), não dos atributos do mandado 1986.
func _draw_dossier() -> void:
	# Painel branco com borda preta e a borda clara/escura do canto direito e
	# inferior (o padrão medido é B/W/B/W: 295/296/297/298 e 187/188/189/190).
	draw_rect(DOSSIER_FRAME, BLACK, true)
	draw_rect(DOSSIER_PANEL, WHITE, true)
	draw_rect(Rect2(296, 47, 1, 144), WHITE, true)
	draw_rect(Rect2(297, 47, 1, 144), BLACK, true)
	draw_rect(Rect2(298, 47, 1, 144), WHITE, true)
	draw_rect(Rect2(20, 188, 279, 1), WHITE, true)
	draw_rect(Rect2(20, 189, 279, 1), BLACK, true)
	draw_rect(Rect2(20, 190, 279, 1), WHITE, true)
	# Aba do título: moldura preta e interior branco, aberto para o painel.
	draw_rect(DOSSIER_TITLE_TAB, BLACK, true)
	draw_rect(DOSSIER_TITLE_INNER, WHITE, true)
	var title: String = get_dossier_name().to_upper()
	if _small_font != null and not title.is_empty():
		var title_width: int = _small_font.measure_line(title)
		_small_font.draw_text(
			self,
			Vector2(
				float(DOSSIER_TITLE_CENTER_X - title_width / 2),
				float(DOSSIER_TITLE_TOP)
			),
			title,
			BLACK
		)
	# Retrato 1301..1310 com passe-partout branco de 2 px, moldura preta e
	# sombra deslocada (a borda preta visível à direita tem 3 px no total).
	draw_rect(DOSSIER_PORTRAIT_SHADOW, BLACK, true)
	draw_rect(DOSSIER_PORTRAIT_FRAME, BLACK, true)
	draw_rect(DOSSIER_PORTRAIT_MATTE, WHITE, true)
	if _pack != null:
		var portrait: Texture2D = _pack.load_resource_texture(get_dossier_portrait_id())
		if portrait != null:
			draw_texture_rect(portrait, DOSSIER_PORTRAIT, false)
	# Oito campos: rótulo em `body`, valor em `narrow`. O valor começa depois do
	# rótulo e do espaço; quando quebra, a linha seguinte volta para o `x` do
	# campo, como nas capturas de Occupation/Feature/Other.
	var record: Dictionary = get_dossier_record()
	for field: int in range(DOSSIER_LABELS.size()):
		var label: String = DOSSIER_LABELS[field]
		var top: int = dossier_field_top(field)
		var x: int = dossier_field_x(field)
		_body_font_top(label + ":", Vector2(float(x), float(top)), BLACK)
		var value: String = str(record.get(DOSSIER_RECORD_KEYS[field], ""))
		if value.is_empty():
			continue
		var value_x: int = x
		if _body_font != null:
			value_x = x + _body_font.measure_line(label + ": ")
		var lines: PackedStringArray = _wrap_dossier_value(value, value_x, x)
		for line_index: int in range(lines.size()):
			var line_x: int = value_x if line_index == 0 else x
			_narrow_font_top(
				lines[line_index],
				Vector2(
					float(line_x),
					float(top + line_index * DOSSIER_LINE_STEP)
				),
				BLACK
			)


## Coluna do campo `field` no card (0..5 à direita do retrato; 6 e 7 na
## largura toda).
static func dossier_field_x(field: int) -> int:
	if field >= DOSSIER_FULL_FIRST_FIELD:
		return DOSSIER_FULL_COLUMN_X
	return DOSSIER_RIGHT_COLUMN_X


## Topo da caixa do rótulo do campo `field` (medido nos 10 cards).
static func dossier_field_top(field: int) -> int:
	if field < 0 or field >= DOSSIER_FIELD_TOPS.size():
		return 0
	return DOSSIER_FIELD_TOPS[field]


## Registro 1990 do vilão aberto, lido do pack. Vazio quando o pack é antigo
## (sem `dossier_strings.json`); nesse caso o card desenha só o título/retrato.
func get_dossier_record() -> Dictionary:
	if _pack == null or not _pack.has_dossier_strings():
		return {}
	return _pack.get_dossier_record(_dossier_index)


## Linhas do valor do campo `field` no card aberto, com a mesma quebra da
## captura: a primeira linha começa depois do rótulo e as seguintes voltam para
## o `x` do campo, quebrando antes de `DOSSIER_WRAP_RIGHT`.
func get_dossier_value_lines(field: int) -> PackedStringArray:
	if field < 0 or field >= DOSSIER_LABELS.size():
		return PackedStringArray()
	var record: Dictionary = get_dossier_record()
	if record.is_empty():
		return PackedStringArray()
	var value: String = str(record.get(DOSSIER_RECORD_KEYS[field], ""))
	var x: int = dossier_field_x(field)
	var value_x: int = x
	if _body_font != null:
		value_x = x + _body_font.measure_line(DOSSIER_LABELS[field] + ": ")
	return _wrap_dossier_value(value, value_x, x)


## Quebra gulosa do valor do dossiê. A largura da primeira linha é
## `DOSSIER_WRAP_RIGHT - value_x`; a das seguintes é `DOSSIER_WRAP_RIGHT - x`.
## Espaços repetidos (Nick Brunch tem dois) são preservados como no resto do
## `bitmap_font_1990.gd`.
func _wrap_dossier_value(
	value: String, value_x: int, field_x: int
) -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	if value.is_empty():
		lines.append("")
		return lines
	if _narrow_font == null:
		lines.append(value)
		return lines
	var current: String = ""
	var cap: int = DOSSIER_WRAP_RIGHT - value_x
	var index: int = 0
	var length: int = value.length()
	while index < length:
		var separator_start: int = index
		while index < length and value.unicode_at(index) == 32:
			index += 1
		var word_start: int = index
		while index < length and value.unicode_at(index) != 32:
			index += 1
		var chunk: String = value.substr(separator_start, index - separator_start)
		var word: String = value.substr(word_start, index - word_start)
		if word.is_empty():
			current += chunk
			break
		if current.is_empty():
			current = chunk
		elif _narrow_font.measure_line(current + chunk) >= cap:
			lines.append(current)
			current = word
			cap = DOSSIER_WRAP_RIGHT - field_x
		else:
			current += chunk
	lines.append(current)
	return lines


## Desfecho 1990 (§3.13, G3): layout medido no burst do timeout. O caminho
## 1986 não usa esta tela; o fallback conservador fica para pack antigo sem
## `outcome_strings.json`.
func _draw_outcome() -> void:
	if flow == null:
		return
	if flow.outcome_is_1990():
		_draw_outcome_1990()
		return
	draw_rect(Rect2(0, 12, 320, 188), BLACK, true)
	var page: String = flow.get_outcome_page_text()
	if page == FlowScript.OUTCOME_PAGE_ROSTER:
		_draw_roster()
		_draw_outcome_footer()
		return
	var text_x: int = OUTCOME_NEXT_TEXT_X
	var text_width: int = OUTCOME_NEXT_TEXT_WIDTH
	if flow.outcome_arrest_shown() and _jail_texture != null:
		draw_texture_rect(_jail_texture, OUTCOME_ART, false)
		text_x = OUTCOME_TEXT_X
		text_width = OUTCOME_FALLBACK_TEXT_WIDTH
	_draw_page_text(page, text_x, OUTCOME_TEXT_TOP, text_width)
	_draw_outcome_footer()


## Tela do epílogo 1990: fundo branco, cabeçalho da cidade, mesa/papel 1001 à
## esquerda, jaula 1630 em `(172,30)` e o Yes/No do próximo caso. As linhas do
## papel são os blocos do `GameFlow`, já com a revelação do momento.
func _draw_outcome_1990() -> void:
	# A captura `probe_outcome_burst2/t51_018` tem branco fora dos painéis e do
	# cabeçalho, inclusive na faixa dos botões Yes/No.
	_sync_outcome_print_state()
	draw_rect(Rect2(0, 12, 320, 188), WHITE, true)
	draw_rect(HEADER_FRAME, WHITE, true)
	draw_rect(HEADER_INNER, BLACK, true)
	var city_label: String = _city_name
	if city_label.is_empty():
		city_label = str(flow.city_name)
	_center_body_line(city_label, 73.0, 18)
	_center_body_line(flow.get_header_time_text(), 73.0, 28)
	draw_rect(LEFT_FRAME, WHITE, true)
	draw_rect(Rect2(3, 45, 141, 151), BLACK, true)
	if _desk_texture != null:
		draw_texture_rect(_desk_texture, ART_RECT, false)
	draw_rect(RIGHT_FRAME, WHITE, true)
	draw_rect(RIGHT_INNER, BLACK, true)
	if _jail_texture != null:
		draw_texture_rect(_jail_texture, OUTCOME_JAIL_RECT, false)
	# O ramo de prisão (sucesso/Carmen) mostra o preso algemado (1632) na tela
	# final; o timeout e os ramos de falha mantêm a jaula vazia.
	if _outcome_shows_inmate() and _inmate_cuffed_texture != null:
		draw_texture_rect(_inmate_cuffed_texture, OUTCOME_INMATE_RECT, false)
	if _outcome_headline_active:
		_draw_outcome_headline()
	_draw_outcome_paper(_outcome_visible_lines())
	if flow.is_outcome_prompt_ready():
		_draw_dialog()


## A manchete "There goes the suspect!" abre os ramos de perseguição/desfecho;
## o timeout (`FUN_1000_17c8` estado 1000) não a imprime.
func _outcome_has_headline() -> bool:
	if flow == null or flow.engine == null:
		return false
	var outcome: int = flow.engine.outcome
	return (
		outcome == EngineScript.Outcome.NO_WARRANT
		or outcome == EngineScript.Outcome.WRONG_SUSPECT
		or outcome == EngineScript.Outcome.SUCCESS
		or outcome == EngineScript.Outcome.CARMEN
	)


## O preso (1631/1632) só entra na jaula no ramo de prisão: sucesso ou Carmen.
## O timeout, o mandado ausente e o suspeito errado mantêm a 1630 vazia.
func _outcome_shows_inmate() -> bool:
	if flow == null or flow.engine == null:
		return false
	var outcome: int = flow.engine.outcome
	return (
		outcome == EngineScript.Outcome.SUCCESS
		or outcome == EngineScript.Outcome.CARMEN
	)


## Manchete do desfecho no painel direito (item 29): fonte `body` branca,
## duas linhas centradas em x=232,5 e topos 129/139. Não entra no papel.
func _draw_outcome_headline() -> void:
	var text: String = _string("chase_headline")
	if text.is_empty():
		return
	var lines: PackedStringArray = text.split("\r", false)
	for index: int in range(mini(lines.size(), OUTCOME_HEADLINE_TOPS.size())):
		_center_body_line_color(
			lines[index], OUTCOME_HEADLINE_CENTER_X, OUTCOME_HEADLINE_TOPS[index], WHITE
		)


## Linhas visíveis do papel: blocos já impressos (o último só até o caractere
## atual), com a quebra de 92 px da fonte `narrow`, mais a pergunta do próximo
## caso quando o fluxo já entrou nela. O papel rola e mostra no máximo 9 linhas.
func _outcome_visible_lines() -> Array:
	var result: Array = []
	if flow == null:
		return result
	if _outcome_headline_active:
		return result
	var blocks: Array = flow.get_outcome_1990_blocks()
	for index: int in range(mini(_outcome_block_index + 1, blocks.size())):
		var block: Dictionary = blocks[index]
		var text: String = str(block.get("text", ""))
		if index == _outcome_block_index and _outcome_printing:
			text = text.substr(0, mini(_outcome_char_index, text.length()))
		if index > 0 and bool(block.get("blank_before", true)):
			result.append("")
		for part: String in text.split("\r", true):
			if part.is_empty():
				result.append("")
			else:
				result.append_array(_wrap_outcome_lines(part))
	if flow.is_outcome_prompt_ready():
		result.append("")
		result.append_array(_wrap_outcome_lines(flow.next_case_prompt_text()))
	return result


## Quebra do papel do epílogo: a linha mais longa que o original aceita sem
## quebrar é "received word that" (91 px) e "We've just received" (93 px) já
## quebra, então o limite medido é 92 px, não os 98 do papel do sign-on.
func _wrap_outcome_lines(raw: String) -> Array:
	var result: Array = []
	if raw.is_empty():
		return result
	if _narrow_font != null:
		for line: String in _narrow_font.wrap_text(raw, OUTCOME_TEXT_WIDTH):
			result.append(line)
		return result
	if _body_font != null:
		for line: String in _body_font.wrap_text(raw, OUTCOME_TEXT_WIDTH):
			result.append(line)
		return result
	result.append(raw)
	return result


## Papel do epílogo medido no timeout: a base fica em y=146; o topo cresce para
## cima 10 px por linha (`paper_top = max(47, 127 - 10n)`) e o texto começa 11
## px abaixo do topo. É diferente do papel do sign-on, que ancora a última
## linha em y=138.
func _draw_outcome_paper(lines: Array) -> void:
	var count: int = lines.size()
	var shown: int = mini(count, OUTCOME_PAPER_MAX_LINES)
	var dropped: int = count - shown
	if shown <= 0:
		return
	var paper_top: int = maxi(OUTCOME_PAPER_MIN_TOP, 127 - shown * 10)
	var text_top: int = paper_top + OUTCOME_PAPER_MARGIN
	draw_rect(
		Rect2(PAPER_X, paper_top, PAPER_W, OUTCOME_PAPER_BOTTOM - paper_top),
		WHITE,
		true
	)
	var hole_y: int = paper_top + 1
	while hole_y < OUTCOME_PAPER_BOTTOM - 2:
		draw_rect(Rect2(PAPER_X + 3, hole_y, 2, 2), BLACK, true)
		draw_rect(Rect2(PAPER_X + 7, hole_y, 1, 2), BLACK, true)
		draw_rect(Rect2(PAPER_X + PAPER_W - 1, hole_y, 1, 2), BLACK, true)
		hole_y += 5
	for index: int in range(shown):
		var line: String = str(lines[dropped + index])
		if line.is_empty():
			continue
		if _narrow_font != null:
			_narrow_font.draw_text(
				self,
				Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP),
				line,
				BLACK
			)
		elif _body_font != null:
			_body_font.draw_text(
				self,
				Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP),
				line,
				BLACK
			)
		else:
			_draw_text(
				line,
				Vector2(PAPER_TEXT_X, text_top + index * PAPER_LINE_STEP + 7),
				7,
				BLACK
			)


## Reinicia o estado da impressão quando o transcript do fluxo muda (novo caso)
## ou quando o fluxo restaura um save. O `_draw` chama antes de desenhar para o
## primeiro bloco não aparecer inteiro por um quadro.
func _sync_outcome_print_state() -> void:
	if flow == null or not flow.outcome_is_1990():
		return
	var transcript: String = flow.get_outcome_1990_transcript()
	if transcript == _outcome_transcript:
		return
	_outcome_transcript = transcript
	_outcome_block_index = 0
	_outcome_char_index = 0
	var blocks: Array = flow.get_outcome_1990_blocks()
	_outcome_headline_active = (
		_outcome_has_headline() and not flow.is_outcome_prompt_ready()
	)
	_outcome_headline_remaining = (
		OUTCOME_HEADLINE_SECONDS if _outcome_headline_active else 0.0
	)
	_outcome_wait = (
		float((blocks[0] as Dictionary).get("delay", 0.0))
		if not blocks.is_empty() and not _outcome_headline_active else 0.0
	)
	_outcome_printing = not blocks.is_empty() and not flow.is_outcome_prompt_ready()


## Avanço determinístico da impressão contínua do epílogo. O `_process` passa
## o delta real; os snapshots/testes passam um valor grande para chegar ao fim
## (ou a um ponto exato). As pausas por bloco vêm de `build_outcome_1990_blocks`.
func advance_outcome_print(seconds: float) -> void:
	if flow == null or not flow.outcome_is_1990():
		return
	if flow.is_outcome_prompt_ready():
		return
	var blocks: Array = flow.get_outcome_1990_blocks()
	if blocks.is_empty():
		return
	_sync_outcome_print_state()
	var remaining: float = maxf(seconds, 0.0)
	if _outcome_headline_active:
		var headline_step: float = minf(remaining, _outcome_headline_remaining)
		_outcome_headline_remaining -= headline_step
		remaining -= headline_step
		if _outcome_headline_remaining > 0.0:
			queue_redraw()
			return
		_outcome_headline_active = false
		_outcome_wait = 0.0
		queue_redraw()
	while remaining > 0.0 and _outcome_block_index < blocks.size():
		if _outcome_wait > 0.0:
			var wait_step: float = minf(remaining, _outcome_wait)
			_outcome_wait -= wait_step
			remaining -= wait_step
			if _outcome_wait > 0.0:
				break
		var block: Dictionary = blocks[_outcome_block_index]
		var text: String = str(block.get("text", ""))
		var missing: int = text.length() - _outcome_char_index
		if missing > 0:
			var type_step: float = minf(
				remaining, float(missing) * OUTCOME_CHAR_SECONDS
			)
			_outcome_char_index += int(type_step / OUTCOME_CHAR_SECONDS)
			remaining -= type_step
			if _outcome_char_index < text.length():
				break
		_outcome_block_index += 1
		_outcome_char_index = 0
		if _outcome_block_index < blocks.size():
			# A pausa é a do bloco seguinte (2 s/1 s no timeout), não uma
			# constante: `probe_outcome_burst2` mediu 2 s e 1 s.
			_outcome_wait = float(
				(blocks[_outcome_block_index] as Dictionary).get(
					"delay", OUTCOME_PROMPT_DELAY
				)
			)
	if _outcome_block_index >= blocks.size():
		_outcome_printing = false
		flow.finish_outcome_printing()
	queue_redraw()


func _draw_outcome_footer() -> void:
	_center_narrow_line(_string("footer_continue_line1"), 160.0, OUTCOME_FOOTER_TOP)
	_center_narrow_line(_string("footer_continue_line2"), 160.0, OUTCOME_FOOTER_TOP + 10)


## Próximo caso (Game > New e fim do caso), medido em `probe29`: a tela é a
## cidade (cabeçalho e descrição, sem os quatro botões) com a arte 1001 no
## lugar da ilustração e a pergunta no papel. A pergunta 1990 quebra antes de
## "next" (`Ready for your` / `next case, test?`); o Yes/No é o diálogo medido.
func _draw_next_case() -> void:
	if flow == null:
		return
	# Fim do caso 1990: a pergunta entra no mesmo papel do epílogo, com a jaula
	# e o Yes/No medidos. O Game > New (caso em andamento) usa o layout da
	# cidade abaixo.
	if flow.outcome_is_1990() and flow.is_outcome_prompt_ready():
		_draw_outcome_1990()
		return
	_draw_city_base(false)
	draw_rect(Rect2(4, 46, 138, 149), BLACK, true)
	if _desk_texture != null:
		draw_texture_rect(_desk_texture, ART_RECT, false)
	# A captura `probe29/no_02_prompt` não mostra os quatro botões da cidade:
	# a faixa deles fica branca e só o Yes/No é desenhado por cima.
	draw_rect(Rect2(147, 168, 173, 32), WHITE, true)
	var lines: Array = []
	var prompt: String = flow.next_case_prompt_text()
	if _narrow_font != null:
		for line: String in _narrow_font.wrap_text(prompt, NEXT_CASE_TEXT_WIDTH):
			lines.append(line)
	elif _body_font != null:
		for line: String in _body_font.wrap_text(prompt, NEXT_CASE_TEXT_WIDTH):
			lines.append(line)
	else:
		lines.append(prompt)
	_draw_paper(lines, false)
	_draw_dialog()


## About Carmen... (G5): caixa modal branca com as três linhas fixas
## (título/versão/copyright) e a página de crédito corrente. As páginas giram
## por `advance_about` (determinístico) e fecham com Return/Esc.
func _draw_about() -> void:
	draw_rect(ABOUT_FRAME, BLACK, true)
	draw_rect(ABOUT_PANEL, WHITE, true)
	if _about_strings.is_empty():
		return
	var fixed_lines: Array[String] = [
		_about_string("about_title"),
		_about_string("about_version"),
		_about_string("about_copyright"),
	]
	for index: int in range(fixed_lines.size()):
		if fixed_lines[index].is_empty():
			continue
		_narrow_font_top(
			fixed_lines[index],
			Vector2(ABOUT_TEXT_X, ABOUT_TITLE_TOPS[index]),
			BLACK
		)
	draw_rect(ABOUT_SEPARATOR, ABOUT_SEPARATOR_COLOR, true)
	var label: String = get_about_credit_label()
	var label_width: int = 0
	if _small_font != null:
		label_width = _small_font.measure_line(label)
	else:
		label_width = label.length() * 5
	if not label.is_empty():
		_draw_small_top(
			label,
			Vector2(ABOUT_LABEL_RIGHT_X - label_width, ABOUT_CREDIT_FIRST_TOP),
			BLACK
		)
	var names: PackedStringArray = get_about_credit_lines()
	for index: int in range(names.size()):
		_draw_small_top(
			names[index],
			Vector2(ABOUT_VALUE_X, ABOUT_CREDIT_FIRST_TOP + index * ABOUT_CREDIT_STEP),
			BLACK
		)



## Texto de página: `\r` separa parágrafos, a pausa `¸` é ignorada e cada
## parágrafo quebra na largura dada, com passo 10. Linhas além do rodapé são
## cortadas (a paginação longa do original é `[unk]`).
func _draw_page_text(raw: String, x: int, top: int, max_width: int) -> void:
	if raw.is_empty():
		return
	var max_lines: int = maxi(1, (OUTCOME_FOOTER_TOP - top) / 10)
	var lines: Array = []
	var cleaned: String = raw.replace("¸", "")
	for part: String in cleaned.split("\r", true):
		if part.strip_edges().is_empty():
			if not lines.is_empty() and str(lines[lines.size() - 1]) != "":
				lines.append("")
			continue
		if _body_font != null:
			for wrapped: String in _body_font.wrap_text(part, max_width):
				lines.append(wrapped)
		else:
			lines.append(part)
	var shown: int = mini(lines.size(), max_lines)
	for index: int in range(shown):
		var line: String = str(lines[index])
		if line.is_empty():
			continue
		_body_font_top(line, Vector2(float(x), float(top + index * 10)), TEXT)


func _draw_menu_bar() -> void:
	draw_rect(Rect2(0, 0, 320, 11), MENU_SURFACE, true)
	draw_rect(Rect2(0, 11, 320, 1), BLACK, true)
	for index: int in range(MENU_LABELS.size()):
		# O item 22 habilita Dossiers; a barra sempre teve os quatro rótulos.
		_draw_menu_label(
			_menu_label(index),
			MENU_X[index],
			true,
			menu_open == MENU_IDS[index]
		)


## Rótulo da barra. Options vem de `options_strings.json` (G6); os demais
## continuam os rótulos fixos do shell.
func _menu_label(index: int) -> String:
	if index < 0 or index >= MENU_LABELS.size():
		return ""
	if MENU_IDS[index] == OPTIONS_MENU_ID:
		return _options_string("options")
	return MENU_LABELS[index]


func _draw_menu_label(text: String, x: int, enabled: bool, active: bool) -> void:
	if text.is_empty():
		return
	if _body_font == null:
		_draw_text(text, Vector2(x, 9), 8, BLACK)
		return
	var width: int = _body_font.measure_line(text)
	if active:
		draw_rect(Rect2(float(x - 1), 0.0, float(width + 6), 11.0), BLACK, true)
	var text_color: Color = WHITE if active else (BLACK if enabled else Color(0.66, 0.66, 0.66))
	var first_color: Color = Color(0.333, 1.0, 1.0) if active else (
		Color(0.667, 0.0, 0.0) if enabled else text_color
	)
	var top: float = 9.0 - float(_body_font.baseline)
	var first: String = text.substr(0, 1)
	var rest: String = text.substr(1)
	_body_font.draw_text(self, Vector2(x, top), first, first_color)
	_body_font.draw_text(self, Vector2(x + 1, top), first, first_color)
	if enabled:
		draw_rect(Rect2(x, 10, _body_font.advance_of_char(first) - 1, 1), first_color, true)
	var rest_x: float = float(x + _body_font.advance_of_char(first))
	_body_font.draw_text(self, Vector2(rest_x, top), rest, text_color)
	_body_font.draw_text(self, Vector2(rest_x + 1.0, top), rest, text_color)


func _draw_menu() -> void:
	var rect: Rect2 = MENU_RECTS.get(menu_open, Rect2())
	if rect.size == Vector2.ZERO:
		return
	draw_rect(rect, BLACK, true)
	var inner: Rect2 = Rect2(
		rect.position + Vector2(1, 1), rect.size - Vector2(2, 2)
	)
	draw_rect(inner, MENU_SURFACE, true)
	var items: Array = _menu_items(menu_open)
	var accent: bool = menu_open != "dossiers"
	for index: int in range(items.size()):
		var row: Rect2 = Rect2(
			inner.position.x,
			inner.position.y + float(index * MENU_ITEM_STEP),
			inner.size.x,
			float(MENU_ITEM_STEP)
		)
		var focused: bool = index == menu_index
		var row_color: Color = WHITE if focused else BLACK
		if focused:
			draw_rect(row, BLACK, true)
		# Options > Sound: o check 0x80 aparece só com o som ligado (probe35).
		if (
			menu_open == OPTIONS_MENU_ID
			and index == 0
			and sound_enabled
			and _body_font != null
		):
			_body_font.draw_text(
				self,
				Vector2(rect.position.x + 2, row.position.y + 1),
				String.chr(CHECK_GLYPH),
				row_color
			)
		_draw_menu_item(
			str(items[index]),
			rect.position.x + float(MENU_TEXT_INSET),
			int(row.position.y) + 1,
			WHITE if focused else BLACK,
			Color(0.333, 1.0, 1.0) if focused else Color(0.667, 0.0, 0.0),
			accent
		)


## Item de dropdown: primeiro caractere é o acelerador (vermelho sublinhado no
## item normal, ciano no focado); o resto usa a cor do texto. O Dossiers não
## tem acelerador nas capturas.
func _draw_menu_item(
	text: String,
	x: float,
	top: int,
	color: Color,
	accent_color: Color,
	accent: bool
) -> void:
	if text.is_empty():
		return
	if _body_font == null:
		_draw_text(text, Vector2(x, float(top + 7)), 7, color)
		return
	if not accent:
		_body_font.draw_text(self, Vector2(x, float(top)), text, color)
		return
	var first: String = text.substr(0, 1)
	var rest: String = text.substr(1)
	_body_font.draw_text(self, Vector2(x, float(top)), first, accent_color)
	# A captura (`probe35/01_title_options`) mostra o acelerador com 8 px de
	# sublinhado, começando 1 px à esquerda do glifo (o `step` do `body` é 7).
	var step: int = _body_font.advance_of_char(first)
	draw_rect(
		Rect2(x - 1.0, float(top + 8), float(step + 1), 1.0),
		accent_color,
		true
	)
	_body_font.draw_text(self, Vector2(x + float(step), float(top)), rest, color)


func _draw_text(text: String, position: Vector2, font_size: int, color: Color) -> void:
	if _body_font != null:
		_body_font.draw_text(self, Vector2(position.x, position.y - _body_font.baseline), text, color)
		return
	draw_string(_font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_small(text: String, position: Vector2, color: Color) -> void:
	if _small_font != null:
		_small_font.draw_text(self, Vector2(position.x, position.y - _small_font.baseline), text, color)
		return
	draw_string(_font, position, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 7, color)


func _center_body_line(text: String, center_x: float, top: int) -> void:
	_center_body_line_color(text, center_x, top, TEXT)


func _center_body_line_color(
	text: String, center_x: float, top: int, color: Color
) -> void:
	if text.is_empty():
		return
	var measured: float = 0.0
	if _body_font != null:
		measured = float(_body_font.measure_line(text))
		_body_font.draw_text(
			self,
			Vector2(center_x - measured * 0.5, float(top)),
			text,
			color
		)
		return
	measured = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8).x
	_draw_text(
		text, Vector2(center_x - measured * 0.5, float(top + 8)), 8, color
	)


## Texto da fonte `body` com o topo da caixa do glifo em `position`.
func _body_font_top(text: String, position: Vector2, color: Color) -> void:
	if _body_font != null:
		_body_font.draw_text(self, position, text, color)
	else:
		_draw_text(text, position + Vector2(0, 7), 7, color)


## Texto da fonte `narrow` com o topo da caixa do glifo em `position`. Os
## valores do dossiê usam esta fonte; os rótulos usam `body`.
func _narrow_font_top(text: String, position: Vector2, color: Color) -> void:
	if _narrow_font != null:
		_narrow_font.draw_text(self, position, text, color)
	else:
		_draw_text(text, position + Vector2(0, 7), 7, color)


## Texto da fonte `small` com o topo da caixa do glifo em `position` (os
## rótulos do mapa usam o topo, não a linha de base).
func _draw_small_top(text: String, position: Vector2, color: Color) -> void:
	if _small_font != null:
		_small_font.draw_text(self, position, text, color)
	else:
		_draw_text(text, position + Vector2(0, 5), 5, color)


## Quebra uma linha impressa na largura do papel (fonte `narrow`). Linha vazia
## vira uma linha vazia para preservar os parágrafos das mensagens 1990.
func _wrap_printer_line(raw: String) -> Array:
	if raw.is_empty():
		return [""]
	if _narrow_font != null:
		var result: Array = []
		for line: String in _narrow_font.wrap_text(raw, PAPER_TEXT_WIDTH):
			result.append(line)
		return result
	return [raw]


func _center_small(text: String, x: int, width: int, baseline: int) -> void:
	if text.is_empty():
		return
	var measured: float = 0.0
	if _small_font != null:
		measured = float(_small_font.measure_line(text))
	else:
		measured = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 7).x
	var position: Vector2 = Vector2(x + (width - measured) * 0.5, baseline)
	_draw_small(text, position, TEXT)


func _draw_wrapped(text: String, origin: Vector2, max_width: float, font_size: int) -> void:
	if _body_font != null:
		var lines: PackedStringArray = _body_font.wrap_text(text, int(max_width))
		for index: int in range(lines.size()):
			var top: float = origin.y + float(index * _body_font.line_height)
			_body_font.draw_text(self, Vector2(origin.x, top), lines[index], TEXT)
		return
	var words: PackedStringArray = text.split(" ", false)
	var line: String = ""
	var y: float = origin.y
	for word: String in words:
		var candidate: String = word if line.is_empty() else line + " " + word
		var width: float = _font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		if width > max_width and not line.is_empty():
			_draw_text(line, Vector2(origin.x, y), font_size, TEXT)
			line = word
			y += 10.0
		else:
			line = candidate
	if not line.is_empty():
		_draw_text(line, Vector2(origin.x, y), font_size, TEXT)


# -- teclado de toque (cópia do 1986, geometria 1990) ----------------------

func _draw_touch_keyboard() -> void:
	var rects: Array[Rect2] = _touch_key_rects()
	var labels: PackedStringArray = _touch_labels()
	for index: int in range(rects.size()):
		draw_rect(rects[index], WHITE, true)
		draw_rect(rects[index], BLACK, false, 1.0)
		var label: String = labels[index]
		var measured: int = 0
		if _small_font != null:
			measured = _small_font.measure_line(label)
		var x: float = rects[index].position.x + (rects[index].size.x - float(measured)) * 0.5
		if _small_font != null:
			_small_font.draw_text(self, Vector2(x, rects[index].position.y + 4.0), label, BLACK)
		else:
			_draw_text(label, Vector2(x, rects[index].position.y + 11.0), 7, BLACK)


func _touch_key_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for row_index: int in range(TOUCH_ROWS.size()):
		var row: String = TOUCH_ROWS[row_index]
		for column: int in range(row.length()):
			rects.append(Rect2(6.0 + column * 31.0, 148.0 + row_index * 16.0, 28.0, 14.0))
		if row_index == TOUCH_ROWS.size() - 1:
			var extra: int = row.length()
			rects.append(Rect2(6.0 + extra * 31.0, 148.0 + row_index * 16.0, 42.0, 14.0))
			rects.append(Rect2(6.0 + extra * 31.0 + 44.0, 148.0 + row_index * 16.0, 42.0, 14.0))
			rects.append(Rect2(6.0 + extra * 31.0 + 88.0, 148.0 + row_index * 16.0, 60.0, 14.0))
	return rects


func _touch_labels() -> PackedStringArray:
	var labels: PackedStringArray = PackedStringArray()
	for row: String in TOUCH_ROWS:
		for index: int in range(row.length()):
			labels.append(row.substr(index, 1))
	labels.append("SPACE")
	labels.append("DEL")
	labels.append("ENTER")
	return labels


func _touch_label_at(key_rect: Rect2) -> String:
	var rects: Array[Rect2] = _touch_key_rects()
	var labels: PackedStringArray = _touch_labels()
	for index: int in range(rects.size()):
		if rects[index] == key_rect:
			return labels[index]
	return ""


# -- utilidades ------------------------------------------------------------

func _string(key: String) -> String:
	return str(_strings.get(key, ""))


## Texto do Options/Joystick. O pack 1990 traz `options_strings.json`; quando
## ele falta (pack antigo), o shell usa o mesmo texto do EXE como fallback.
func _options_string(key: String) -> String:
	var value: String = str(_options_strings.get(key, ""))
	if not value.is_empty():
		return value
	match key:
		"options":
			return OPTIONS_LABEL_FALLBACK
		"sound":
			return OPTIONS_SOUND_FALLBACK
		"joystick":
			return OPTIONS_JOYSTICK_FALLBACK
		"joystick_error":
			return JOYSTICK_ERROR_FALLBACK
		"ok":
			return JOYSTICK_OK_FALLBACK
	return ""


func _about_string(key: String) -> String:
	return str(_about_strings.get(key, ""))
