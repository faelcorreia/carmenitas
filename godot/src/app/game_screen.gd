extends Control

## Telas CGA 320x200 do fluxo F5: título, sign-on, atribuição e cidade.
##
## Todo o conteúdo (fonte, textos, nomes, imagens) vem do pacote convertido em
## `res://assets/generated`; nada do jogo original é embutido no código. A
## renderização usa a paleta CGA do modo 4, paleta 1.

const PackScript = preload("res://src/assets/resource_pack.gd")
const FontScript = preload("res://src/core/bitmap_font.gd")
const FlowScript = preload("res://src/core/game_flow.gd")
const EngineScript = preload("res://src/core/case_engine.gd")
const SaveStoreScript = preload("res://src/core/save_store.gd")
const RngFactoryScript = preload("res://src/core/rng_factory.gd")
const SoundBoardScript = preload("res://src/app/sound_board.gd")
const AUDIO_1990_DIR: String = "res://assets/generated/audio-1990"
const AUDIO_1992_DIR: String = "res://assets/generated/audio-1992"
const AUDIO_PACK_DEFAULT: String = "1986"

const CGA_BLACK: Color = Color(0.0, 0.0, 0.0, 1.0)
const CGA_CYAN: Color = Color(0.0, 0.6666667, 0.6666667, 1.0)
const CGA_WHITE: Color = Color(0.6666667, 0.6666667, 0.6666667, 1.0)
const CGA_MAGENTA: Color = Color(0.6666667, 0.0, 0.6666667, 1.0)

const TOUCH_ROWS: Array = [
	"ABCDEFGHIJ",
	"KLMNOPQRST",
	"UVWXYZ",
]

## Recuo, linha a linha, do canto arredondado dos painéis do chrome 1986.
## Medido em `assets/extracted/1986/captures/signon.png` (F10a §1): as bordas externas são
## retas; só os cantos do interior preto são arredondados.
const PANEL_CORNER_INSETS: Array = [6, 3, 2, 1, 1, 1, 0]
const CLASSIC_HEADER_CENTER_X: int = 88
const SIGN_ON_PROMPT_WRAP_WIDTH: int = 116
## F33 (§9.11): quebra do papel do sign-on. As capturas mostram "detectives on"
## e "identify yourself:" (104 px) inteiros, mas "detectives on file" (105 px)
## quebrado: o limite efetivo é 105 px.
const SIGN_ON_PAPER_WRAP_WIDTH: int = 105
## Centro do widget do painel direito (P4): interior x=160..299, largura 140,
## então o renderizador centraliza por `x + largura/2 = 230` (F10a §5).
const CLASSIC_RIGHT_CENTER_X: int = 230
## Larguras de quebra recuperadas no F10a §7.
const ASSIGNMENT_BODY_WRAP_WIDTH: int = 104
const CITY_DESCRIPTION_WRAP_WIDTH: int = 128

## Mensagem da testemunha no Investigate (1986): `suspicious_person_message`
## (0x11e18) chama `draw_text(..., 0xEC06)`; a estrutura 0xEC06 vale
## [12, 82, 138, 148] e `draw_wrapped_text` (0x13133) usa x = 2·82 = 164,
## largura = 2·(148−82) = 132, y = 12 e alinhamento à esquerda/topo. A captura
## `build/f11/inv_shots/02_inv_result.png` confirma o texto no painel direito,
## sem caixa, com a cidade e o menu de volta na tela.
const INVESTIGATE_MESSAGE_ORIGIN: Vector2 = Vector2(164.0, 12.0)
const INVESTIGATE_MESSAGE_WRAP_WIDTH: int = 132

## Geometria medida do painel de conexões (F16; `city_connections.png` e
## `reference/screens-1986.md` §6): moldura branca de 4 px em `(32,33,112,54)`,
## interior preto e linhas centralizadas em x=87.5 com passo de 11 px.
## A captura prova apenas o caso de 4 destinos; para 2–3 o painel continua fixo
## com as linhas alinhadas pelo topo (altura/moldura medidas = [unk]).
const CONNECTIONS_PANEL_RECT: Rect2 = Rect2(32.0, 33.0, 112.0, 54.0)
const CONNECTIONS_PANEL_BORDER: int = 4
const CONNECTIONS_LINE_CENTER_X: float = 87.5
const CONNECTIONS_LINE_START_Y: float = 39.0
const CONNECTIONS_LINE_STEP_Y: float = 11.0
const CONNECTIONS_MAX_LINES: int = 4

## Geometria medida da tela de viagem (F24; `reference/screens-1986.md` §9.4,
## capturas `22_dest_*`). A moldura da lista tem altura 11·n + 10 para n
## destinos: a decompilação de `init_travel_menu` (0x1090c) grava em 0x52d o
## valor 11·n + 39 (constantes 11 em 0x541 e 37 em 0x529 da imagem 1986), e a
## borda inferior medida é 0x52d + 3 (y=75 para n=3, y=86 para n=4).
const TRAVEL_LIST_FRAME_ORIGIN: Vector2 = Vector2(32.0, 33.0)
const TRAVEL_LIST_FRAME_WIDTH: int = 112
const TRAVEL_LIST_BORDER: int = 4
const TRAVEL_LIST_ROW_STEP: int = 11
const TRAVEL_LIST_BAR_X: float = 40.0
const TRAVEL_LIST_BAR_WIDTH: float = 96.0
const TRAVEL_LIST_BAR_FIRST_Y: float = 38.0
const TRAVEL_LIST_TEXT_FIRST_Y: float = 39.0
## Placa branca do mapa: x24..295, y90..192. A imagem `1002_world_map`
## (264×95) entra em (28,94) e já traz a moldura preta.
const TRAVEL_MAP_PLATE: Rect2 = Rect2(24.0, 90.0, 272.0, 103.0)
const TRAVEL_MAP_ORIGIN: Vector2 = Vector2(28.0, 94.0)
const TRAVEL_MAP_RESOURCE_ID: int = 1002
## Descrição da viagem: mesma origem e quebra da descrição da cidade (F10a).
const TRAVEL_DESCRIPTION_ORIGIN: Vector2 = Vector2(164.0, 12.0)

## Geometria medida da tela Investigate (F25; `reference/screens-1986.md`
## §9.5, capturas `01_inv_menu` e `24_investigate_london`). O P2 fica dividido:
## a arte da cidade ocupa y32..89 (com os cantos inferiores pretos) e a caixa
## preta da lista ocupa y94..195, separadas pela faixa branca y90..93.
const INVESTIGATE_PICTURE_RECT: Rect2 = Rect2(20.0, 32.0, 136.0, 58.0)
const INVESTIGATE_LIST_PANEL_RECT: Rect2 = Rect2(20.0, 94.0, 136.0, 102.0)
const INVESTIGATE_SEPARATOR_RECT: Rect2 = Rect2(20.0, 90.0, 136.0, 4.0)
const INVESTIGATE_ICON_FIRST_X: float = 24.0
const INVESTIGATE_ICON_STEP_X: float = 44.0
const INVESTIGATE_ICON_Y: float = 102.0
const INVESTIGATE_ICON_SIZE: Vector2 = Vector2(40.0, 22.0)
const INVESTIGATE_BAR_FIRST_Y: float = 162.0
const INVESTIGATE_BAR_X: float = 28.0
const INVESTIGATE_BAR_WIDTH: float = 120.0
const INVESTIGATE_ROW_STEP: int = 11
const INVESTIGATE_TEXT_FIRST_Y: float = 163.0
## Ícone de cada local (recurso 1xx do pacote local). Só entram os locais
## provados pela captura (pixel a pixel contra o recurso, F25 e F25b, §9.5b):
## Museum, Palace, Airport, Stock Exchange, Marketplace (F25); Bank, Hotel,
## Sport Club, Library e Foreign Ministry (F25b, capturas DOSBox de outras
## cidades). Harbor (107) e Riverfront (108) não aparecem em nenhuma captura
## ainda: ficam [unk] e a posição fica vazia.
const INVESTIGATE_LANDMARK_BY_LOCATION: Dictionary = {
	"Bank": 101,
	"Hotel": 102,
	"Museum": 103,
	"Sport Club": 104,
	"Library": 105,
	"Airport": 106,
	"Palace": 109,
	"Stock Exchange": 110,
	"Marketplace": 111,
	"Foreign Ministry": 112,
}

## Geometria medida do computador de mandados (F26; `reference/screens-1986.md`
## §9.6, capturas `12_warrant_blank` e `20_warrant_computed`). O terminal usa a
## textura 1001 em (20,32) e um papel branco em x=28..147 que termina em y=153.
## As linhas do papel têm passo 10 px, a última linha de texto tem cap-top
## y=134 e a linha de entrada (cursor) fica em y=144. O papel começa 11 px
## acima da primeira linha de texto.
const WARRANT_PAPER_X: float = 28.0
const WARRANT_PAPER_WIDTH: float = 120.0
const WARRANT_PAPER_BOTTOM_Y: float = 153.0
const WARRANT_PAPER_LEAD: float = 11.0
const WARRANT_TEXT_X: float = 30.0
const WARRANT_TEXT_LAST_Y: float = 134.0
const WARRANT_TEXT_STEP_Y: float = 10.0
## Até 11 linhas cabem (F27, §9.7): com 11 linhas o cap-top da primeira é y=34 e
## o papel encosta na moldura de P2 (y=32), que o original não ultrapassa. Mais
## que isso: as linhas mais antigas saem pelo topo (prova: captura 02, 13 linhas
## com "READY.", "Wait..." e "Suspects:" mostram só "Suspects:" e os 10 nomes).
const WARRANT_MAX_LINES: int = 11
## Topo visível do papel quando ele encosta em P2 (moldura em y=32; tinta a partir
## de y=33). F27 (§9.7), captura `02_interpol_compute_blank`.
const WARRANT_PAPER_CLIP_Y: float = 33.0
## Quebra do papel do terminal (`print_wrapped_text` 0x106a2 na origem 1986):
## largura no início da linha = limite direito − x do cursor − largura do cursor
## = (74−1)·2 − 30 − 8 = 108 (`[0x527]=74`, `[0x523]=14`, `[0x501]=8`). Prova
## F29b; o intervalo medido das capturas é 105..112. "You now have a" cabe e
## "warrant to arrest:" não cabe nos 90 <= W < 115 medidos em F26.
const WARRANT_WRAP_WIDTH: int = 108
## P3 (x160..299): título com cap-top y=12; campos em y=45+11·linha, com a barra
## de 124×11 em x=168 começando um pixel acima. A linha 5 fica em branco e
## `---COMPUTE---` é a linha 6. Texto com origem x=170 (ink da captura).
const WARRANT_PANEL_TEXT_X: float = 170.0
const WARRANT_TITLE_Y: float = 12.0
const WARRANT_ROW_FIRST_Y: float = 45.0
const WARRANT_ROW_STEP: int = 11
const WARRANT_COMPUTE_ROW: int = 6
const WARRANT_BAR_X: float = 168.0
const WARRANT_BAR_WIDTH: float = 124.0
## Índice de "Visit Interpol" no menu da cidade (P4).
const WARRANT_MENU_INTERPOL_INDEX: int = 3
## Desfecho (F28, §9.8; medido em 25_outcome_0/2/7 e 26_epilogue_6/10). O
## painel P3 vai de y=4 a y=145 (`_carve_panel` 160,4,140,142).
const OUTCOME_STAGE_TEXT_ORIGIN: Vector2 = Vector2(168.0, 99.0)
const OUTCOME_STAGE_TEXT_WRAP: int = 128
const OUTCOME_PANEL_RECT: Rect2 = Rect2(160.0, 4.0, 140.0, 142.0)
const OUTCOME_CHASE_RESOURCE_ID: int = 2008
const OUTCOME_CHASE_ORIGIN: Vector2 = Vector2(160.0, 78.0)
const OUTCOME_JAIL_RESOURCE_ID: int = 2026
const OUTCOME_JAIL_ORIGIN: Vector2 = Vector2(180.0, 12.0)
const OUTCOME_JAIL_FIGURES_RESOURCE_ID: int = 2027
const OUTCOME_JAIL_FIGURES_ORIGIN: Vector2 = Vector2(204.0, 82.0)
const OUTCOME_JAIL_TEXT_OVERLAY_RESOURCE_ID: int = 2028
const OUTCOME_JAIL_TEXT_OVERLAY_ORIGIN: Vector2 = Vector2(204.0, 103.0)
const OUTCOME_WAIT_FIRST_Y: float = 163.0
const OUTCOME_WAIT_STEP_Y: float = 10.0
## F30 (§9.10): página do roster, tela cheia (26_9). Moldura cinza de 4 px,
## x16..303 e y0..199, com cantos recortados; o interior é preto.
const ROSTER_FRAME_LEFT: int = 16
const ROSTER_FRAME_RIGHT: int = 303
const ROSTER_FRAME_BOTTOM: int = 199
const ROSTER_FRAME_BAND: int = 4
## Último x cinza da borda esquerda, da 4.ª linha até a 11.ª a partir da borda
## horizontal (y4..11 e y188..195); depois disso a borda é 4 px (x16..19).
const ROSTER_FRAME_CORNER_RUN: Array = [25, 22, 21, 20, 20, 20, 19, 19]
const ROSTER_TITLE_CENTER_X: float = 160.0
const ROSTER_TITLE_Y: float = 7.0
const ROSTER_TITLE_UNDERLINE: Rect2 = Rect2(92.0, 16.0, 136.0, 2.0)
const ROSTER_HEADER_Y: float = 21.0
const ROSTER_NAME_X: float = 32.0
const ROSTER_RANK_X: float = 144.0
const ROSTER_CASES_HEADER_X: float = 248.0
## F30b (§9.11): a contagem é centrada na coluna Cases, não alinhada à esquerda.
## Medidas das capturas: 1 dígito em x265..270 e 2 dígitos em x261..273. Com o
## avanço de 7 px por dígito, o centro da caixa de texto fica em x=268
## (`roster_cases_x`). O mecanismo no original (`draw_wrapped_text`, 0x13133)
## continua [unk]; o que entra é só a geometria medida.
const ROSTER_CASES_CENTER_X: float = 268.0
const ROSTER_HEADER_UNDERLINES: Array = [
	Rect2(32.0, 30.0, 36.0, 2.0),
	Rect2(144.0, 30.0, 36.0, 2.0),
	Rect2(248.0, 30.0, 40.0, 2.0),
]
const ROSTER_ROW_FIRST_Y: float = 36.0
const ROSTER_ROW_STEP_Y: float = 11.0
const ROSTER_FOOTER_Y: float = 183.0
## F9 (§9.11, DS:0xdf99 = {35,14,11,132}): barra de seleção do menu CTRL-D.
## O rect do original é y0=35, x1=14 (×2 = 28), passo 11 e largura 132 (×2 =
## 264 px); a barra cobre y35..45, x28..291. O texto da linha fica em preto.
const ROSTER_BAR_FIRST_Y: float = 35.0
const ROSTER_BAR_HEIGHT: float = 11.0
const ROSTER_BAR_X: float = 28.0
const ROSTER_BAR_WIDTH: float = 264.0
## F7 (§9.11, 0x21a00/0x11281): Hall da Fama em tela cheia. Mesma moldura do
## roster; título centrado; entradas em duas colunas (índice par à esquerda em
## x=28, ímpar à direita em x=160), linhas de 11 px a partir de y=22.
const HALL_TITLE_Y: float = 7.0
const HALL_UNDERLINE_Y: float = 16.0
const HALL_UNDERLINE_HEIGHT: float = 2.0
const HALL_EMPTY_Y: float = 95.0
const HALL_LEFT_X: int = 28
const HALL_RIGHT_X: int = 160
const HALL_ROW_FIRST_Y: int = 22
const HALL_ROW_STEP_Y: int = 11

var pack: PackScript = null
var flow: FlowScript = null
var font: FontScript = null
var sound: SoundBoardScript = null
var saves: SaveStoreScript = null
var active: bool = false

var _cities: Array = []
var _city_data_map: Dictionary = {}
var _city_texture: Texture2D = null
var _terminal_texture: Texture2D = null
var _map_texture: Texture2D = null
## Ícones de local da tela Investigate (F25), por id de recurso.
var _landmark_textures: Dictionary = {}
## Arte do desfecho (perseguição, JAIL), por id de recurso (F28).
var _outcome_textures: Dictionary = {}
var _logo_texture: Texture2D = null
var _horizon_texture: Texture2D = null
var _touch_mode: bool = false
var _sound_status: String = ""

## Tela de opções adaptada (F14), acessível só no título. Não desenha nada nas
## telas clássicas enquanto fechada.
var _options_open: bool = false
var _session_mode: String = RngFactoryScript.MODE_CLASSIC
## Argumento de seed da sessão atual: -1 = entropia; >= 0 = replay/testes.
var _session_seed: int = FlowScript.ENTROPY_SEED


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(pack_arg: PackScript, seed_value: int = FlowScript.ENTROPY_SEED) -> bool:
	pack = pack_arg
	if pack == null or not pack.has_program_data():
		return false
	font = FontScript.new()
	font.load_program_font(pack.get_program_font())
	flow = FlowScript.new()
	flow.configure(pack.load_program_data())
	if sound == null:
		sound = SoundBoardScript.new()
		sound.name = "SoundBoard"
		add_child(sound)
		var selection: String = _audio_pack_selection()
		if selection == "1990":
			if not sound.setup_1990(AUDIO_1990_DIR):
				push_warning(
					"audio 1990 indisponivel (%s); usando 1986"
					% ", ".join(sound.get_pack_errors())
				)
				sound.setup(pack.load_program_data())
		elif selection == "1992":
			if not sound.setup_1992(AUDIO_1992_DIR):
				push_warning(
					"audio 1992 indisponivel (%s); usando 1986"
					% ", ".join(sound.get_pack_errors())
				)
				sound.setup(pack.load_program_data())
		else:
			sound.setup(pack.load_program_data())
	_cities = pack.get_cities()
	_city_data_map = {}
	for city_value: Variant in _cities:
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		var stem: String = str(city.get("stem", ""))
		if stem.is_empty():
			continue
		var data: Dictionary = pack.load_city_data(stem)
		if not data.is_empty():
			_city_data_map[stem] = data
	flow.set_case_data(_city_data_map)
	# A configuração precisa ser lida antes do `start` (que limpa roster/HALLFAME
	# e fixa o modo da sessão); o perfil é carregado logo depois, na ordem
	# original. O modo clássico é o padrão quando não há perfil.
	if saves == null:
		saves = SaveStoreScript.new(SaveStoreScript.default_root())
	_session_mode = RngFactoryScript.normalize_mode(saves.load_randomization())
	_session_seed = seed_value
	if font == null or flow == null or not flow.start(
		_resolve_seed_for_mode(seed_value, _session_mode), _cities, _session_mode
	):
		return false
	var city_data: Dictionary = pack.load_city_data(flow.city_stem)
	if not flow.attach_city(city_data):
		return false
	_city_texture = pack.load_city_texture(flow.city_stem)
	_terminal_texture = pack.load_resource_texture(1001)
	_logo_texture = pack.load_resource_texture(3005)
	_horizon_texture = pack.load_resource_texture(3003)
	_touch_mode = false
	flow.attach_save_store(saves)
	if not flow.load_saved_profile():
		for message: String in saves.errors:
			push_warning("save local: %s" % message)
	active = true
	visible = true
	queue_redraw()
	return true


## Selecao documentada do pack de audio: `1986` (padrao), `1990` ou `1992`.
## No Web, `?audio_pack=1990`/`?audio_pack=1992` permite testar o pack sem
## mudar project.godot. A opcao so troca as cues de audio; regras, telas e
## saves do classico ficam intactos.
func _audio_pack_selection() -> String:
	var value: String = str(
		ProjectSettings.get_setting("carmen/audio_pack", AUDIO_PACK_DEFAULT)
	).strip_edges().to_lower()
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var bridge: Object = Engine.get_singleton("JavaScriptBridge")
		if bridge != null:
			var query: Variant = bridge.call("eval", "window.location.search")
			if typeof(query) == TYPE_STRING:
				var from_query: String = _query_parameter(str(query), "audio_pack")
				if not from_query.is_empty():
					value = from_query.strip_edges().to_lower()
	if value == "1992":
		return "1992"
	if value == "1990":
		return "1990"
	return "1986"


func _query_parameter(query: String, key: String) -> String:
	var trimmed: String = query
	if trimmed.begins_with("?"):
		trimmed = trimmed.substr(1)
	for part_value: Variant in trimmed.split("&"):
		var part: String = str(part_value)
		var separator: int = part.find("=")
		if separator <= 0:
			continue
		if part.substr(0, separator) == key:
			return part.substr(separator + 1).uri_decode()
	return ""


## Sessao do app: sem seed explicita, sorteia como a leitura do PIT no
## original (LCG16, expressao mantida exatamente como antes da F14). Testes e
## snapshots passam uma seed fixa.
func _resolve_seed(seed_value: int) -> int:
	if seed_value >= 0:
		return seed_value & 0xFFFF
	return int(randi() ^ Time.get_ticks_usec() ^ (OS.get_process_id() << 8)) & 0xFFFF


## Entropia do modo alternativo: bytes do SO via Crypto, sem `randi()`/ticks.
func _alternate_entropy_seed() -> int:
	var crypto: Crypto = Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(4)
	if bytes.size() != 4:
		return 1
	var seed_value: int = int(bytes.decode_u32(0)) & 0xFFFFFFFF
	# O estado 0 é ponto fixo do xorshift32; usa a semente mínima não nula.
	return seed_value if seed_value != 0 else 1


## Resolve a seed conforme o modo. Clássico preserva a expressão histórica;
## alternativo usa 32 bits e a entropia do Crypto.
func _resolve_seed_for_mode(seed_value: int, mode: String) -> int:
	if RngFactoryScript.normalize_mode(mode) == RngFactoryScript.MODE_ALTERNATE:
		if seed_value >= 0:
			return seed_value & 0xFFFFFFFF
		return _alternate_entropy_seed()
	return _resolve_seed(seed_value)


## Reinicia a sessão com seed explícita; usado por testes e snapshots. O modo
## padrão é clássico para que goldens e snapshots não dependam de configuração
## persistida em `user://`.
func start_with_seed(
	seed_value: int,
	mode: String = RngFactoryScript.MODE_CLASSIC
) -> bool:
	if pack == null or font == null or flow == null:
		return false
	if sound != null:
		sound.stop_all()
	_session_mode = RngFactoryScript.normalize_mode(mode)
	_session_seed = seed_value
	_options_open = false
	if not flow.start(
		_resolve_seed_for_mode(seed_value, _session_mode), _cities, _session_mode
	):
		return false
	var city_data: Dictionary = pack.load_city_data(flow.city_stem)
	if not flow.attach_city(city_data):
		return false
	_city_texture = pack.load_city_texture(flow.city_stem)
	_touch_mode = false
	if saves == null:
		saves = SaveStoreScript.new(SaveStoreScript.default_root())
	flow.attach_save_store(saves)
	flow.load_saved_profile()
	queue_redraw()
	return true


## Retoma o caso persistido, se houver. Nao e chamado automaticamente para
## preservar o fluxo classico (titulo -> sign-on -> atribuicao).
func resume_saved_case() -> bool:
	if not active or pack == null or flow == null or saves == null:
		return false
	if not flow.restore_saved_case(_cities):
		for message: String in saves.errors:
			push_warning("save local: %s" % message)
		return false
	_city_texture = pack.load_city_texture(flow.city_stem)
	_touch_mode = false
	queue_redraw()
	return true


func advance_to_city(name_input: String = "DETECTIVE") -> bool:
	if not active or flow == null:
		return false
	flow.advance_to_sign_on()
	for index: int in range(name_input.length()):
		flow.type_character(name_input.substr(index, 1))
	if not flow.submit_name():
		return false
	while flow.state == FlowScript.State.ASSIGNMENT:
		flow.advance()
	queue_redraw()
	return flow.state == FlowScript.State.CITY


func handle_key(event: InputEventKey) -> bool:
	if not active or flow == null:
		return false
	if flow.state == FlowScript.State.CITY and flow.hall_of_fame_open:
		# F7 (§9.11): o Hall espera qualquer tecla; a tecla é consumida.
		flow.close_hall_of_fame()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.CITY and flow.roster_open:
		# F30b (§9.11): o roster espera qualquer tecla (0x28A8), como o Hall.
		flow.close_roster()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.CITY and flow.roster_delete_open:
		# F9 (§9.11): menu CTRL-D (0x210dc/0x234dc). A tecla é sempre consumida;
		# só ENTER/ESC/setas/espaço têm efeito.
		_handle_roster_delete_key(event)
		queue_redraw()
		return true
	if flow.state == FlowScript.State.SIGN_ON and flow.sign_on_waiting_key:
		# F33 (§9.11): 0x1a51 espera qualquer tecla depois da recusa do Hall.
		flow.dismiss_sign_on_notice()
		_play_cue("key_beep")
		queue_redraw()
		return true
	if _is_hall_of_fame_key(event):
		if flow.open_hall_of_fame():
			queue_redraw()
			return true
	if _is_roster_key(event):
		if flow.open_roster():
			queue_redraw()
			return true
	if _is_roster_delete_key(event):
		if flow.open_roster_delete():
			queue_redraw()
			return true
	if _is_sound_toggle(event):
		_toggle_sound()
		return true
	_notify_audio_interaction()
	_sound_status = ""
	var keycode: int = int(event.keycode)
	if keycode == 0:
		keycode = int(event.physical_keycode)
	if _options_open:
		_handle_options_key(keycode)
		return true
	# F23: no título, F2 não tem função própria no original (INT 21h devolve
	# AX=0x3C00 e poll_keyboard, com [0x74]<0, chama run_game_session como
	# qualquer tecla). Prova: captura DOSBox, F2 == space, 0 px contra signon.
	if flow.state == FlowScript.State.TITLE:
		_play_cue("title_theme", true)
		flow.advance_to_sign_on()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.ASSIGNMENT:
		_play_cue("key_beep")
		flow.advance()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.CITY:
		var handled: bool = _handle_city_key(event)
		if handled:
			queue_redraw()
		return handled
	if flow.state != FlowScript.State.SIGN_ON:
		return false

	var sign_on_keycode: int = int(event.keycode)
	if sign_on_keycode == KEY_BACKSPACE:
		flow.backspace_name()
	elif sign_on_keycode == KEY_ENTER or sign_on_keycode == KEY_KP_ENTER:
		flow.submit_name()
	elif event.unicode > 0:
		flow.type_character(String.chr(event.unicode))
	elif sign_on_keycode >= KEY_A and sign_on_keycode <= KEY_Z:
		flow.type_character(String.chr(sign_on_keycode))
	elif sign_on_keycode >= KEY_0 and sign_on_keycode <= KEY_9:
		flow.type_character(String.chr(sign_on_keycode))
	elif sign_on_keycode == KEY_SPACE:
		flow.type_character(" ")
	_play_cue("key_beep")
	queue_redraw()
	return true


## `is_real_touch` separa toque de tela de clique de mouse: só o toque real
## ativa o teclado gráfico adaptado do sign-on (F15).
func handle_touch(local_position: Vector2, is_real_touch: bool = true) -> bool:
	if not active or flow == null:
		return false
	_notify_audio_interaction()
	_sound_status = ""
	if flow.state == FlowScript.State.SIGN_ON and flow.sign_on_waiting_key:
		# F33 (§9.11): qualquer tecla (aqui, toque) dispensa o aviso do Hall.
		flow.dismiss_sign_on_notice()
		queue_redraw()
		return true
	if _options_open:
		_handle_options_touch(local_position)
		return true
	if flow.state == FlowScript.State.TITLE:
		_play_cue("title_theme", true)
		flow.advance_to_sign_on()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.ASSIGNMENT:
		_play_cue("key_beep")
		flow.advance()
		queue_redraw()
		return true
	if flow.state == FlowScript.State.CITY:
		var handled: bool = _handle_city_touch(local_position)
		if handled:
			queue_redraw()
		return handled
	if flow.state != FlowScript.State.SIGN_ON:
		return false
	if not _touch_mode:
		# Só toque real abre o teclado gráfico. Clique de mouse no sign-on é
		# consumido sem digitar (não pode haver tecla fantasma).
		if is_real_touch:
			_touch_mode = true
			queue_redraw()
		return true
	for key_rect: Rect2 in _touch_key_rects():
		if key_rect.has_point(local_position):
			var label: String = _touch_label_at(key_rect)
			if label == "DEL":
				flow.backspace_name()
			elif label == "ENTER":
				flow.submit_name()
			elif label == "SPACE":
				flow.type_character(" ")
			elif label.length() == 1:
				flow.type_character(label)
			_play_cue("key_beep")
			queue_redraw()
			return true
	return false


## ---- tela de opções (F14) ------------------------------------------------
## F23: a tela não tem acesso no caminho clássico (o original não tem essa
## tela, nem tecla ou toque no título que a abra). `_open_options` fica como
## chamada interna de teste até a F9.


func _options_row_rect(index: int) -> Rect2:
	return Rect2(28.0, 78.0 + float(index) * 20.0, 264.0, 12.0)


func _open_options() -> void:
	_options_open = true
	queue_redraw()


func _close_options() -> void:
	_options_open = false
	queue_redraw()


func _handle_options_key(keycode: int) -> void:
	if keycode == KEY_F2 or keycode == KEY_ESCAPE:
		_close_options()
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER or keycode == KEY_SPACE:
		_toggle_randomization()
	elif keycode == KEY_1:
		_select_randomization(RngFactoryScript.MODE_CLASSIC)
	elif keycode == KEY_2:
		_select_randomization(RngFactoryScript.MODE_ALTERNATE)


func _handle_options_touch(local_position: Vector2) -> void:
	if _options_row_rect(0).has_point(local_position):
		_select_randomization(RngFactoryScript.MODE_CLASSIC)
	elif _options_row_rect(1).has_point(local_position):
		_select_randomization(RngFactoryScript.MODE_ALTERNATE)


func _toggle_randomization() -> void:
	var next_mode: String = (
		RngFactoryScript.MODE_ALTERNATE
		if _session_mode == RngFactoryScript.MODE_CLASSIC
		else RngFactoryScript.MODE_CLASSIC
	)
	_select_randomization(next_mode)


## Aplica e persiste a escolha. Como a tela só abre no título, o caso em
## andamento não existe: a nova sessão (o próximo caso) já nasce no modo
## escolhido, com nova semente de entropia ou a seed explícita de replay.
func _select_randomization(mode: String) -> void:
	var normalized: String = RngFactoryScript.normalize_mode(mode)
	if normalized == _session_mode:
		return
	_session_mode = normalized
	if saves != null:
		saves.save_randomization(_session_mode)
	_restart_session_for_mode()
	queue_redraw()


func _restart_session_for_mode() -> void:
	if flow == null or pack == null:
		return
	if not flow.start(
		_resolve_seed_for_mode(_session_seed, _session_mode), _cities, _session_mode
	):
		return
	var city_data: Dictionary = pack.load_city_data(flow.city_stem)
	flow.attach_city(city_data)
	_city_texture = pack.load_city_texture(flow.city_stem)
	if saves != null:
		flow.attach_save_store(saves)
		flow.load_saved_profile()


## Camada adaptada, própria do port: sem assets do original. O conteúdo textual
## é novo e só aparece enquanto a tela de opções está aberta.
func _draw_options() -> void:
	_frame_rect(Rect2(16.0, 8.0, 288.0, 184.0), CGA_WHITE, 1)
	_draw_centered_line_classic("OPTIONS", 160.0, 20.0, CGA_WHITE)
	_draw_text_line("RANDOMIZATION", 28.0, 52.0, CGA_WHITE)
	_draw_options_row(0, "CLASSICO", RngFactoryScript.MODE_CLASSIC)
	_draw_options_row(1, "ALTERNATIVO", RngFactoryScript.MODE_ALTERNATE)
	_draw_text_line("ENTER CHANGE    F2/ESC CLOSE", 28.0, 170.0, CGA_WHITE)


func _draw_options_row(index: int, label: String, mode: String) -> void:
	var rect: Rect2 = _options_row_rect(index)
	var selected: bool = _session_mode == mode
	if selected:
		draw_rect(rect, CGA_WHITE, true)
		_draw_text_line(label, rect.position.x + 8.0, rect.position.y + 3.0, CGA_BLACK)
	else:
		_draw_text_line(label, rect.position.x + 8.0, rect.position.y + 3.0, CGA_WHITE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, Vector2(320.0, 200.0)), CGA_BLACK, true)
	if not active or flow == null or font == null:
		return
	match flow.state:
		FlowScript.State.TITLE:
			if _options_open:
				_draw_options()
			else:
				_draw_title()
		FlowScript.State.SIGN_ON:
			_draw_sign_on()
		FlowScript.State.ASSIGNMENT:
			_draw_assignment()
		FlowScript.State.CITY:
			_draw_city()
	if not _sound_status.is_empty():
		draw_rect(Rect2(0.0, 188.0, 320.0, 12.0), CGA_BLACK, true)
		_draw_centered_line(_sound_status, 160.0, 190.0, CGA_WHITE)


func _draw_title() -> void:
	# Geometria de `assets/extracted/1986/captures/title.png` (F10a §2): logo colado no topo
	# em x=24, créditos alinhados à esquerda em x=120 com passo de 10 px,
	# copyright centralizado em x=160 e globo em x=20, y=148.
	if _logo_texture != null:
		draw_texture(_logo_texture, Vector2(24.0, 0.0))
	var credits: String = str(pack.get_program_strings().get("title_credits", ""))
	var credit_lines: PackedStringArray = font.wrap_text(credits, 220)
	for index: int in range(credit_lines.size()):
		_draw_text_line(credit_lines[index], 120.0, 60.0 + index * 10.0, CGA_WHITE)
	var copyright: String = str(pack.get_program_strings().get("title_copyright", ""))
	_draw_centered_line_classic(copyright, 160.0, 120.0, CGA_WHITE)
	if _horizon_texture != null:
		draw_texture(_horizon_texture, Vector2(20.0, 148.0))


func _draw_sign_on() -> void:
	# Geometria de `assets/extracted/1986/captures/signon.png` (F10a §1 e §3).
	_draw_classic_chrome()
	if _terminal_texture != null:
		draw_texture(_terminal_texture, Vector2(20.0, 32.0))
	var headquarters: String = str(pack.get_program_strings().get("headquarters", "HEADQUARTERS"))
	_draw_centered_line_classic(headquarters, float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	if flow.sign_on_paper.is_empty():
		_draw_sign_on_prompt()
	else:
		# F33 (§9.11): recusas do sign-on (0xE444/0xE7C0) no mesmo papel de 11
		# linhas do terminal (topo y=33, última linha em y=134).
		_draw_sign_on_paper()
	if flow.sign_on_waiting_key:
		_draw_wait_continue_footer()
	if _touch_mode:
		_draw_touch_keyboard()


## Chrome compartilhado das telas 1986: caixa branca externa (16,0)-(303,199),
## quatro interiores pretos com cantos arredondados, formando os divisores
## verticais/horizontais. Ver `reference/screens-1986.md` §1.
func _draw_classic_chrome() -> void:
	draw_rect(Rect2(16.0, 0.0, 288.0, 200.0), CGA_WHITE, true)
	_carve_panel(Rect2(20.0, 4.0, 136.0, 24.0))
	_carve_panel(Rect2(20.0, 32.0, 136.0, 164.0))
	_carve_panel(Rect2(160.0, 4.0, 140.0, 142.0))
	_carve_panel(Rect2(160.0, 150.0, 140.0, 46.0))


func _carve_panel(rect: Rect2) -> void:
	var left: int = int(rect.position.x)
	var top: int = int(rect.position.y)
	var width: int = int(rect.size.x)
	var height: int = int(rect.size.y)
	for row: int in range(height):
		var inset: int = 0
		if row < PANEL_CORNER_INSETS.size():
			inset = maxi(inset, int(PANEL_CORNER_INSETS[row]))
		var from_bottom: int = height - 1 - row
		if from_bottom < PANEL_CORNER_INSETS.size():
			inset = maxi(inset, int(PANEL_CORNER_INSETS[from_bottom]))
		draw_rect(
			Rect2(float(left + inset), float(top + row),
				float(width - inset * 2), 1.0),
			CGA_BLACK,
			true
		)


## Caixa branca do prompt (28,103)-(147,153), texto em x=30 com origens
## y=114/124/134 e linha de entrada em y=144. A captura canônica mostra a
## caixa branca até y=153 (a linha de entrada); a tabela do F10a descreve só o
## bloco de texto de 3 linhas (até y=143). Seguimos a captura, que é o critério
## de comparação. O teclado gráfico visível começa em y=154; o texto do prompt
## termina em y=142, sem sobreposição com as teclas.
func _draw_sign_on_prompt() -> void:
	draw_rect(Rect2(28.0, 103.0, 120.0, 51.0), CGA_WHITE, true)
	var prompt: String = str(pack.get_program_strings().get("sign_on_prompt", ""))
	var prompt_text: String = FontScript.clean_text(prompt).strip_edges()
	var lines: PackedStringArray = font.wrap_text(prompt_text, SIGN_ON_PROMPT_WRAP_WIDTH)
	for index: int in range(lines.size()):
		_draw_text_line(lines[index], 30.0, 114.0 + index * 10.0, CGA_BLACK)
	var typed: String = flow.detective_name
	_draw_text_line(typed, 30.0, 144.0, CGA_BLACK)
	_draw_sign_on_cursor(30 + font.measure_line(typed))


## F33 (§9.11): papel do sign-on com as recusas do 0x0588. O papel acumula as
## chamadas em ordem (mensagem e, quando o original volta ao prompt, 0xE4E3).
## As 11 últimas linhas ficam visíveis (topo y=33); as mais antigas saem pelo
## topo, como no papel do terminal (F26/F27). A linha de entrada recomeça
## vazia (0x2062F começa em DI=0), com o cursor em x=30.
func _draw_sign_on_paper() -> void:
	var lines: Array = []
	for key: String in flow.sign_on_paper:
		lines.append_array(
			_sign_on_paper_lines(str(pack.get_program_strings().get(key, "")))
		)
	var layout: Dictionary = warrant_paper_layout(lines.size())
	draw_rect(layout.get("paper", Rect2()) as Rect2, CGA_WHITE, true)
	var dropped: int = int(layout.get("dropped", 0))
	var line_y: Array = layout.get("line_y", []) as Array
	var shown: int = mini(line_y.size(), lines.size() - dropped)
	for index: int in range(shown):
		_draw_text_line(
			str(lines[dropped + index]), WARRANT_TEXT_X, float(line_y[index]), CGA_BLACK
		)
	var typed: String = "" if flow.sign_on_input_fresh else flow.detective_name
	_draw_text_line(typed, 30.0, 144.0, CGA_BLACK)
	_draw_sign_on_cursor(30 + font.measure_line(typed))


## F33 (§9.11): quebra um texto impresso no papel do sign-on. Cada `\r` fecha
## uma linha (o `\r` final só termina a última, sem criar linha vazia); linhas
## vazias intermediárias são preservadas (separadores das mensagens 0xE444 e
## 0xE7C0). Bytes de pausa >= 0x80 saem por `clean_text`.
func _sign_on_paper_lines(raw: String) -> Array:
	var lines: Array = []
	var parts: PackedStringArray = FontScript.clean_text(raw).split("\r", true)
	if parts.size() > 0 and parts[parts.size() - 1].is_empty():
		parts.remove_at(parts.size() - 1)
	for part: String in parts:
		lines.append_array(font.wrap_text(part, SIGN_ON_PAPER_WRAP_WIDTH))
	return lines


## Rodapé "Press any key / to continue." em P4 (x=230, y=163/173), comum à
## atribuição e à espera de tecla do Hall (0x1a51).
func _draw_wait_continue_footer() -> void:
	var continue_text: String = str(pack.get_program_strings().get("wait_continue", ""))
	var continue_lines: PackedStringArray = continue_text.split("\r", false)
	for index: int in range(continue_lines.size()):
		_draw_centered_line_classic(
			continue_lines[index],
			float(CLASSIC_RIGHT_CENTER_X),
			163.0 + float(index) * float(font.line_height),
			CGA_WHITE
		)


## Cursor de entrada do sign-on: moldura preta de 8 px de largura em x, com
## topo em y=144, laterais e barra central (x+3..x+4) até y=153 (a base
## coincide com o fim da caixa). Medido em `signon.png`/`signon_typed.png`.
func _draw_sign_on_cursor(x: int) -> void:
	draw_rect(Rect2(float(x + 1), 144.0, 6.0, 1.0), CGA_BLACK, true)
	draw_rect(Rect2(float(x), 145.0, 2.0, 9.0), CGA_BLACK, true)
	draw_rect(Rect2(float(x + 3), 146.0, 2.0, 8.0), CGA_BLACK, true)
	draw_rect(Rect2(float(x + 6), 145.0, 2.0, 9.0), CGA_BLACK, true)


## Atribuição (F10a §1, §3 e §4): mesmo chrome/cabeçalho do sign-on, caixa
## branca do FLASH em (28,33)-(147,153), título em (30,34) e corpo em x=30 com
## quebra de 104 px. A mensagem "Press any key / to continue." fica no painel
## direito inferior, centrada em x=230 com origens y=163/173.
func _draw_assignment() -> void:
	_draw_classic_chrome()
	if _terminal_texture != null:
		draw_texture(_terminal_texture, Vector2(20.0, 32.0))
	var headquarters: String = str(pack.get_program_strings().get("headquarters", "HEADQUARTERS"))
	_draw_centered_line_classic(headquarters, float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	draw_rect(Rect2(28.0, 33.0, 120.0, 121.0), CGA_WHITE, true)
	var lines: PackedStringArray = font.wrap_text(
		flow.current_page_text(), ASSIGNMENT_BODY_WRAP_WIDTH
	)
	# As páginas do original começam com retornos de controle (e o byte de
	# controle entre parágrafos vira uma linha vazia). A captura mostra a
	# primeira linha de conteúdo em y=34 e a linha vazia seguinte em y=44, então
	# as linhas vazias iniciais não ocupam espaço na caixa.
	var first_line: int = 0
	while first_line < lines.size() and lines[first_line].strip_edges().is_empty():
		first_line += 1
	for index: int in range(first_line, lines.size()):
		_draw_text_line(
			lines[index],
			30.0,
			34.0 + float(index - first_line) * float(font.line_height),
			CGA_BLACK
		)
	_draw_sign_on_cursor(30)
	_draw_wait_continue_footer()


func _draw_city() -> void:
	if flow.hall_of_fame_open:
		_draw_hall_of_fame()
		return
	if flow.roster_open:
		# F30b (§9.11): Ctrl-L reusa a página do roster do epílogo (F30).
		_draw_roster_screen()
		return
	if flow.roster_delete_open:
		# F9 (§9.11): menu CTRL-D (0x210dc) = a mesma página do roster com o
		# rodapé 0xE225 e a barra de seleção; vazio = 0xE28D + 0xE203.
		_draw_roster_delete_menu()
		return
	match flow.screen:
		FlowScript.Screen.TRAVEL:
			_draw_travel()
		FlowScript.Screen.MAP:
			_draw_map()
		FlowScript.Screen.WARRANT:
			_draw_warrant()
		FlowScript.Screen.OUTCOME:
			_draw_outcome()
		FlowScript.Screen.NEXT_CASE:
			_draw_next_case()
		_:
			_draw_city_menu()


## Tela de cidade (F10a §1, §3 e §5): chrome compartilhado, ilustração
## preenchendo o interior P2 em (20,32), descrição em (164,12) com passo de
## 10 px e quebra de 128 px, e menu no painel P4 com barra de destaque em
## x=168..291, y=151+11·(i−1), itens centrados em x=230 com origem
## y=152+11·(i−1).
func _draw_city_menu() -> void:
	_draw_classic_chrome()
	if _city_texture != null:
		draw_texture(_city_texture, Vector2(20.0, 32.0))
	_draw_centered_line_classic(flow.city_name.to_upper(), float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	# A mensagem da testemunha substitui a descricao no painel direito, como no
	# original; nao existe popup nem caixa desenhada.
	_draw_right_panel()
	# Sobreposição de conexões (F16): painel opaco com a geometria medida em
	# `city_connections.png` (§6). A captura mostra só os nomes dos destinos;
	# as horas não entram para não estourar o interior de 104 px.
	if flow.connections_visible:
		var entries: Array = flow.get_connections()
		var layout: Dictionary = connections_panel_layout(entries.size())
		var frame_rect: Rect2 = layout.get("frame", CONNECTIONS_PANEL_RECT)
		_opaque_panel(frame_rect, int(layout.get("border", 1)))
		var line_y: Array = layout.get("line_y", []) as Array
		for index: int in range(mini(entries.size(), line_y.size())):
			var entry: Dictionary = entries[index] as Dictionary
			var label: String = str(entry.get("name", ""))
			var origin: int = connections_line_origin(font.measure_line(FontScript.clean_text(label)))
			_draw_text_line(label, float(origin), float(line_y[index]), CGA_WHITE)
	_draw_city_menu_items(flow.menu_index)


## Painel direito (P3) da cidade e do Investigate (F21, F25c): a mensagem da
## testemunha, quando existir, substitui a descrição no mesmo retângulo.
func _draw_right_panel() -> void:
	_draw_text_block(
		city_right_panel_text(flow.city_description, flow.map_message),
		INVESTIGATE_MESSAGE_ORIGIN.x,
		INVESTIGATE_MESSAGE_ORIGIN.y,
		float(right_panel_wrap_width(flow.map_message)),
		CGA_WHITE
	)


## Itens do menu da cidade no painel P4. `highlight_index` = -1 desenha sem
## barra de destaque (a tela Investigate do original não destaca o item).
func _draw_city_menu_items(highlight_index: int) -> void:
	var connections_key: String = (
		"menu_hide_connections" if flow.connections_visible else "menu_see_connections"
	)
	var labels: Array[String] = [
		str(pack.get_program_strings().get(connections_key, "")),
		str(pack.get_program_strings().get("menu_depart", "")),
		str(pack.get_program_strings().get("menu_investigate", "")),
		str(pack.get_program_strings().get("menu_interpol", "")),
	]
	for index: int in range(labels.size()):
		var item_y: float = 152.0 + float(index * 11)
		if index == highlight_index:
			draw_rect(Rect2(168.0, 151.0 + float(index * 11), 124.0, 11.0), CGA_WHITE, true)
			_draw_centered_line_classic(
				labels[index], float(CLASSIC_RIGHT_CENTER_X), item_y, CGA_BLACK
			)
		else:
			_draw_centered_line_classic(
				labels[index], float(CLASSIC_RIGHT_CENTER_X), item_y, CGA_WHITE
			)


## Layout puro da lista de viagem (F24), sem desenho, para os testes. A
## moldura cresce com a contagem `n` (11·n + 10 px); a barra de seleção e a
## linha de texto de cada destino usam o passo de 11 px.
static func travel_list_layout(count: int) -> Dictionary:
	var rows: int = maxi(count, 0)
	var frame: Rect2 = Rect2(
		TRAVEL_LIST_FRAME_ORIGIN,
		Vector2(float(TRAVEL_LIST_FRAME_WIDTH), float(TRAVEL_LIST_ROW_STEP * rows + 10))
	)
	var bars: Array = []
	var text_y: Array = []
	for index: int in range(rows):
		var row_offset: float = float(index * TRAVEL_LIST_ROW_STEP)
		bars.append(Rect2(
			TRAVEL_LIST_BAR_X,
			TRAVEL_LIST_BAR_FIRST_Y + row_offset,
			TRAVEL_LIST_BAR_WIDTH,
			float(TRAVEL_LIST_ROW_STEP)
		))
		text_y.append(TRAVEL_LIST_TEXT_FIRST_Y + row_offset)
	return {
		"frame": frame,
		"border": TRAVEL_LIST_BORDER,
		"bars": bars,
		"text_y": text_y,
		"center_x": CONNECTIONS_LINE_CENTER_X,
	}


## Tela de viagem (F24; medida em §9.4): chrome da cidade, placa do mapa-múndi
## abaixo, descrição da cidade atual no painel direito e lista de destinos
## sobre a arte de P2. Sem cabeçalho de ação, sem moldura antiga e sem marcador
## `>`; a seleção é a barra invertida. O marcador do mapa não é desenhado: a
## regra não está provada (§9.4, [unk]).
func _draw_travel() -> void:
	_draw_classic_chrome()
	if _city_texture != null:
		draw_texture(_city_texture, Vector2(20.0, 32.0))
	_draw_centered_line_classic(flow.city_name.to_upper(), float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	_draw_text_block(
		flow.city_description,
		TRAVEL_DESCRIPTION_ORIGIN.x,
		TRAVEL_DESCRIPTION_ORIGIN.y,
		float(CITY_DESCRIPTION_WRAP_WIDTH),
		CGA_WHITE
	)
	var entries: Array = flow.get_travel_entries()
	var layout: Dictionary = travel_list_layout(entries.size())
	_opaque_panel(layout.get("frame", Rect2()), int(layout.get("border", TRAVEL_LIST_BORDER)))
	var bars: Array = layout.get("bars", []) as Array
	var text_rows: Array = layout.get("text_y", []) as Array
	for index: int in range(entries.size()):
		var entry: Dictionary = entries[index] as Dictionary
		var label: String = FontScript.clean_text(str(entry.get("name", "")))
		var origin: int = connections_line_origin(font.measure_line(label))
		if index == flow.travel_index:
			draw_rect(bars[index] as Rect2, CGA_WHITE, true)
			_draw_text_line(label, float(origin), float(text_rows[index]), CGA_BLACK)
		else:
			_draw_text_line(label, float(origin), float(text_rows[index]), CGA_WHITE)
	draw_rect(TRAVEL_MAP_PLATE, CGA_WHITE, true)
	if _map_texture == null:
		_map_texture = pack.load_resource_texture(TRAVEL_MAP_RESOURCE_ID)
	if _map_texture != null:
		draw_texture(_map_texture, TRAVEL_MAP_ORIGIN)
	# Medido em §9.4: abaixo da placa a faixa y193..195 (x28..295) e a coluna
	# x296..299 entre y90 e y195 são pretas na captura, não arte de P2.
	draw_rect(Rect2(28.0, 193.0, 268.0, 3.0), CGA_BLACK, true)
	draw_rect(Rect2(296.0, 90.0, 4.0, 106.0), CGA_BLACK, true)


## Layout puro da lista Investigate (F25), sem desenho, para os testes. Cada
## local tem um ícone 40×22 na faixa y102 (origem x = 24 + 44·i), e a linha de
## texto usa a barra de 120×11 em (28, 162 + 11·i) com o texto em y = 163 + 11·i.
static func investigate_list_layout(count: int) -> Dictionary:
	var rows: int = maxi(count, 0)
	var icons: Array = []
	var bars: Array = []
	var text_y: Array = []
	for index: int in range(rows):
		icons.append(Rect2(
			Vector2(
				INVESTIGATE_ICON_FIRST_X + float(index) * INVESTIGATE_ICON_STEP_X,
				INVESTIGATE_ICON_Y
			),
			INVESTIGATE_ICON_SIZE
		))
		var row_offset: float = float(index * INVESTIGATE_ROW_STEP)
		bars.append(Rect2(
			INVESTIGATE_BAR_X,
			INVESTIGATE_BAR_FIRST_Y + row_offset,
			INVESTIGATE_BAR_WIDTH,
			float(INVESTIGATE_ROW_STEP)
		))
		text_y.append(INVESTIGATE_TEXT_FIRST_Y + row_offset)
	return {
		"panel": INVESTIGATE_LIST_PANEL_RECT,
		"icons": icons,
		"bars": bars,
		"text_y": text_y,
		"center_x": CONNECTIONS_LINE_CENTER_X,
	}


## Tela Investigate (F25; medida em §9.5): chrome da cidade, arte da cidade
## só em y32..89 (cantos inferiores brancos), descrição no painel P3 e, no P2
## inferior, a caixa preta com um ícone por local e a lista com barra
## invertida. O P4 segue sem destaque, como na captura. Sem cabeçalho cinza,
## sem moldura e sem numeração.
## F25c (§9.5b, q03_reopen_inv): a mensagem da testemunha da última
## investigação continua no P3 ao reabrir o Investigate; sem mensagem, o P3 é a
## descrição da cidade. A barra começa no slot 0 (reabertura não provada, [unk]).
## `outcome_mode` (F28): P2 e lista do mapa sem seleção e sem descrição em P3,
## porque o desfecho põe a etapa da prisão no P3 (25_outcome_0).
func _draw_map(outcome_mode: bool = false) -> void:
	_draw_classic_chrome()
	if _city_texture != null:
		draw_texture_rect_region(
			_city_texture,
			INVESTIGATE_PICTURE_RECT,
			Rect2(Vector2.ZERO, INVESTIGATE_PICTURE_RECT.size)
		)
	_carve_picture_bottom_corners()
	_draw_centered_line_classic(flow.city_name.to_upper(), float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	if not outcome_mode:
		_draw_right_panel()
	draw_rect(INVESTIGATE_SEPARATOR_RECT, CGA_WHITE, true)
	draw_rect(INVESTIGATE_LIST_PANEL_RECT, CGA_WHITE, true)
	_carve_panel(INVESTIGATE_LIST_PANEL_RECT)
	var count: int = flow.get_clue_count()
	var layout: Dictionary = investigate_list_layout(count)
	var icons: Array = layout.get("icons", []) as Array
	var bars: Array = layout.get("bars", []) as Array
	var text_rows: Array = layout.get("text_y", []) as Array
	var selected: int = -1 if outcome_mode else flow.map_index
	for index: int in range(count):
		var location: String = flow.get_clue_location(index)
		var landmark: Texture2D = _landmark_texture(location)
		if landmark != null:
			draw_texture(landmark, (icons[index] as Rect2).position)
		var label: String = FontScript.clean_text(location)
		var origin: int = connections_line_origin(font.measure_line(label))
		if index == selected:
			draw_rect(bars[index] as Rect2, CGA_WHITE, true)
			_draw_text_line(label, float(origin), float(text_rows[index]), CGA_BLACK)
		else:
			_draw_text_line(label, float(origin), float(text_rows[index]), CGA_WHITE)
	_draw_city_menu_items(-1)


## Quebra do painel direito (F21, F25c): 132 px com mensagem da testemunha,
## 128 px com a descrição da cidade. Puro para os testes.
static func right_panel_wrap_width(message: String) -> int:
	return (
		CITY_DESCRIPTION_WRAP_WIDTH
		if message.is_empty()
		else INVESTIGATE_MESSAGE_WRAP_WIDTH
	)


## Os cantos inferiores da arte de P2 são brancos na captura: o recorte
## arredondado do painel (mesmos valores de `PANEL_CORNER_INSETS`, contados a
## partir da base y=89) mostra o cromo branco. Medido em `01_inv_menu.png`:
## y89 x20..25 e x150..155 brancos; y84 com inset 1 (x20 e x155).
func _carve_picture_bottom_corners() -> void:
	var bottom: int = int(INVESTIGATE_PICTURE_RECT.position.y + INVESTIGATE_PICTURE_RECT.size.y) - 1
	var left: float = INVESTIGATE_PICTURE_RECT.position.x
	var right: float = left + INVESTIGATE_PICTURE_RECT.size.x - 1.0
	for from_bottom: int in range(PANEL_CORNER_INSETS.size()):
		var inset: int = int(PANEL_CORNER_INSETS[from_bottom])
		if inset <= 0:
			continue
		var row_y: float = float(bottom - from_bottom)
		draw_rect(Rect2(left, row_y, float(inset), 1.0), CGA_WHITE, true)
		draw_rect(Rect2(right - float(inset) + 1.0, row_y, float(inset), 1.0), CGA_WHITE, true)


## Ícone do local na tela Investigate. Devolve null quando o local não está
## provado em `INVESTIGATE_LANDMARK_BY_LOCATION` (a posição fica vazia).
func _landmark_texture(location: String) -> Texture2D:
	if not INVESTIGATE_LANDMARK_BY_LOCATION.has(location):
		return null
	var resource_id: int = int(INVESTIGATE_LANDMARK_BY_LOCATION[location])
	if not _landmark_textures.has(resource_id):
		_landmark_textures[resource_id] = pack.load_resource_texture(resource_id)
	return _landmark_textures[resource_id] as Texture2D


## Tela do computador de mandados (F26; medida em §9.6): chrome e cabeçalho da
## cidade como no resto do 1986; terminal à esquerda (textura 1001 com o papel
## branco e a linha de entrada); CRIME COMPUTER em P3 com campos sem `---`,
## barra invertida no campo atual (enquanto se edita) e `---COMPUTE---`; P4 com
## "Visit Interpol" destacado só depois de computar, como na captura 20.
func _draw_warrant() -> void:
	_draw_classic_chrome()
	if _terminal_texture != null:
		draw_texture(_terminal_texture, Vector2(20.0, 32.0))
	_draw_centered_line_classic(flow.city_name.to_upper(), float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	_draw_warrant_terminal()
	_draw_warrant_computer()
	_draw_city_menu_items(WARRANT_MENU_INTERPOL_INDEX if _warrant_computed() else -1)


## Verdadeiro depois de `warrant_compute` (há texto de resultado). Nesse estado
## o foco volta ao menu: some a barra dos campos e o P4 destaca "Visit Interpol".
func _warrant_computed() -> bool:
	return not flow.warrant_message.is_empty()


## Linhas do papel do terminal (F26; §9.6). Começa com "READY."; sem resultado é
## só isso. Com mandado emitido: "Suspect:", o nome, uma linha em branco, a
## frase de emissão quebrada e o nome de novo. Sem mandado (resultado 1: eliminado;
## resultado 3: vários suspeitos) a mensagem do fluxo entra depois de "READY.":
## F27 (§9.7) prova "Wait...", "Suspects:" e um nome por linha no ramo 3.
func warrant_transcript_lines() -> Array:
	var program: Dictionary = pack.get_program_strings()
	var lines: Array = []
	lines.append_array(_terminal_wrap(str(program.get("warrant_ready", ""))))
	if not _warrant_computed():
		return lines
	var name_text: String = flow.get_warrant_summary()
	if name_text.is_empty():
		for raw: String in flow.warrant_message.split("\r", false):
			lines.append_array(_terminal_wrap(raw))
		return lines
	lines.append_array(_terminal_wrap(str(program.get("warrant_suspect", ""))))
	lines.append_array(_terminal_wrap(name_text))
	lines.append("")
	lines.append_array(_terminal_wrap(str(program.get("warrant_issued", ""))))
	lines.append_array(_terminal_wrap(name_text))
	return lines


## Quebra uma string do pacote no papel do terminal. Tira o `\r` final e linhas
## vazias; a quebra usa a mesma regra da atribuição (F10a §7).
func _terminal_wrap(raw: String) -> Array:
	var lines: Array = []
	var clean: String = FontScript.clean_text(raw).replace("\r", "").strip_edges()
	if clean.is_empty():
		return lines
	for piece: String in font.wrap_text(clean, WARRANT_WRAP_WIDTH):
		lines.append(piece)
	return lines


## Papel do terminal: retângulo branco de x28..147 até y=153, linhas de texto em
## x=30 e cursor de entrada em (30,144). As linhas ficam alinhadas por baixo
## (última em y=134); o papel começa 11 px acima da primeira linha.
func _draw_warrant_terminal() -> void:
	var lines: Array = warrant_transcript_lines()
	var layout: Dictionary = warrant_paper_layout(lines.size())
	draw_rect(layout.get("paper", Rect2()) as Rect2, CGA_WHITE, true)
	var dropped: int = int(layout.get("dropped", 0))
	var line_y: Array = layout.get("line_y", []) as Array
	var shown: int = mini(line_y.size(), lines.size() - dropped)
	for index: int in range(shown):
		_draw_text_line(str(lines[dropped + index]), WARRANT_TEXT_X, float(line_y[index]), CGA_BLACK)
	_draw_sign_on_cursor(int(WARRANT_TEXT_X))


## Campos e COMPUTE em P3. Sem barra quando há resultado (o foco saiu do P3).
func _draw_warrant_computer() -> void:
	var program: Dictionary = pack.get_program_strings()
	_draw_text_line(
		FontScript.clean_text(str(program.get("warrant_title", ""))),
		WARRANT_PANEL_TEXT_X,
		WARRANT_TITLE_Y,
		CGA_WHITE
	)
	var editing: bool = not _warrant_computed()
	for index: int in range(5):
		var label: String = flow.get_warrant_field_label(index)
		var value: String = flow.get_warrant_field_text(index)
		var text: String = label + ":"
		if not value.is_empty():
			text = "%s: %s" % [label, value]
		_draw_warrant_row(text, index, editing and flow.warrant_field_index == index)
	_draw_warrant_row(
		str(program.get("menu_compute", "")),
		WARRANT_COMPUTE_ROW,
		editing and flow.warrant_field_index == 5
	)


## Uma linha de P3: texto em x=170 com cap-top em `warrant_row_cap_y(row)`; se
## `selected`, barra branca de 124×11 em x=168 com o texto invertido.
func _draw_warrant_row(text: String, row: int, selected: bool) -> void:
	var cap_y: float = warrant_row_cap_y(row)
	if selected:
		draw_rect(warrant_row_bar(row), CGA_WHITE, true)
		_draw_text_line(text, WARRANT_PANEL_TEXT_X, cap_y, CGA_BLACK)
	else:
		_draw_text_line(text, WARRANT_PANEL_TEXT_X, cap_y, CGA_WHITE)


## Cap-top de uma linha de P3 (F26). A linha 5 fica em branco; os campos são
## 0..4 e `---COMPUTE---` é a linha 6 (`WARRANT_COMPUTE_ROW`).
static func warrant_row_cap_y(row: int) -> float:
	return WARRANT_ROW_FIRST_Y + float(row * WARRANT_ROW_STEP)


## Barra invertida de uma linha de P3: 124×11, um pixel acima do cap-top.
static func warrant_row_bar(row: int) -> Rect2:
	return Rect2(
		WARRANT_BAR_X,
		warrant_row_cap_y(row) - 1.0,
		WARRANT_BAR_WIDTH,
		float(WARRANT_ROW_STEP)
	)


## Layout puro do papel do terminal (F26), sem desenho, para os testes. Recebe o
## número de linhas de texto e devolve o retângulo do papel, o cap-top das
## linhas visíveis e quantas linhas do início saíram do papel. Até
## `WARRANT_MAX_LINES` linhas cabem; o papel para no topo de P2 (`WARRANT_PAPER_CLIP_Y`).
## Mais que isso: as mais antigas são descartadas (F27, §9.7).
static func warrant_paper_layout(line_count: int) -> Dictionary:
	var visible: int = clampi(line_count, 1, WARRANT_MAX_LINES)
	var line_y: Array = []
	for index: int in range(visible):
		line_y.append(
			WARRANT_TEXT_LAST_Y - WARRANT_TEXT_STEP_Y * float(visible - 1 - index)
		)
	var top: float = maxf(float(line_y[0]) - WARRANT_PAPER_LEAD, WARRANT_PAPER_CLIP_Y)
	return {
		"paper": Rect2(
			WARRANT_PAPER_X,
			top,
			WARRANT_PAPER_WIDTH,
			WARRANT_PAPER_BOTTOM_Y + 1.0 - top
		),
		"line_y": line_y,
		"dropped": maxi(line_count - visible, 0),
	}


## Desfecho (F28, §9.8). Etapas da prisão sobre o mapa de Investigate ("There
## goes the suspect!", perseguição, JAIL) e depois o papel do epílogo no
## terminal, com JAIL em P3 e "Press any key to continue." em P4. A página do
## roster é a tela cheia de `_draw_roster_screen` (F30, §9.10).
func _draw_outcome() -> void:
	var page: String = flow.get_outcome_page_text()
	if page == FlowScript.OUTCOME_PAGE_ROSTER:
		_draw_roster_screen()
		return
	if flow.get_outcome_stage() < FlowScript.OUTCOME_STAGE_COUNT:
		_draw_outcome_stage(flow.get_outcome_stage())
		return
	_draw_outcome_transcript()


## Largura da moldura do roster: último x cinza à esquerda na linha de distância
## `from_edge` (0 = borda de cima ou de baixo). Pura para os testes.
static func roster_frame_run_end(from_edge: int) -> int:
	var index: int = from_edge - ROSTER_FRAME_BAND
	if index < 0 or index >= ROSTER_FRAME_CORNER_RUN.size():
		return ROSTER_FRAME_LEFT + ROSTER_FRAME_BAND - 1
	return int(ROSTER_FRAME_CORNER_RUN[index])


## Origem x da contagem a partir da largura do texto: centrada em
## `ROSTER_CASES_CENTER_X`, como as capturas roster_current (1 dígito em x265) e
## roster_two_digits (2 dígitos em x261). Pura para os testes.
static func roster_cases_x(text_width: int) -> float:
	return ROSTER_CASES_CENTER_X - float(int(text_width / 2.0))


## Barra de seleção do menu CTRL-D para a linha 1-based `index`: y =
## 35 + 11·(index−1), x28..291 (264 px). Pura para os testes; a captura
## ctrl_d_menu_move tem a 2.ª linha em y46..56.
static func roster_bar_rect(index: int) -> Rect2:
	return Rect2(
		ROSTER_BAR_X,
		ROSTER_BAR_FIRST_Y + ROSTER_ROW_STEP_Y * float(index - 1),
		ROSTER_BAR_WIDTH,
		ROSTER_BAR_HEIGHT
	)


## Página do roster (26_9, F30 §9.10): tela cheia, sem o chrome da cidade. A
## moldura é desenhada linha a linha por causa dos cantos recortados; o texto
## usa a posição medida na captura (títulos centrados, colunas fixas).
## F9 (§9.11): o menu CTRL-D reusa a mesma página com `footer_key` 0xE225 (ou
## nenhum rodapé depois de apagar) e a barra de seleção em `highlight_index`
## (1-based; 0 = sem barra).
func _draw_roster_screen(footer_key: String = "roster_continue", highlight_index: int = 0) -> void:
	_draw_roster_frame()
	var strings: Dictionary = pack.get_program_strings()
	_draw_centered_line_classic(
		str(strings.get("roster_title", "")), ROSTER_TITLE_CENTER_X, ROSTER_TITLE_Y, CGA_WHITE
	)
	draw_rect(ROSTER_TITLE_UNDERLINE, CGA_MAGENTA, true)
	_draw_text_line(str(strings.get("roster_name", "")), ROSTER_NAME_X, ROSTER_HEADER_Y, CGA_WHITE)
	_draw_text_line(str(strings.get("roster_rank", "")), ROSTER_RANK_X, ROSTER_HEADER_Y, CGA_WHITE)
	_draw_text_line(
		str(strings.get("roster_cases", "")), ROSTER_CASES_HEADER_X, ROSTER_HEADER_Y, CGA_WHITE
	)
	for underline: Rect2 in ROSTER_HEADER_UNDERLINES:
		draw_rect(underline, CGA_MAGENTA, true)
	var records: Array = flow.get_roster_lines()
	for index: int in range(records.size()):
		var record: Dictionary = records[index] as Dictionary
		var y: float = ROSTER_ROW_FIRST_Y + ROSTER_ROW_STEP_Y * float(index)
		var name_text: String = str(record.get("name", ""))
		var row_color: Color = CGA_WHITE
		if index + 1 == highlight_index and not name_text.begins_with("~"):
			# Barra cheia y35..45, x28..291; texto preto (inversão 0x0F).
			draw_rect(roster_bar_rect(index + 1), CGA_WHITE, true)
			row_color = CGA_BLACK
		_draw_text_line(name_text, ROSTER_NAME_X, y, row_color)
		_draw_text_line(str(record.get("rank", "")), ROSTER_RANK_X, y, row_color)
		var cases_text: String = str(int(record.get("cases", 0)))
		_draw_text_line(
			cases_text, roster_cases_x(font.measure_line(cases_text)), y, row_color
		)
	if footer_key.is_empty():
		return
	_draw_centered_line_classic(
		str(strings.get(footer_key, "")), ROSTER_TITLE_CENTER_X, ROSTER_FOOTER_Y, CGA_WHITE
	)


## F9 (§9.11, 0x210dc): menu CTRL-D. Com registros: roster + rodapé 0xE225 e a
## barra de seleção; depois de apagar, o roster é redesenhado sem rodapé nem
## barra (0x211aa) até a próxima tecla. Vazio: mensagem 0xE28D no rect 0x22
## (mesma faixa do Hall vazio, y=95) + rodapé 0xE203 (qualquer tecla).
func _draw_roster_delete_menu() -> void:
	var strings: Dictionary = pack.get_program_strings()
	if flow.get_roster_delete_count() <= 0:
		_draw_roster_screen()
		_draw_centered_line_classic(
			str(strings.get("roster_empty", "")), ROSTER_TITLE_CENTER_X, HALL_EMPTY_Y, CGA_WHITE
		)
		return
	if flow.roster_delete_bar_hidden:
		_draw_roster_screen("")
		return
	_draw_roster_screen("roster_delete_footer", flow.roster_delete_index)


func _draw_roster_frame() -> void:
	var inner_width: float = float(ROSTER_FRAME_RIGHT - ROSTER_FRAME_LEFT + 1)
	for y: int in range(ROSTER_FRAME_BOTTOM + 1):
		var from_edge: int = mini(y, ROSTER_FRAME_BOTTOM - y)
		if from_edge < ROSTER_FRAME_BAND:
			draw_rect(Rect2(float(ROSTER_FRAME_LEFT), float(y), inner_width, 1.0), CGA_WHITE, true)
			continue
		var run_end: int = roster_frame_run_end(from_edge)
		var run_width: float = float(run_end - ROSTER_FRAME_LEFT + 1)
		draw_rect(Rect2(float(ROSTER_FRAME_LEFT), float(y), run_width, 1.0), CGA_WHITE, true)
		draw_rect(
			Rect2(float(ROSTER_FRAME_LEFT + ROSTER_FRAME_RIGHT - run_end), float(y), run_width, 1.0),
			CGA_WHITE,
			true
		)


## F7 (§9.11): Hall da Fama (Ctrl-F). Textos do pacote (0xE24C, 0xE26C, 0xE203);
## o sublinhado é o do título, medido pela largura do texto como a rotina
## original (`draw_roster_divider`/`measure_text`).
func _draw_hall_of_fame() -> void:
	_draw_roster_frame()
	var strings: Dictionary = pack.get_program_strings()
	var title: String = str(strings.get("hall_title", ""))
	_draw_centered_line_classic(title, ROSTER_TITLE_CENTER_X, HALL_TITLE_Y, CGA_WHITE)
	var title_width: int = font.measure_line(FontScript.clean_text(title))
	var title_left: int = int(ROSTER_TITLE_CENTER_X) - int(title_width / 2.0)
	draw_rect(
		Rect2(float(title_left), HALL_UNDERLINE_Y, float(title_width), HALL_UNDERLINE_HEIGHT),
		CGA_MAGENTA,
		true
	)
	var names: PackedStringArray = flow.get_hall_of_fame_lines()
	if names.is_empty():
		_draw_centered_line_classic(
			str(strings.get("hall_empty", "")), ROSTER_TITLE_CENTER_X, HALL_EMPTY_Y, CGA_WHITE
		)
	for index: int in range(names.size()):
		var origin: Vector2 = hall_entry_origin(index)
		_draw_text_line(names[index], origin.x, origin.y, CGA_WHITE)
	_draw_centered_line_classic(
		str(strings.get("hall_continue", "")), ROSTER_TITLE_CENTER_X, ROSTER_FOOTER_Y, CGA_WHITE
	)


## Origem da entrada `index` do Hall: pares à esquerda, ímpares à direita, uma
## linha a cada dois registros. Pura para os testes.
static func hall_entry_origin(index: int) -> Vector2:
	var column_x: int = HALL_LEFT_X if index % 2 == 0 else HALL_RIGHT_X
	var row_y: int = HALL_ROW_FIRST_Y + HALL_ROW_STEP_Y * (index / 2)
	return Vector2(float(column_x), float(row_y))


func _is_hall_of_fame_key(event: InputEventKey) -> bool:
	if not event.ctrl_pressed or flow.state != FlowScript.State.CITY:
		return false
	if flow.screen != FlowScript.Screen.CITY_MENU:
		return false
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	return code == KEY_F


## F30b (§9.11, 0x0C): Ctrl-L só no menu principal da cidade, como o Ctrl-F.
func _is_roster_key(event: InputEventKey) -> bool:
	if not event.ctrl_pressed or flow.state != FlowScript.State.CITY:
		return false
	if flow.screen != FlowScript.Screen.CITY_MENU:
		return false
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	return code == KEY_L


## F9 (§9.11, 0x04): Ctrl-D só no menu principal da cidade, como Ctrl-F/L.
func _is_roster_delete_key(event: InputEventKey) -> bool:
	if not event.ctrl_pressed or flow.state != FlowScript.State.CITY:
		return false
	if flow.screen != FlowScript.Screen.CITY_MENU:
		return false
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	return code == KEY_D


## F9 (§9.11, 0x234dc): teclas do menu CTRL-D, conforme o assembly: ENTER
## (0x0D) confirma; ESC (0x1B) aborta; ↑/← sobem (−1) e ↓/→ descem (+1), pelas
## setas AH 0x48/0x4B/0x4D/0x50; ESPAÇO (0x20) desce (+1, 0x234e7→0x23510).
## Qualquer outra tecla não faz nada (0x234f3 devolve 0). KP-Enter, mouse e
## '<'/'>' (0x3C/0x3E, origem no mouse) ficam fora desta fatia.
func _handle_roster_delete_key(event: InputEventKey) -> void:
	if flow.get_roster_delete_count() <= 0:
		# Menu vazio: qualquer tecla sai (0x2113d/0x28a8).
		flow.close_roster_delete()
		return
	# A próxima tecla repõe a barra que 0x211aa deixou fora da tela; ENTER pode
	# escondê-la de novo ao apagar.
	flow.roster_delete_bar_hidden = false
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	if code == KEY_ESCAPE:
		flow.close_roster_delete()
	elif code == KEY_ENTER:
		flow.roster_delete_apply()
	elif code == KEY_UP or code == KEY_LEFT:
		flow.roster_delete_move(-1)
	elif code == KEY_DOWN or code == KEY_RIGHT or code == KEY_SPACE:
		flow.roster_delete_move(1)


## Etapas 0..2: P2 é o mapa sem seleção; P3 tem a frase, a perseguição ou a
## JAIL; P4 é o menu normal sem destaque (25_outcome_0/2/7).
func _draw_outcome_stage(stage: int) -> void:
	_draw_map(true)
	if stage == FlowScript.OUTCOME_STAGE_ARREST:
		var text: String = str(pack.get_program_strings().get("suspect_fled", ""))
		_draw_text_block(
			FontScript.clean_text(text),
			OUTCOME_STAGE_TEXT_ORIGIN.x,
			OUTCOME_STAGE_TEXT_ORIGIN.y,
			float(OUTCOME_STAGE_TEXT_WRAP),
			CGA_WHITE
		)
	elif stage == FlowScript.OUTCOME_STAGE_CHASE:
		_draw_outcome_chase()
	else:
		_draw_outcome_jail()


## Perseguição (25_outcome_2): sprite 2008 em (160,78). O canto inferior de P3
## fica branco por cima do sprite, como o cromo (6+3+2+1+1+1 px).
func _draw_outcome_chase() -> void:
	var sprite: Texture2D = _outcome_texture(OUTCOME_CHASE_RESOURCE_ID)
	if sprite != null:
		draw_texture(sprite, OUTCOME_CHASE_ORIGIN)
	_restore_panel_bottom_corners(OUTCOME_PANEL_RECT)


## JAIL (25_outcome_7): arte 2026 em (180,12) e figuras 2027 em (204,82).
func _draw_outcome_jail() -> void:
	var jail: Texture2D = _outcome_texture(OUTCOME_JAIL_RESOURCE_ID)
	if jail != null:
		draw_texture(jail, OUTCOME_JAIL_ORIGIN)
	var figures: Texture2D = _outcome_texture(OUTCOME_JAIL_FIGURES_RESOURCE_ID)
	if figures != null:
		draw_texture(figures, OUTCOME_JAIL_FIGURES_ORIGIN)


## Papel do epílogo (26_6, 26_10): terminal 1001 em (20,32), papel e cursor
## como no mandado (F26), JAIL em P3 quando há prisão e a caixa de espera em P4.
func _draw_outcome_transcript(next_case: bool = false) -> void:
	_draw_classic_chrome()
	if _terminal_texture != null:
		draw_texture(_terminal_texture, Vector2(20.0, 32.0))
	_draw_centered_line_classic(
		flow.city_name.to_upper(), float(CLASSIC_HEADER_CENTER_X), 7.0, CGA_WHITE
	)
	_draw_centered_line_classic(
		flow.get_header_time_text(), float(CLASSIC_HEADER_CENTER_X), 18.0, CGA_WHITE
	)
	var lines: Array = outcome_transcript_lines(next_case)
	var layout: Dictionary = warrant_paper_layout(lines.size())
	draw_rect(layout.get("paper", Rect2()) as Rect2, CGA_WHITE, true)
	var dropped: int = int(layout.get("dropped", 0))
	var line_y: Array = layout.get("line_y", []) as Array
	var shown: int = mini(line_y.size(), lines.size() - dropped)
	for index: int in range(shown):
		_draw_text_line(str(lines[dropped + index]), WARRANT_TEXT_X, float(line_y[index]), CGA_BLACK)
	_draw_sign_on_cursor(int(WARRANT_TEXT_X))
	if flow.outcome_arrest_shown():
		_draw_outcome_jail()
		# Na fase de texto aparece mais uma figura (2028) sobre a 2027: presente
		# em 26_4, 26_5, 26_6, 26_7, 26_8 e 26_10; ausente em 25_7, 26_0, 26_2 e 26_3.
		var overlay: Texture2D = _outcome_texture(OUTCOME_JAIL_TEXT_OVERLAY_RESOURCE_ID)
		if overlay != null:
			draw_texture(overlay, OUTCOME_JAIL_TEXT_OVERLAY_ORIGIN)
	if next_case:
		# F29 (§9.9, 26_11): P4 é o menu normal sem destaque, sem caixa de espera.
		_draw_city_menu_items(-1)
	else:
		_draw_outcome_wait_box()


## Linhas do papel do epílogo. Cada `\r` encerra uma linha; `¸` (espera) não
## gera linha; `\r` extra vira linha em branco, mas não há duas seguidas nem
## branco no começo. Cada linha quebra na largura do papel (104 px, F26). A
## regra vem das capturas 26_5..26_8 e 26_10 (linhas em branco entre páginas e
## entre a frase de Interpol e a promoção). `next_case` acrescenta a pergunta
## do próximo caso ao fim do papel (F29, 26_11).
func outcome_transcript_lines(next_case: bool = false) -> Array:
	var pages: Array[String] = (
		flow.get_next_case_transcript_pages() if next_case else flow.get_outcome_transcript_pages()
	)
	var parts := PackedStringArray(pages)
	var raw: String = "\r".join(parts).replace("¸", "")
	var lines: Array = []
	for piece: String in raw.split("\r"):
		var clean: String = FontScript.clean_text(piece).strip_edges()
		if clean.is_empty():
			if not lines.is_empty() and str(lines[lines.size() - 1]) != "":
				lines.append("")
			continue
		for wrapped: String in font.wrap_text(clean, WARRANT_WRAP_WIDTH):
			lines.append(wrapped)
	while not lines.is_empty() and str(lines[lines.size() - 1]) == "":
		lines.remove_at(lines.size() - 1)
	return lines


## Caixa de espera (26_6, 26_10): "Press any key" / "to continue." centradas
## em x=230 de P4, cap-tops 163 e 173.
func _draw_outcome_wait_box() -> void:
	var raw: String = str(pack.get_program_strings().get("wait_continue", ""))
	var index: int = 0
	for part: String in raw.split("\r", false):
		var clean: String = FontScript.clean_text(part).strip_edges()
		if clean.is_empty():
			continue
		_draw_centered_line_classic(
			clean,
			float(CLASSIC_RIGHT_CENTER_X),
			OUTCOME_WAIT_FIRST_Y + OUTCOME_WAIT_STEP_Y * float(index),
			CGA_WHITE
		)
		index += 1


func _outcome_texture(resource_id: int) -> Texture2D:
	if not _outcome_textures.has(resource_id):
		_outcome_textures[resource_id] = pack.load_resource_texture(resource_id)
	return _outcome_textures[resource_id] as Texture2D


## Canto inferior do painel (cromo branco), desenhado por cima de um sprite
## que passa pela borda. Mesmos insets de `PANEL_CORNER_INSETS`.
func _restore_panel_bottom_corners(rect: Rect2) -> void:
	var bottom: int = int(rect.position.y + rect.size.y) - 1
	var left: float = rect.position.x
	var right: float = left + rect.size.x - 1.0
	for from_bottom: int in range(PANEL_CORNER_INSETS.size()):
		var inset: int = int(PANEL_CORNER_INSETS[from_bottom])
		if inset <= 0:
			continue
		var row_y: float = float(bottom - from_bottom)
		draw_rect(Rect2(left, row_y, float(inset), 1.0), CGA_WHITE, true)
		draw_rect(Rect2(right - float(inset) + 1.0, row_y, float(inset), 1.0), CGA_WHITE, true)


## Próximo caso (F29, §9.9, 26_epilogue_11): a pergunta é a continuação do
## papel do terminal do epílogo, com JAIL em P3 e o menu normal em P4. Sem
## caixa modal nem botões Y/N desenhados (a entrada segue por teclas Y/N).
func _draw_next_case() -> void:
	_draw_outcome_transcript(true)


func _handle_city_key(event: InputEventKey) -> bool:
	var code: int = int(event.keycode)
	match flow.screen:
		FlowScript.Screen.CITY_MENU:
			if code == KEY_UP or code == KEY_W:
				flow.city_menu_move(-1)
			elif code == KEY_DOWN or code == KEY_S:
				flow.city_menu_move(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				if not flow.city_menu_confirm().is_empty():
					_play_cue("key_beep")
			elif code >= KEY_1 and code <= KEY_4:
				if not flow.city_menu_activate(code - KEY_1).is_empty():
					_play_cue("key_beep")
			else:
				return false
		FlowScript.Screen.TRAVEL:
			if code == KEY_ESCAPE:
				flow.close_screen()
			elif code == KEY_UP or code == KEY_W:
				flow.travel_move(-1)
			elif code == KEY_DOWN or code == KEY_S:
				flow.travel_move(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				if flow.travel_confirm():
					_play_travel()
			elif code >= KEY_1 and code <= KEY_4:
				flow.travel_index = code - KEY_1
				if flow.travel_confirm():
					_play_travel()
			else:
				return false
		FlowScript.Screen.MAP:
			if code == KEY_ESCAPE:
				flow.close_screen()
			elif code == KEY_UP or code == KEY_W:
				flow.map_move(-1)
			elif code == KEY_DOWN or code == KEY_S:
				flow.map_move(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE:
				_play_map_result(flow.map_confirm())
			elif code >= KEY_1 and code <= KEY_3:
				flow.map_index = code - KEY_1
				_play_map_result(flow.map_confirm())
			else:
				return false
		FlowScript.Screen.WARRANT:
			if code == KEY_ESCAPE:
				flow.close_screen()
			elif code == KEY_UP or code == KEY_W:
				flow.warrant_move(-1)
			elif code == KEY_DOWN or code == KEY_S:
				flow.warrant_move(1)
			elif code == KEY_LEFT or code == KEY_A:
				flow.warrant_change(-1)
			elif code == KEY_RIGHT or code == KEY_D:
				flow.warrant_change(1)
			elif code == KEY_ENTER or code == KEY_KP_ENTER or code == KEY_SPACE or code == KEY_C:
				_play_warrant_result(flow.warrant_compute())
			else:
				return false
		FlowScript.Screen.OUTCOME:
			if flow.outcome_advance():
				_play_cue("key_beep")
		FlowScript.Screen.NEXT_CASE:
			if code == KEY_Y:
				if _next_case(true):
					_play_cue("key_beep")
			elif code == KEY_N:
				if _next_case(false):
					_play_cue("key_beep")
			else:
				return false
		_:
			return false
	return true


func _handle_city_touch(local_position: Vector2) -> bool:
	match flow.screen:
		FlowScript.Screen.OUTCOME:
			if flow.outcome_advance():
				_play_cue("key_beep")
			return true
		FlowScript.Screen.NEXT_CASE:
			if Rect2(70.0, 110.0, 100.0, 40.0).has_point(local_position):
				if _next_case(true):
					_play_cue("key_beep")
				return true
			if Rect2(150.0, 110.0, 100.0, 40.0).has_point(local_position):
				if _next_case(false):
					_play_cue("key_beep")
				return true
			return false
		FlowScript.Screen.CITY_MENU:
			for index: int in range(4):
				var rect := Rect2(166.0, 150.0 + index * 10.0, 110.0, 10.0)
				if rect.has_point(local_position):
					if not flow.city_menu_activate(index).is_empty():
						_play_cue("key_beep")
					return true
			return false
		FlowScript.Screen.TRAVEL:
			for index: int in range(flow.get_travel_count()):
				var rect := Rect2(20.0, 40.0 + index * 12.0, 280.0, 12.0)
				if rect.has_point(local_position):
					flow.travel_index = index
					if flow.travel_confirm():
						_play_travel()
					return true
			if local_position.y >= 168.0:
				flow.close_screen()
				return true
			return false
		FlowScript.Screen.MAP:
			for index: int in range(flow.get_clue_count()):
				var rect := Rect2(20.0, 40.0 + index * 12.0, 280.0, 12.0)
				if rect.has_point(local_position):
					flow.map_index = index
					_play_map_result(flow.map_confirm())
					return true
			if local_position.y >= 168.0:
				flow.close_screen()
				return true
			return false
		FlowScript.Screen.WARRANT:
			for index: int in range(6):
				var rect := Rect2(20.0, 40.0 + index * 11.0, 280.0, 11.0)
				if rect.has_point(local_position):
					flow.warrant_field_index = index
					if index == 5:
						_play_warrant_result(flow.warrant_compute())
					else:
						flow.warrant_change(1)
					return true
			if local_position.y >= 168.0:
				flow.close_screen()
				return true
			return false
	return false


func _is_sound_toggle(event: InputEventKey) -> bool:
	if not event.ctrl_pressed:
		return false
	var code: int = int(event.keycode)
	if code == 0:
		code = int(event.physical_keycode)
	return code == KEY_S


## Alternancia Ctrl+S do original (0x127ee, tecla 0x13): mostra "Sound on."
## ou "Sound off." e liga/desliga os players.
func _toggle_sound() -> void:
	if sound == null:
		return
	var now_enabled: bool = sound.toggle()
	var key: String = "sound_on" if now_enabled else "sound_off"
	_sound_status = str(pack.get_program_strings().get(key, ""))
	queue_redraw()


func _notify_audio_interaction() -> void:
	if sound != null:
		sound.notify_interaction()


func _play_cue(cue: String, as_music: bool = false) -> void:
	if sound != null:
		sound.play(cue, as_music)


func _play_travel() -> void:
	# Depois da viagem a cidade mudou no fluxo; a ilustracao da tela tambem
	# precisa vir do destino, senao o jogador ve a cidade de origem.
	if flow != null and pack != null:
		_city_texture = pack.load_city_texture(flow.city_stem)
	_play_cue("flight")
	_play_cue("clock_tick")


## F12: os grupos aleatorios tem call site comprovado no original. group_1
## toca quando a investigacao acontece na cidade onde o suspeito esta
## (0x11d59, [0x4] == [0xa]); group_2 quando a cidade e a que ele acabou de
## deixar e o latch 0xEC04 esta armado (0x11d80, [0x4] == [0xe]). O campo
## `henchman_sound` cobre tambem o caso em que o original toca group_2 mas
## omite a mensagem do capanga ([0x12] >= 3).
func _play_map_result(result: Dictionary) -> void:
	if result.is_empty():
		return
	if bool(result.get("henchman_sound", false)):
		_play_random_group_cue("group_2", "investigate_arrival")
		return
	match str(result.get("kind", "")):
		"arrest", "timeout":
			_play_outcome_cue()
		"suspect_fled":
			_play_random_group_cue("group_1", "failure")
		"henchman":
			_play_random_group_cue("group_2", "investigate_arrival")
		"suspicious":
			_play_cue("investigate_theme")
		_:
			_play_cue("key_beep")


func _play_random_group_cue(group: String, fallback: String) -> void:
	if sound != null and sound.play_random_group(group):
		return
	_play_cue(fallback)


## Resultado de mandado: o original nao deixa um jingle inequivoco para este
## ponto, entao usamos o beep de confirmacao.
func _play_warrant_result(result: Dictionary) -> void:
	if not result.is_empty():
		_play_cue("key_beep")


func _play_outcome_cue() -> void:
	if flow == null or flow.engine == null:
		_play_cue("failure")
		return
	match flow.engine.outcome:
		EngineScript.Outcome.SUCCESS, EngineScript.Outcome.CARMEN:
			_play_cue("success")
		_:
			_play_cue("failure")


func _next_case(yes: bool) -> bool:
	if not flow.next_case_answer(yes):
		return false
	if not yes:
		return true
	var city_data: Dictionary = pack.load_city_data(flow.city_stem)
	flow.attach_city(city_data)
	flow.refresh_assignment_pages()
	_city_texture = pack.load_city_texture(flow.city_stem)
	return true


func _draw_touch_keyboard() -> void:
	var rects: Array[Rect2] = _touch_key_rects()
	var labels: PackedStringArray = _touch_labels()
	for index: int in range(rects.size()):
		draw_rect(rects[index], CGA_WHITE, true)
		var label: String = labels[index]
		var width: int = font.measure_line(label)
		_draw_text_line(
			label,
			rects[index].position.x + (rects[index].size.x - float(width)) * 0.5,
			rects[index].position.y + 3.0,
			CGA_BLACK
		)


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


func _draw_text_line(text: String, x: float, y: float, color: Color) -> void:
	var clean: String = FontScript.clean_text(text)
	var cursor: int = 0
	for index: int in range(clean.length()):
		var code: int = clean.unicode_at(index)
		var glyph: Dictionary = font.get_glyph(code)
		if glyph.is_empty():
			continue
		var advance: int = int(glyph.get("advance", 0))
		var rows_value: Variant = glyph.get("rows", [])
		if typeof(rows_value) == TYPE_ARRAY:
			var rows: Array = rows_value as Array
			for row_index: int in range(rows.size()):
				var row_value: Variant = rows[row_index]
				if typeof(row_value) != TYPE_ARRAY:
					continue
				var row: Array = row_value as Array
				var run_start: int = -1
				for column: int in range(mini(row.size(), advance)):
					# A captura 1986 mostra tinta tanto em 3 (11b) quanto em
					# 2 (10b); 0 é fundo. Ver F10a §3 e a comparação de F10b.
					var ink: bool = int(row[column]) >= 2
					if ink and run_start < 0:
						run_start = column
					elif not ink and run_start >= 0:
						draw_rect(
							Rect2(x + float(cursor + run_start), y + row_index,
								float(column - run_start), 1.0),
							color,
							true
						)
						run_start = -1
				if run_start >= 0:
					draw_rect(
						Rect2(x + float(cursor + run_start), y + row_index,
							float(mini(row.size(), advance) - run_start), 1.0),
						color,
						true
					)
		cursor += advance


func _draw_text_block(text: String, x: float, y: float, width: float, color: Color) -> void:
	var lines: PackedStringArray = font.wrap_text(text, int(width))
	for index: int in range(lines.size()):
		_draw_text_line(lines[index], x, y + index * font.line_height, color)


func _draw_centered_line(text: String, center_x: float, y: float, color: Color) -> void:
	var clean: String = FontScript.clean_text(text)
	var width: int = font.measure_line(clean)
	_draw_text_line(clean, center_x - float(width) * 0.5, y, color)


## Centralização do renderizador 1986: origem inteira em
## `centro - trunc(avanço / 2)`. Reproduz as tintas da captura (ex.:
## HEADQUARTERS em x=47 e "Monday, 9 a.m." em x=46 com centro 88).
func _draw_centered_line_classic(
	text: String, center_x: float, y: float, color: Color
) -> void:
	var clean: String = FontScript.clean_text(text)
	var width: int = font.measure_line(clean)
	var origin: int = int(center_x) - int(width / 2.0)
	_draw_text_line(clean, float(origin), y, color)


## Texto do painel direito da cidade: a mensagem da testemunha, quando
## existir, substitui a descrição (o original desenha no mesmo retângulo).
## Puro para os testes.
static func city_right_panel_text(description: String, message: String) -> String:
	return description if message.is_empty() else message


## Layout puro do painel de conexões (F16), sem desenho, para os testes. O
## painel é fixo; só as linhas de destino variam com `count` (2–4).
static func connections_panel_layout(count: int) -> Dictionary:
	var line_y: Array = []
	var line_count: int = clampi(count, 0, CONNECTIONS_MAX_LINES)
	for index: int in range(line_count):
		line_y.append(CONNECTIONS_LINE_START_Y + float(index) * CONNECTIONS_LINE_STEP_Y)
	var border: float = float(CONNECTIONS_PANEL_BORDER)
	return {
		"frame": CONNECTIONS_PANEL_RECT,
		"inner": Rect2(
			CONNECTIONS_PANEL_RECT.position + Vector2(border, border),
			CONNECTIONS_PANEL_RECT.size - Vector2(border * 2.0, border * 2.0)
		),
		"border": CONNECTIONS_PANEL_BORDER,
		"center_x": CONNECTIONS_LINE_CENTER_X,
		"line_y": line_y,
	}


## Origem x de uma linha de destino (F16). O centro medido é 87.5; o
## renderizador 1986 usa o inteiro 88 menos metade do avanço truncada, o que
## reproduz as tintas da captura (Reykjavik em x=60, Rio em x=46, Bangkok e
## Baghdad em x=64). Puro para os testes conferirem a geometria.
static func connections_line_origin(advance: int) -> int:
	return int(ceil(CONNECTIONS_LINE_CENTER_X)) - int(advance / 2.0)


## Operações de um painel suspenso opaco, na ordem obrigatória:
## preenchimento `CGA_BLACK` de todo o retângulo e depois a moldura branca.
## Puro para os testes conferirem a ordem sem precisar desenhar.
static func opaque_panel_ops(rect: Rect2, thickness: int) -> Array:
	return [
		{"op": "fill", "rect": rect, "color": CGA_BLACK},
		{"op": "frame", "rect": rect, "color": CGA_WHITE, "thickness": thickness},
	]


## Painel suspenso opaco: primeiro cobre o que está atrás, depois desenha a
## moldura. O texto do chamador vem obrigatoriamente depois deste helper.
func _opaque_panel(rect: Rect2, thickness: int) -> void:
	for operation_value: Variant in opaque_panel_ops(rect, thickness):
		var operation: Dictionary = operation_value as Dictionary
		var op_rect: Rect2 = operation.get("rect", Rect2())
		var op_color: Color = operation.get("color", CGA_WHITE)
		if str(operation.get("op", "")) == "fill":
			draw_rect(op_rect, op_color, true)
		else:
			_frame_rect(op_rect, op_color, int(operation.get("thickness", 1)))


func _frame_rect(rect: Rect2, color: Color, thickness: int) -> void:
	var width: float = float(thickness)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(Vector2(rect.position.x, rect.end.y - width), Vector2(rect.size.x, width)), color, true)
	draw_rect(Rect2(rect.position, Vector2(width, rect.size.y)), color, true)
	draw_rect(Rect2(Vector2(rect.end.x - width, rect.position.y), Vector2(width, rect.size.y)), color, true)
