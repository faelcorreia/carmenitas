extends RefCounted

## Fluxo determinístico título -> sign-on -> atribuição -> cidade (F5).
##
## Sem nós, sem tempo real e sem áudio. O estado é derivado do seed e dos dados
## extraídos em `data/program.json`; a ordem dos sorteios segue o binário 1986:
## cidade, suspeito (sem a Carmen), tesouro e descrição da cidade.

const RngBaseScript = preload("res://src/core/rng_base.gd")
const RngFactoryScript = preload("res://src/core/rng_factory.gd")
const Lcg32Script = preload("res://src/core/lcg32_1990.gd")
const ClockScript = preload("res://src/core/game_clock.gd")
const CaseFileScript = preload("res://src/core/case_file.gd")
const EngineScript = preload("res://src/core/case_engine.gd")
const SaveStoreScript = preload("res://src/core/save_store.gd")
const TravelGraphScript = preload("res://src/core/travel_graph.gd")

enum State { TITLE, SIGN_ON, ASSIGNMENT, CITY }

## Sub-telas dentro da cidade (F6).
enum Screen { CITY_MENU, TRAVEL, MAP, WARRANT, OUTCOME, NEXT_CASE }

## Etapas do desfecho de prisão antes das páginas de texto (F28, §9.8). A
## ordem vem de `city_map_investigate` (0x11aaa): "There goes the suspect!",
## limpa P3, perseguição, JAIL. Não é salvo: um desfecho restaurado pula as
## etapas. O tempo entre etapas não é provado; cada etapa avança com uma tecla.
const OUTCOME_STAGE_ARREST: int = 0
const OUTCOME_STAGE_CHASE: int = 1
const OUTCOME_STAGE_JAIL: int = 2
const OUTCOME_STAGE_COUNT: int = 3
## F30 (§9.10): marcador da página do roster no epílogo. Não é texto: o papel
## não o mostra e a página é desenhada como tela cheia em game_screen.gd.
const OUTCOME_PAGE_ROSTER: String = "\u0001ROSTER"
## F30 (§9.10): `DETECTIV.DAT` tem 13 registros de 0x16 (0x120 bytes com o
## contador); a página do roster não desenha mais que isso. F33 (§9.11): o
## sign-on usa o mesmo limite para recusar o 14.º registro (`CMP SI,0x0D`).
const ROSTER_MAX_LINES: int = 13

const DEFAULT_SEED: int = 1986
## Sentinela para o app sortear a semente da sessao (equivalente ao PIT).
const ENTROPY_SEED: int = -1
const MAX_NAME_LENGTH: int = 22
const START_MINUTES: int = 9 * 60
const HALL_OF_FAME_LIMIT: int = 28
const CARMEN_SOLVED_THRESHOLD: int = 13

var state: int = State.TITLE
var seed: int = DEFAULT_SEED
var detective_name: String = ""

var city_stem: String = ""
var city_name: String = ""
var city_description: String = ""
var item_name: String = ""
var suspect_index: int = 0
var suspect_name: String = ""
var suspect_sex: int = 1

var pages: Array[String] = []
var page_index: int = 0

var case_file: CaseFileScript = null
var clock: ClockScript = null

## Estado do loop de caso (F6).
var screen: int = Screen.CITY_MENU
var engine: EngineScript = null
var roster: Array = []
var hall_of_fame: Array = []
var case_number: int = 1
var menu_index: int = 0
var connections_visible: bool = false
## F7 (§9.11): Hall da Fama aberto por Ctrl-F no menu da cidade. Sobreposição
## transitória (não é salva); qualquer tecla a fecha e a cidade volta como estava.
var hall_of_fame_open: bool = false
## F30b (§9.11): página do roster aberta por Ctrl-L no menu da cidade. Também é
## sobreposição transitória (não é salva) e qualquer tecla a fecha (0x219c5).
var roster_open: bool = false
## F9 (§9.11): menu CTRL-D (0x210dc) aberto no menu principal da cidade.
## Sobreposição transitória; seleção 1-based (inicial 1), como o widget 0x23403.
var roster_delete_open: bool = false
var roster_delete_index: int = 1
## F9 (§9.11, 0x211aa): depois de apagar, o roster é redesenhado sem destaque e
## o original não repõe a barra; o port mantém a tela até a próxima tecla.
var roster_delete_bar_hidden: bool = false
## F33 (§9.11): papel impresso no sign-on (0x0588), em ordem. Cada item é a
## chave de um texto do pacote: as recusas 0xE444/0xE7C0 e o prompt 0xE4E3.
## O original acumula as chamadas no papel; só a entrada no sign-on o limpa.
var sign_on_paper: Array[String] = []
## F33 (§9.11): o ramo do Hall (0x21754) chama 0x1a51 e espera qualquer tecla
## antes de voltar ao prompt. O ramo do roster cheio (0x2179a) não espera.
var sign_on_waiting_key: bool = false
## F33 (§9.11): depois da recusa o line edit recomeça em DI=0 (0x2062F), mas o
## buffer 0x196 não é limpo: o primeiro caractere sobrescreve o nome preservado.
var sign_on_input_fresh: bool = false
var travel_index: int = 0
var map_index: int = 0
var warrant_field_index: int = 0
var warrant_message: String = ""
var map_message: String = ""
var outcome_pages: Array[String] = []
var outcome_page_index: int = 0
var outcome_stage: int = OUTCOME_STAGE_COUNT
## 1990: o epílogo é um transcript contínuo no papel (blocos impressos com
## pausa), não páginas avançadas por tecla. `outcome_style = "1990"` só é
## ligado pela ponte do pack; o 1986 continua com `outcome_pages`.
var outcome_style: String = ""
var outcome_blocks_1990: Array[Dictionary] = []
var outcome_prompt_ready: bool = false

var _rng: RngBaseScript = null
var _strings: Dictionary = {}
var _ranks: Array = []
var _rank_levels: Array = []
var _suspects: Array = []
var _day_names: Array = []
var _time_am: String = " a.m."
var _time_pm: String = " p.m."
var _program_data: Dictionary = {}
var _city_data_map: Dictionary = {}
var _cities: Array = []
var _adjacency: Array = []
var _detective_solved: int = 0
var _outcome_applied: bool = false
var _save_store: SaveStoreScript = null

## Modo de randomização fixado no início da sessão/caso (F14). Trocar a
## configuração só vale para a próxima sessão; o caso em andamento mantém o
## gerador com que começou.
var rng_mode: String = RngFactoryScript.MODE_CLASSIC
## `1986` (LCG16 e ordem cidade -> suspeito -> tesouro) ou `1990` (LCG32,
## grafo de 0xFBF6 e ordem cidade -> tesouro -> suspeito). Vem do programa;
## o caminho 1990 e' o unico que define `case_style`.
var case_style: String = "1986"


func configure(program_data: Dictionary) -> void:
	_program_data = program_data
	case_style = str(program_data.get("case_style", "1986"))
	_strings = _dictionary(program_data, "strings")
	_ranks = _array(program_data, "ranks")
	_rank_levels = _array(program_data, "rank_levels")
	_suspects = _array(program_data, "suspects")
	_day_names = _array(program_data, "day_names")
	_time_am = str(program_data.get("time_am", " a.m."))
	_time_pm = str(program_data.get("time_pm", " p.m."))
	outcome_style = str(program_data.get("outcome_style", ""))


## Dados de todas as cidades (JSON) usados pelo loop de caso.
func set_case_data(city_data_map: Dictionary) -> void:
	_city_data_map = city_data_map


## Sorteia cidade e suspeito. A cidade é escolhida na ordem do índice do
## pacote; o suspeito ignora a entrada 0 (Carmen), como o original.
## `p_rng_mode` fixa o gerador da sessão: `classic` (LCG16, padrão) ou
## `alternate` (xorshift32).
func start(case_seed: int, cities: Array, p_rng_mode: String = RngFactoryScript.MODE_CLASSIC) -> bool:
	if cities.is_empty() or _suspects.size() < 2:
		return false
	state = State.TITLE
	seed = case_seed
	rng_mode = RngFactoryScript.normalize_mode(p_rng_mode)
	detective_name = ""
	pages.clear()
	page_index = 0
	_cities = cities
	roster.clear()
	hall_of_fame.clear()
	case_number = 1
	_detective_solved = 0
	engine = null
	screen = Screen.CITY_MENU
	menu_index = 0
	connections_visible = false
	hall_of_fame_open = false
	roster_open = false
	roster_delete_open = false
	roster_delete_index = 1
	roster_delete_bar_hidden = false
	sign_on_paper.clear()
	sign_on_waiting_key = false
	sign_on_input_fresh = false
	travel_index = 0
	map_index = 0
	warrant_field_index = 0
	warrant_message = ""
	map_message = ""
	outcome_pages.clear()
	outcome_page_index = 0
	outcome_blocks_1990.clear()
	outcome_prompt_ready = false
	_outcome_applied = false
	if _is_case_1990():
		_rng = Lcg32Script.new(seed)
		_adjacency = TravelGraphScript.build_1990(_rng, cities.size())
	else:
		_rng = RngFactoryScript.create(rng_mode, seed)
		# 0x10a7c: grafo da sessao construido antes do sign-on.
		_adjacency = TravelGraphScript.build(_rng, cities.size())
	clock = ClockScript.new()
	clock.advance_minutes(START_MINUTES)
	return _draw_case()


## Dados da cidade ja chegaram no `start`; nao consome draws de sessao.
func attach_city(city_data: Dictionary) -> bool:
	if city_data.is_empty():
		return false
	return true


func get_rank_name() -> String:
	return _rank_name_for_solved(_detective_solved)


## O sign-on 1990 pergunta "Are you new here?" somente quando o nome não está
## no roster; nome já existente segue direto. O caminho 1986 não usa este
## método e mantém o comportamento anterior.
func has_detective(name_value: String) -> bool:
	return _find_roster_index(name_value) >= 0


func _rank_name_for_solved(solved: int) -> String:
	if _ranks.is_empty():
		return ""
	var level: int = 1
	if not _rank_levels.is_empty():
		var level_index: int = clampi(solved, 0, _rank_levels.size() - 1)
		level = int(_rank_levels[level_index])
	var rank_index: int = clampi(level - 1, 0, _ranks.size() - 1)
	return str(_ranks[rank_index])


func get_header_time_text() -> String:
	var active_clock: ClockScript = clock
	if engine != null and engine.clock != null:
		active_clock = engine.clock
	if active_clock == null:
		return ""
	var day_prefix: String = ""
	if not _day_names.is_empty():
		var day_index: int = (active_clock.get_day_number() - 1) % _day_names.size()
		day_prefix = str(_day_names[day_index])
	var hour: int = active_clock.get_hour()
	var hour12: int = hour % 12
	if hour12 == 0:
		hour12 = 12
	var suffix: String = _time_am if hour < 12 else _time_pm
	var minute: int = active_clock.get_minute()
	if minute == 0:
		return "%s%d%s" % [day_prefix, hour12, suffix]
	return "%s%d:%02d%s" % [day_prefix, hour12, minute, suffix]


func advance_to_sign_on() -> bool:
	if state != State.TITLE:
		return false
	state = State.SIGN_ON
	# F33 (§9.11): 0x216bd (0x051e) limpa o papel ao entrar no sign-on.
	sign_on_paper.clear()
	sign_on_waiting_key = false
	sign_on_input_fresh = false
	return true


func type_character(character: String) -> bool:
	if state != State.SIGN_ON:
		return false
	if character.length() != 1:
		return false
	var code: int = character.unicode_at(0)
	var is_letter: bool = (code >= 65 and code <= 90) or (code >= 97 and code <= 122)
	var is_digit: bool = code >= 48 and code <= 57
	if not (is_letter or is_digit or character == " "):
		return false
	# F33 (§9.11): o line edit recomeça em DI=0 depois da recusa; o primeiro
	# caractere sobrescreve o buffer preservado (o resto do buffer não conta).
	if sign_on_input_fresh:
		detective_name = ""
		sign_on_input_fresh = false
	if detective_name.length() >= MAX_NAME_LENGTH:
		return false
	# O original ecoa o caractere como digitado (captura autentica: "test").
	detective_name += character
	return true


func backspace_name() -> bool:
	if state != State.SIGN_ON or sign_on_input_fresh or detective_name.is_empty():
		return false
	detective_name = detective_name.substr(0, detective_name.length() - 1)
	return true


func submit_name() -> bool:
	if state != State.SIGN_ON:
		return false
	var trimmed: String = detective_name.strip_edges()
	if trimmed.is_empty():
		return false
	detective_name = trimmed
	sign_on_input_fresh = false
	# F33 (§9.11, asm 0x21736): nome já na Hall da Fama é recusado com 0xE444;
	# 0x21754 chama 0x1a51 (espera qualquer tecla) e depois volta ao prompt.
	if _name_in_hall_of_fame(detective_name):
		_refuse_sign_on("sign_on_famous", true)
		return false
	# F33 (§9.11, asm 0x2178F): criar registro novo com 13 no roster é recusado
	# com 0xE7C0 e volta ao prompt (0x16C7), sem esperar tecla.
	if _find_roster_index(detective_name) < 0 and roster.size() >= ROSTER_MAX_LINES:
		_refuse_sign_on("sign_on_files_full", false)
		return false
	_adopt_detective()
	_build_pages()
	page_index = 0
	state = State.ASSIGNMENT
	return true


## F33 (§9.11): imprime a recusa no papel. O ramo do roster cheio volta ao
## prompt na hora; o do Hall só depois de 0x1a51 (`dismiss_sign_on_notice`).
func _refuse_sign_on(notice_key: String, waits_key: bool) -> void:
	sign_on_paper.append(notice_key)
	sign_on_waiting_key = waits_key
	sign_on_input_fresh = true
	if not waits_key:
		sign_on_paper.append("sign_on_prompt")


## F33 (§9.11, asm 0x1a51): qualquer tecla no aviso do Hall imprime o prompt e
## volta ao line edit. O nome recusado continua no buffer (`detective_name`).
func dismiss_sign_on_notice() -> bool:
	if state != State.SIGN_ON or not sign_on_waiting_key:
		return false
	sign_on_waiting_key = false
	sign_on_paper.append("sign_on_prompt")
	sign_on_input_fresh = true
	return true


## Avança a página de atribuição ou o título. Devolve false na cidade.
func advance() -> bool:
	if state == State.TITLE:
		return advance_to_sign_on()
	if state == State.ASSIGNMENT:
		if page_index + 1 >= pages.size():
			state = State.CITY
			_begin_case()
		else:
			page_index += 1
		return true
	return false


func current_page_text() -> String:
	if state != State.ASSIGNMENT or page_index < 0 or page_index >= pages.size():
		return ""
	return pages[page_index]


## ---- loop de caso (F6) ---------------------------------------------------

func get_screen_name() -> String:
	if state != State.CITY:
		return get_state_name()
	match screen:
		Screen.TRAVEL:
			return "travel"
		Screen.MAP:
			return "map"
		Screen.WARRANT:
			return "warrant"
		Screen.OUTCOME:
			return "outcome"
		Screen.NEXT_CASE:
			return "next_case"
	return "city_menu"


## F30 (§9.10): registros do roster na ordem do arquivo, no máximo
## `ROSTER_MAX_LINES`: nome, rank (pelos casos resolvidos) e casos.
func get_roster_lines() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	for entry_value: Variant in roster:
		if records.size() >= ROSTER_MAX_LINES:
			break
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var solved: int = int(entry.get("solved", 0))
		records.append({
			"name": str(entry.get("name", "")),
			"rank": _rank_name_for_solved(solved),
			"cases": solved,
		})
	return records


## F7 (§9.11, 0x21a00): Ctrl-F só é tratada no menu principal da cidade
## (`[0x74] > 0` nas capturas `hall_*`, feitas nesse menu). Em outras telas da
## cidade o comportamento não foi provado e não é aberto aqui.
func open_hall_of_fame() -> bool:
	if state != State.CITY or screen != Screen.CITY_MENU:
		return false
	hall_of_fame_open = true
	return true


## F7 (§9.11): qualquer tecla fecha o Hall (0x28A8 espera `AX != 0`).
func close_hall_of_fame() -> bool:
	if not hall_of_fame_open:
		return false
	hall_of_fame_open = false
	return true


func get_hall_of_fame_lines() -> PackedStringArray:
	var lines: PackedStringArray = PackedStringArray()
	for entry_value: Variant in hall_of_fame:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		lines.append(str(entry.get("name", "")))
	return lines


## Dossiês 1990: os 10 vilões vêm da tabela `suspects` do programa (a mesma
## dos mandados). O shell só lê; a ordem é a da tabela e casa com o dropdown
## capturado em `probe14/06_menu_d`. Nenhuma regra do 1986 lê estes getters.
func get_suspect_count() -> int:
	return _array(_program_data, "suspects").size()


func get_suspect_record(index: int) -> Dictionary:
	var suspects: Array = _array(_program_data, "suspects")
	if index < 0 or index >= suspects.size():
		return {}
	var value: Variant = suspects[index]
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return (value as Dictionary).duplicate(true)


## Texto de uma opção de atributo (0-based) da tabela `warrant_options`. O
## dossiê 1990 usa os mesmos valores do mandado enquanto a tabela própria do
## EXE 1990 não é extraída (ver BACKLOG, item 22).
func get_warrant_option(field: int, option: int) -> String:
	var table: Array = _array(_program_data, "warrant_options")
	if field < 0 or field >= table.size():
		return ""
	var options: Variant = table[field]
	if typeof(options) != TYPE_ARRAY:
		return ""
	var values: Array = options as Array
	if option < 0 or option >= values.size():
		return ""
	return str(values[option])


## F30b (§9.11, 0x219c5): Ctrl-L só é tratado no menu principal da cidade
## (`[0x74] > 0` nas capturas `roster_*`, feitas nesse menu). A tela é a mesma
## página do roster do epílogo (desenho 0x211cf), com sobreposição transitória.
func open_roster() -> bool:
	if state != State.CITY or screen != Screen.CITY_MENU:
		return false
	roster_open = true
	return true


## F30b (§9.11): qualquer tecla fecha o roster (0x28A8 espera `AX != 0`, como na
## página do epílogo e no Hall).
func close_roster() -> bool:
	if not roster_open:
		return false
	roster_open = false
	return true


## ---- menu CTRL-D (F9, §9.11, 0x210dc) ------------------------------------

## Registros da lista do menu (0xde6a): todos os desenhados pelo roster, no
## máximo `ROSTER_MAX_LINES`.
func get_roster_delete_count() -> int:
	return mini(roster.size(), ROSTER_MAX_LINES)


## F9 (§9.11, 0x210dc): Ctrl-D só abre no menu principal da cidade, como o
## Ctrl-F/Ctrl-L. A seleção começa em 1 (0x21156); sem registros não há seleção.
func open_roster_delete() -> bool:
	if state != State.CITY or screen != Screen.CITY_MENU:
		return false
	roster_delete_open = true
	roster_delete_bar_hidden = false
	roster_delete_index = 1 if get_roster_delete_count() > 0 else 0
	return true


## F9 (§9.11): ESC (0x2116b) e, no menu vazio, qualquer tecla fecham o menu.
func close_roster_delete() -> bool:
	if not roster_delete_open:
		return false
	roster_delete_open = false
	roster_delete_bar_hidden = false
	return true


## F9 (§9.11, 0x23536): registro apagado = nome começando em '~' (o original
## compara o 1.º byte do registro com 0x7E).
func roster_delete_record_deleted(index: int) -> bool:
	if index < 1 or index > get_roster_delete_count():
		return false
	var entry: Variant = roster[index - 1]
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	return str((entry as Dictionary).get("name", "")).begins_with("~")


## F9 (§9.11, 0x234dc): anda `delta` posições com wrap circular, pulando os
## registros apagados ('~') e tentando no máximo `count` candidatos, como o
## `LOOP` de 0x2353b. Devolve true se a seleção mudou.
func roster_delete_move(delta: int) -> bool:
	if not roster_delete_open:
		return false
	var count: int = get_roster_delete_count()
	if count <= 0 or delta == 0:
		return false
	var index: int = roster_delete_index
	for _attempt: int in range(count):
		index += delta
		if index == 0:
			index = count
		elif index > count:
			index = 1
		if not roster_delete_record_deleted(index):
			roster_delete_index = index
			roster_delete_bar_hidden = false
			return true
	return false


## F9 (§9.11, 0x21179–0x211b6): ENTER apaga a linha selecionada (índice
## 1-based), desloca os registros, esconde a barra até a próxima tecla e grava
## na hora (`DETECTIV.DAT` + `HALLFAME.DAT`, aqui `save_profile`). O índice é
## clampado: o original deixa `[SI+0x0c] > count` e o `REP MOVSB` seguinte copia
## ~64 KB (bug não replicado).
func roster_delete_apply() -> bool:
	if not roster_delete_open:
		return false
	var count: int = get_roster_delete_count()
	if roster_delete_index < 1 or roster_delete_index > count:
		return false
	roster.remove_at(roster_delete_index - 1)
	roster_delete_bar_hidden = true
	var remaining: int = get_roster_delete_count()
	if remaining > 0:
		roster_delete_index = clampi(roster_delete_index, 1, remaining)
	else:
		roster_delete_index = 0
	_persist_profile(true)
	return true


## Item 16 (G7): remove o registro `index` (0-based) da lista do roster 1990.
## O 1990 não usa o menu F9 do 1986: Ctrl-D (ou o botão Delete) apaga a linha
## selecionada e grava o perfil na hora (`probe39/r09_ctrl_d`,
## `probe39/r12_delete_click`, `probe40/r13_ctrl_d`). O caminho 1986 continua
## em `roster_delete_apply` e não passa por aqui.
func roster_remove_at(index: int) -> bool:
	if index < 0 or index >= get_roster_delete_count():
		return false
	roster.remove_at(index)
	_persist_profile(true)
	return true


func get_outcome_page_text() -> String:
	if state != State.CITY or screen != Screen.OUTCOME:
		return ""
	if outcome_page_index < 0 or outcome_page_index >= outcome_pages.size():
		return ""
	return outcome_pages[outcome_page_index]


func get_outcome_page_count() -> int:
	return outcome_pages.size()


## F28: etapa atual do desfecho; `OUTCOME_STAGE_COUNT` quando só há páginas.
func get_outcome_stage() -> int:
	return outcome_stage


## F28: o desfecho mostra a arte da prisão (JAIL em P3). O timeout não tem
## prisão no original (`case_failed_timeout`, 0x11314), então não mostra.
func outcome_arrest_shown() -> bool:
	return engine != null and engine.outcome != EngineScript.Outcome.TIMEOUT


## O epílogo 1990 é contínuo no papel e usa os blocos extraídos do EXE. O
## caminho 1986 continua com `outcome_pages`/`OUTCOME_PAGE_ROSTER`.
func outcome_is_1990() -> bool:
	return outcome_style == "1990" and not outcome_blocks_1990.is_empty()


func get_outcome_1990_blocks() -> Array[Dictionary]:
	return outcome_blocks_1990


func get_outcome_1990_transcript() -> String:
	if outcome_pages.is_empty():
		return ""
	return outcome_pages[0]


func is_outcome_prompt_ready() -> bool:
	return outcome_prompt_ready


## Chamado pelo `GameScreen1990` quando o papel termina de imprimir o
## transcript. A pergunta do próximo caso aparece no mesmo papel e o fluxo
## entra em `NEXT_CASE`, onde o Yes/No já existe.
func finish_outcome_printing() -> bool:
	if state != State.CITY or screen != Screen.OUTCOME:
		return false
	if not outcome_is_1990():
		return false
	outcome_prompt_ready = true
	screen = Screen.NEXT_CASE
	return true


## F28: páginas que ainda estão no papel do epílogo, da última limpeza (o
## roster limpa a tela) até a página atual, inclusive.
func get_outcome_transcript_pages() -> Array[String]:
	var result: Array[String] = []
	if outcome_pages.is_empty():
		return result
	var last: int = mini(outcome_page_index, outcome_pages.size() - 1)
	for index: int in range(last + 1):
		var page: String = outcome_pages[index]
		if page == OUTCOME_PAGE_ROSTER:
			result.clear()
		else:
			result.append(page)
	return result


## F29 (§9.9): papel do próximo caso = transcrição do epílogo, da última
## limpeza até a página final, mais a pergunta "Ready for your next case" (26_11).
## Só lê as páginas e o nome; não altera rank, roster, save nem RNG.
func get_next_case_transcript_pages() -> Array[String]:
	var result: Array[String] = get_outcome_transcript_pages()
	result.append(next_case_prompt_text())
	return result


# -- menu da cidade --

func city_menu_move(delta: int) -> void:
	menu_index = posmod(menu_index + delta, 4)


func city_menu_confirm() -> String:
	if state != State.CITY or screen != Screen.CITY_MENU:
		return ""
	match menu_index:
		0:
			connections_visible = not connections_visible
			return "connections"
		1:
			if engine == null:
				return ""
			screen = Screen.TRAVEL
			travel_index = 0
			return "travel"
		2:
			if engine == null:
				return ""
			# O mapa do original e uma sobreposicao: abrir o Investigate nao
			# apaga a mensagem da testemunha que ficou no painel direito.
			screen = Screen.MAP
			map_index = 0
			return "map"
		3:
			if engine == null:
				return ""
			screen = Screen.WARRANT
			warrant_field_index = 0
			warrant_message = ""
			return "warrant"
	return ""


func city_menu_activate(option: int) -> String:
	if option < 0 or option > 3:
		return ""
	menu_index = option
	return city_menu_confirm()


func close_screen() -> bool:
	if state != State.CITY or screen == Screen.CITY_MENU:
		return false
	if screen == Screen.OUTCOME or screen == Screen.NEXT_CASE:
		return false
	screen = Screen.CITY_MENU
	return true


## SEE/HIDE: o 1986 desenha a lista no menu da cidade e o `Esc` só fecha
## sub-telas. Este fecho explícito atende ao 1990, onde HIDE/Esc recolhe a
## lista sem sair da cidade. O caminho 1986 não chama este método.
func close_connections() -> bool:
	if not connections_visible:
		return false
	connections_visible = false
	return true


func get_connections() -> Array:
	if engine == null:
		return []
	var result: Array = []
	for index_value: Variant in engine.get_neighbors():
		var index: int = int(index_value)
		result.append({
			"stem": engine.get_city_stem(index),
			"name": engine.get_city_name(index),
			"hours": engine.get_travel_hours(index),
		})
	return result


# -- viagem --

func get_travel_entries() -> Array:
	return get_connections()


func get_travel_count() -> int:
	return get_connections().size()


func travel_move(delta: int) -> void:
	var count: int = get_travel_count()
	if count <= 0:
		travel_index = 0
		return
	travel_index = posmod(travel_index + delta, count)


func travel_confirm() -> bool:
	if state != State.CITY or screen != Screen.TRAVEL or engine == null:
		return false
	var neighbors: Array = engine.get_neighbors()
	if travel_index < 0 or travel_index >= neighbors.size():
		return false
	var destination: int = int(neighbors[travel_index])
	screen = Screen.CITY_MENU
	travel_index = 0
	map_message = ""
	engine.travel_to(destination)
	# A tela e o save usam os campos do fluxo; o motor e a autoridade da cidade
	# atual depois da viagem (nome, descricao e imagem no app).
	city_stem = engine.get_city_stem()
	city_name = engine.get_city_name()
	city_description = engine.city_description
	_sync_outcome()
	_autosave_case()
	return true


# -- mapa da cidade --

func get_clue_count() -> int:
	if engine == null:
		return 0
	return engine.clues.size()


func get_clue_location(index: int) -> String:
	if engine == null:
		return ""
	return engine.get_clue_location(index)


## Categoria (1..12) da pista, para o ícone do local no popup 1990.
func get_clue_category(index: int) -> int:
	if engine == null:
		return 0
	return engine.get_clue_category(index)


## Índice do papel da testemunha na última pista (0..2), para o retrato 1990.
func get_clue_role_index(index: int) -> int:
	if engine == null:
		return -1
	return engine.get_clue_role_index(index)


func get_clue_text(index: int) -> String:
	if engine == null:
		return ""
	return engine.get_clue_display_text(index)


func map_move(delta: int) -> void:
	var count: int = get_clue_count()
	if count <= 0:
		map_index = 0
		return
	map_index = posmod(map_index + delta, count)


func map_confirm() -> Dictionary:
	if state != State.CITY or screen != Screen.MAP or engine == null:
		return {}
	if map_index < 0 or map_index >= engine.clues.size():
		return {}
	var location: int = map_index + 1
	var result: Dictionary = engine.investigate(location)
	var kind: String = str(result.get("kind", ""))
	map_message = ""
	if kind == "arrest":
		_sync_outcome()
		return result
	if kind == "timeout":
		_sync_outcome()
		return result
	if kind == "henchman":
		map_message = _string("henchman") + "\r"
	elif kind == "suspect_fled":
		map_message = _string("suspect_fled") + "\r"
	map_message += get_clue_text(map_index)
	# O original (0x11aaa -> 0x11e18) nao abre uma caixa: volta ao menu da
	# cidade e desenha a testemunha no painel direito (formato 0xEC06:
	# x=164, y=12, largura 132). Assim o Enter seguinte volta a agir no menu,
	# como na captura do DOSBox apos investigar.
	screen = Screen.CITY_MENU
	_autosave_case()
	return result


# -- computador de mandados --

func get_warrant_labels() -> Array:
	return _array(_program_data, "warrant_labels")


func get_warrant_field_label(index: int) -> String:
	var labels: Array = get_warrant_labels()
	if index < 0 or index >= labels.size():
		return ""
	return str(labels[index])


func get_warrant_field_text(index: int) -> String:
	if engine == null:
		return ""
	return engine.warrant_option_text(index)


func warrant_move(delta: int) -> void:
	warrant_field_index = posmod(warrant_field_index + delta, 6)


func warrant_change(delta: int) -> void:
	if engine == null or warrant_field_index >= 5:
		return
	engine.cycle_warrant_field(warrant_field_index, delta)


func warrant_compute() -> Dictionary:
	if state != State.CITY or screen != Screen.WARRANT or engine == null:
		return {}
	var result: Dictionary = engine.compute_warrant()
	var matches: Array = result.get("names", []) as Array
	var kind: int = int(result.get("result", 0))
	warrant_message = ""
	match kind:
		1:
			warrant_message = _string("warrant_eliminated")
		2:
			# O 1990 imprime o mandado como uma única frase com o nome duas
			# vezes (`Suspect:\\r%s\\r\\rYou now have... %s.`); o programa 1990
			# traz `warrant_one_template`. Sem o modelo, o 1986 segue
			# compondo "issued" + nome, sem mudança.
			var one_template: String = _string("warrant_one_template")
			if one_template.is_empty():
				warrant_message = (
					_string("warrant_issued") + "\r" + str(matches[0]) + "\r"
				)
			else:
				warrant_message = one_template.replace("%s", str(matches[0]))
		3:
			# F27 (§9.7): ramo de vários suspeitos do original: "Wait...", o
			# cabeçalho "Suspects:" e um nome por linha. Sem "No warrant".
			warrant_message = _string("warrant_wait") + "\r"
			warrant_message += _string("warrant_suspects")
			for name_value: Variant in matches:
				warrant_message += "\r" + str(name_value)
			warrant_message += "\r"
	_sync_outcome()
	_autosave_case()
	return result


func get_warrant_summary() -> String:
	if engine == null or engine.warrant_suspect_index < 0:
		return ""
	return engine.get_suspect_name_for(engine.warrant_suspect_index)


# -- epilogo e proximo caso --

func outcome_advance() -> bool:
	if state != State.CITY or screen != Screen.OUTCOME:
		return false
	# O 1990 imprime sozinho e entra em NEXT_CASE quando o papel termina; as
	# etapas arrest/chase/jail são do caminho 1986.
	if outcome_is_1990():
		return false
	if outcome_stage < OUTCOME_STAGE_COUNT:
		outcome_stage += 1
		return true
	if outcome_page_index + 1 < outcome_pages.size():
		outcome_page_index += 1
		return true
	screen = Screen.NEXT_CASE
	return true


func next_case_prompt_text() -> String:
	return (
		_string("next_case_prefix") + detective_name + _string("next_case_suffix")
	)


func next_case_answer(yes: bool) -> bool:
	if state != State.CITY or screen != Screen.NEXT_CASE:
		return false
	if not yes:
		return_to_title()
		return true
	if _cities.is_empty() or _rng == null:
		return false
	# A sessao continua: mesmo LCG, mesmo grafo, sem reconstruir nada.
	case_number += 1
	if not _draw_case():
		return false
	pages.clear()
	page_index = 0
	outcome_pages.clear()
	outcome_page_index = 0
	outcome_blocks_1990.clear()
	outcome_prompt_ready = false
	_outcome_applied = false
	state = State.ASSIGNMENT
	screen = Screen.CITY_MENU
	_autosave_profile()
	return true


## Recalcula as paginas de atribuicao depois de `start_next_case` carregar a
## cidade (tesouro/descricao vem do JSON).
func refresh_assignment_pages() -> void:
	if state != State.ASSIGNMENT:
		return
	_build_pages()


func return_to_title() -> void:
	state = State.TITLE
	detective_name = ""
	pages.clear()
	page_index = 0
	engine = null
	screen = Screen.CITY_MENU
	outcome_pages.clear()
	outcome_page_index = 0
	outcome_blocks_1990.clear()
	outcome_prompt_ready = false
	_outcome_applied = false
	sign_on_paper.clear()
	sign_on_waiting_key = false
	sign_on_input_fresh = false


func get_case_number() -> int:
	return case_number


func get_randomization_mode() -> String:
	return rng_mode


## ---- saves (F8) ----------------------------------------------------------

func attach_save_store(store: SaveStoreScript) -> void:
	_save_store = store


func has_save_store() -> bool:
	return _save_store != null


## Carrega roster/HALLFAME persistidos sem alterar o estado do fluxo.
func load_saved_profile() -> bool:
	if _save_store == null:
		return false
	_save_store.clear_errors()
	var profile: Dictionary = _save_store.load_profile()
	roster = (profile.get("roster", []) as Array).duplicate(true)
	hall_of_fame = (profile.get("hall_of_fame", []) as Array).duplicate(true)
	return bool(profile.get("ok", false))


func has_saved_case() -> bool:
	if _save_store == null:
		return false
	_save_store.clear_errors()
	var profile: Dictionary = _save_store.load_profile()
	return typeof(profile.get("current_case", null)) == TYPE_DICTIONARY


## Nome do detetive gravado no caso salvo; "" quando não há caso. O original
## liga o save ao registro do roster (`ACME.DAT`), então o shell só pergunta a
## retomada quando o nome digitado é o dono do caso salvo (item 20).
func saved_case_detective_name() -> String:
	if _save_store == null:
		return ""
	_save_store.clear_errors()
	var profile: Dictionary = _save_store.load_profile()
	var case_value: Variant = profile.get("current_case", null)
	if typeof(case_value) != TYPE_DICTIONARY:
		return ""
	return str((case_value as Dictionary).get("detective_name", ""))


## Apaga só o caso salvo (o equivalente ao `GAME%d.SA` do original), mantendo
## roster e Hall no perfil 1990.
func clear_saved_case() -> bool:
	if _save_store == null:
		return false
	return _save_store.save_profile(roster, hall_of_fame, null)


## Grava roster, HALLFAME e o caso atual se houver um caso em andamento.
func save_current_case() -> bool:
	if _save_store == null or engine == null or state != State.CITY or engine.finished:
		return false
	return _persist_profile(true)


## Estado do fluxo + motor, suficiente para retomar o caso deterministicamente.
func to_save_dict() -> Dictionary:
	var page_state: Array = []
	for page: String in pages:
		page_state.append(page)
	var outcome_state: Array = []
	for page: String in outcome_pages:
		outcome_state.append(page)
	return {
		"state": state,
		"screen": screen,
		"seed": seed,
		"detective_name": detective_name,
		"city_stem": city_stem,
		"city_name": city_name,
		"city_description": city_description,
		"item_name": item_name,
		"suspect_index": suspect_index,
		"suspect_name": suspect_name,
		"suspect_sex": suspect_sex,
		"pages": page_state,
		"page_index": page_index,
		"roster": roster.duplicate(true),
		"hall_of_fame": hall_of_fame.duplicate(true),
		"case_number": case_number,
		"menu_index": menu_index,
		"connections_visible": connections_visible,
		"travel_index": travel_index,
		"map_index": map_index,
		"warrant_field_index": warrant_field_index,
		"warrant_message": warrant_message,
		"map_message": map_message,
		"outcome_pages": outcome_state,
		"outcome_page_index": outcome_page_index,
		"detective_solved": _detective_solved,
		"outcome_applied": _outcome_applied,
		"flow_clock_minutes": clock.elapsed_minutes if clock != null else -1,
		"flow_rng_state": _rng.get_state() if _rng != null else 0,
		"rng_mode": rng_mode,
		"adjacency": _adjacency.duplicate(true),
		"engine": engine.to_save_dict() if engine != null else null,
	}


## Retoma o caso salvo. `data` vazio carrega do SaveStore; um documento
## explicito e usado pelo export/import e pelos testes.
func restore_saved_case(cities: Array, data: Dictionary = {}) -> bool:
	var case_data: Variant = null
	if data.is_empty():
		if _save_store == null:
			return false
		_save_store.clear_errors()
		var profile: Dictionary = _save_store.load_profile()
		case_data = profile.get("current_case", null)
	else:
		case_data = data
	if typeof(case_data) != TYPE_DICTIONARY:
		return false
	return restore_from_save(case_data as Dictionary, cities)


func restore_from_save(data: Dictionary, cities: Array) -> bool:
	if data.is_empty() or cities.is_empty() or _program_data.is_empty():
		return false
	if _city_data_map.is_empty():
		return false
	var restored_state: int = int(data.get("state", -1))
	var restored_screen: int = int(data.get("screen", -1))
	if restored_state < State.TITLE or restored_state > State.CITY:
		return false
	if restored_screen < Screen.CITY_MENU or restored_screen > Screen.NEXT_CASE:
		return false
	var restored_roster: Variant = data.get("roster", [])
	var restored_hall: Variant = data.get("hall_of_fame", [])
	var restored_pages: Variant = data.get("pages", [])
	var restored_outcomes: Variant = data.get("outcome_pages", [])
	if typeof(restored_roster) != TYPE_ARRAY or typeof(restored_hall) != TYPE_ARRAY:
		return false
	if typeof(restored_pages) != TYPE_ARRAY or typeof(restored_outcomes) != TYPE_ARRAY:
		return false
	var restored_engine_value: Variant = data.get("engine", null)
	if restored_state == State.CITY and typeof(restored_engine_value) != TYPE_DICTIONARY:
		return false
	var restored_engine: EngineScript = null
	if typeof(restored_engine_value) == TYPE_DICTIONARY:
		restored_engine = EngineScript.new()
		if not restored_engine.restore_from_save(
			restored_engine_value as Dictionary,
			cities,
			_city_data_map,
			_program_data
		):
			return false
	var restored_clock: ClockScript = ClockScript.new()
	var clock_minutes: int = int(data.get("flow_clock_minutes", START_MINUTES))
	if clock_minutes < 0:
		clock_minutes = START_MINUTES
	restored_clock.advance_minutes(clock_minutes)
	# Saves anteriores à F14 não têm `rng_mode` e retomam no clássico.
	var restored_mode: String = RngFactoryScript.normalize_mode(
		data.get("rng_mode", RngFactoryScript.MODE_CLASSIC)
	)
	var restored_rng: RngBaseScript
	if _is_case_1990():
		restored_rng = Lcg32Script.new(int(data.get("seed", DEFAULT_SEED)))
	else:
		restored_rng = RngFactoryScript.create(
			restored_mode, int(data.get("seed", DEFAULT_SEED))
		)
	if data.has("flow_rng_state"):
		if not restored_rng.set_state(int(data.get("flow_rng_state", 0))):
			return false
	var restored_adjacency: Array = []
	var adjacency_value: Variant = data.get("adjacency", null)
	if typeof(adjacency_value) == TYPE_ARRAY and (adjacency_value as Array).size() == cities.size():
		restored_adjacency = _int_adjacency(adjacency_value as Array)
	elif restored_engine != null:
		restored_adjacency = restored_engine.adjacency.duplicate(true)

	_cities = cities
	state = restored_state
	screen = restored_screen
	rng_mode = restored_mode
	seed = int(data.get("seed", DEFAULT_SEED))
	detective_name = str(data.get("detective_name", ""))
	city_stem = str(data.get("city_stem", ""))
	city_name = str(data.get("city_name", ""))
	city_description = str(data.get("city_description", ""))
	item_name = str(data.get("item_name", ""))
	suspect_index = int(data.get("suspect_index", 0))
	suspect_name = str(data.get("suspect_name", ""))
	suspect_sex = int(data.get("suspect_sex", 1))
	page_index = maxi(int(data.get("page_index", 0)), 0)
	roster = SaveStoreScript.normalize_roster(restored_roster)
	hall_of_fame = SaveStoreScript.normalize_hall_of_fame(restored_hall)
	case_number = maxi(int(data.get("case_number", 1)), 1)
	menu_index = clampi(int(data.get("menu_index", 0)), 0, 3)
	connections_visible = bool(data.get("connections_visible", false))
	travel_index = maxi(int(data.get("travel_index", 0)), 0)
	map_index = maxi(int(data.get("map_index", 0)), 0)
	warrant_field_index = clampi(int(data.get("warrant_field_index", 0)), 0, 5)
	warrant_message = str(data.get("warrant_message", ""))
	map_message = str(data.get("map_message", ""))
	outcome_page_index = maxi(int(data.get("outcome_page_index", 0)), 0)
	_detective_solved = maxi(int(data.get("detective_solved", 0)), 0)
	_outcome_applied = bool(data.get("outcome_applied", false))
	outcome_stage = OUTCOME_STAGE_COUNT
	pages = _string_array(restored_pages)
	outcome_pages = _string_array(restored_outcomes)
	outcome_blocks_1990.clear()
	outcome_prompt_ready = (
		outcome_style == "1990"
		and screen == Screen.NEXT_CASE
		and not outcome_pages.is_empty()
	)
	clock = restored_clock
	_rng = restored_rng
	_adjacency = restored_adjacency
	engine = restored_engine
	if outcome_style == "1990" and engine != null and not outcome_pages.is_empty():
		outcome_blocks_1990 = build_outcome_1990_blocks(
			engine.outcome, _strings, _outcome_context_1990()
		)
	if engine != null:
		engine.rng = _rng
		# O motor e a autoridade da cidade atual. Saves antigos feitos depois de
		# uma viagem guardavam a cidade de origem; recarrega-se do motor.
		var restored_stem: String = engine.get_city_stem()
		if not restored_stem.is_empty():
			city_stem = restored_stem
			city_name = engine.get_city_name()
		if not engine.city_description.is_empty():
			city_description = engine.city_description
	if page_index >= pages.size() and not pages.is_empty():
		page_index = pages.size() - 1
	if outcome_page_index >= outcome_pages.size() and not outcome_pages.is_empty():
		outcome_page_index = outcome_pages.size() - 1
	case_file = engine.case_file if engine != null else null
	return true


func _persist_profile(include_case: bool) -> bool:
	if _save_store == null:
		return false
	var case_value: Variant = null
	if include_case and engine != null and not engine.finished:
		case_value = to_save_dict()
	return _save_store.save_profile(roster, hall_of_fame, case_value)


func _autosave_case() -> void:
	if _save_store == null or engine == null or state != State.CITY or engine.finished:
		return
	_persist_profile(true)


func _autosave_profile() -> void:
	if _save_store == null:
		return
	_persist_profile(false)


## JSON entrega numeros como float; o grafo da sessao usa inteiros.
func _int_adjacency(value: Array) -> Array:
	var result: Array = []
	for row_value: Variant in value:
		var row: Array = []
		if typeof(row_value) == TYPE_ARRAY:
			for neighbor: Variant in row_value as Array:
				row.append(int(neighbor))
		result.append(row)
	return result


func _string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return result
	for item_value: Variant in value as Array:
		result.append(str(item_value))
	return result


# -- internos --

func _adopt_detective() -> void:
	var index: int = _find_roster_index(detective_name)
	if index < 0:
		roster.append({"name": detective_name, "solved": 0})
		_detective_solved = 0
		return
	_detective_solved = int((roster[index] as Dictionary).get("solved", 0))


func _find_roster_index(name_value: String) -> int:
	var wanted: String = name_value.to_upper()
	for index: int in range(roster.size()):
		var value: Variant = roster[index]
		if typeof(value) != TYPE_DICTIONARY:
			continue
		if str((value as Dictionary).get("name", "")).to_upper() == wanted:
			return index
	return -1


## F33 (§9.11, asm 0x21736/0x3945): a Hall da Fama compara o nome como o
## roster — sem diferenciar maiúsculas (a captura digita "TEST" para "test").
func _name_in_hall_of_fame(name_value: String) -> bool:
	var wanted: String = name_value.to_upper()
	for entry_value: Variant in hall_of_fame:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		if str((entry_value as Dictionary).get("name", "")).to_upper() == wanted:
			return true
	return false


## Cidade, suspeito (sem Carmen) e tesouro; depois o checkpoint do caso.
## 1986 (`0x10c64-0x10c76`): cidade = no `(draw + 1) % n`, depois suspeito e
## tesouro. 1990: a cidade e' o indice direto 0..n-1 (`0x1181D`), o tesouro vem
## antes (`0x11870`) e o suspeito depois (`0x11C14`, `rng(8)+1`).
func _draw_case() -> bool:
	if _rng == null or _cities.is_empty() or _suspects.size() < 2:
		return false
	var is_1990: bool = _is_case_1990()
	var city_index: int
	if is_1990:
		city_index = _rng.next_int(0, _cities.size() - 1)
	else:
		city_index = (_rng.next_int(0, _cities.size() - 1) + 1) % _cities.size()
	var city_value: Variant = _cities[city_index]
	if typeof(city_value) != TYPE_DICTIONARY:
		return false
	var city: Dictionary = city_value as Dictionary
	city_stem = str(city.get("stem", ""))
	city_name = str(city.get("name", city_stem))

	var city_data: Dictionary = {}
	var city_data_value: Variant = _city_data_map.get(city_stem, {})
	if typeof(city_data_value) == TYPE_DICTIONARY:
		city_data = city_data_value as Dictionary
	var items: Array = _array(city_data, "items")

	item_name = ""
	if is_1990:
		item_name = _draw_item_name(items)
		suspect_index = 1 + _rng.next_int(0, _suspects.size() - 2)
	else:
		suspect_index = 1 + _rng.next_int(0, _suspects.size() - 2)
		item_name = _draw_item_name(items)
	var suspect_value: Variant = _suspects[suspect_index]
	if typeof(suspect_value) != TYPE_DICTIONARY:
		return false
	var suspect: Dictionary = suspect_value as Dictionary
	suspect_name = str(suspect.get("name", ""))
	suspect_sex = int(suspect.get("sex", 1))

	seed = _rng.get_state()
	case_file = CaseFileScript.new(case_number, seed, StringName(city_stem))
	case_file.suspect_index = suspect_index
	case_file.suspect_attributes[0] = suspect_sex
	var attributes: Array = _array(suspect, "attributes")
	for index: int in range(mini(attributes.size(), 5)):
		case_file.suspect_attributes[index + 1] = int(attributes[index])
	return true


func _is_case_1990() -> bool:
	return case_style == "1990"


## Um draw no tesouro; sem itens, preserva o consumo do registro de 3.
func _draw_item_name(items: Array) -> String:
	if not items.is_empty():
		return str(items[_rng.next_int(0, items.size() - 1)])
	_rng.next_int(0, 2)
	return ""


func _begin_case() -> void:
	screen = Screen.CITY_MENU
	menu_index = 0
	connections_visible = false
	hall_of_fame_open = false
	roster_open = false
	roster_delete_open = false
	roster_delete_index = 1
	roster_delete_bar_hidden = false
	travel_index = 0
	map_index = 0
	map_message = ""
	warrant_message = ""
	engine = null
	_outcome_applied = false
	outcome_pages.clear()
	outcome_page_index = 0
	outcome_blocks_1990.clear()
	outcome_prompt_ready = false
	if _city_data_map.is_empty() or _cities.is_empty() or _program_data.is_empty():
		return
	if _adjacency.is_empty():
		# Fallback apenas para documentos antigos sem grafo salvo.
		if _is_case_1990():
			_adjacency = TravelGraphScript.build_1990(_rng, _cities.size())
		else:
			_adjacency = TravelGraphScript.build(_rng, _cities.size())
	var actual_suspect: int = 0 if _detective_solved >= CARMEN_SOLVED_THRESHOLD else suspect_index
	var candidate: EngineScript = EngineScript.new()
	if candidate.start_in_session(
		_rng,
		_adjacency,
		item_name,
		city_stem,
		actual_suspect,
		_cities,
		_city_data_map,
		_program_data,
		detective_name,
		_detective_solved,
		case_number
	):
		engine = candidate
		seed = candidate.seed
		case_file = candidate.case_file
		city_description = candidate.city_description
		_autosave_case()


func _sync_outcome() -> bool:
	if engine == null or not engine.finished:
		return false
	if not _outcome_applied:
		_outcome_applied = true
		_apply_outcome()
		_build_outcome_pages()
		outcome_page_index = 0
		outcome_prompt_ready = outcome_style != "1990"
		outcome_stage = (
			OUTCOME_STAGE_COUNT
			if engine.outcome == EngineScript.Outcome.TIMEOUT
			else OUTCOME_STAGE_ARREST
		)
		_autosave_profile()
	screen = Screen.OUTCOME
	return true


func _apply_outcome() -> void:
	var index: int = _find_roster_index(detective_name)
	match engine.outcome:
		EngineScript.Outcome.SUCCESS:
			_detective_solved = engine.get_solved_cases()
			if index >= 0:
				(roster[index] as Dictionary)["solved"] = _detective_solved
		EngineScript.Outcome.CARMEN:
			if index >= 0:
				roster.remove_at(index)
			if hall_of_fame.size() >= HALL_OF_FAME_LIMIT:
				hall_of_fame.remove_at(0)
			hall_of_fame.append({
				"name": detective_name,
				"solved": engine.solved_cases_before,
			})


func _build_outcome_pages() -> void:
	outcome_pages.clear()
	outcome_blocks_1990.clear()
	if engine == null:
		return
	if outcome_style == "1990":
		# O 1990 imprime um transcript contínuo no papel do sign-on (G3). A
		# ordem e as pausas vêm de `FUN_1000_17c8`; o prompt do próximo caso só
		# entra depois que o papel termina de imprimir.
		outcome_blocks_1990 = build_outcome_1990_blocks(
			engine.outcome, _strings, _outcome_context_1990()
		)
		outcome_pages.append(_outcome_transcript_1990())
		return
	for page: String in engine.get_outcome_intro_pages(_strings):
		outcome_pages.append(page)
	if engine.outcome == EngineScript.Outcome.SUCCESS:
		outcome_pages.append(engine.get_success_rank_page(_strings))
		# F30 (§9.10): a página do roster é um marcador, desenhado como tela cheia.
		outcome_pages.append(OUTCOME_PAGE_ROSTER)
		# F28 (§9.8): depois do roster, a página de promoção traz a mensagem de
		# rank e a contagem juntas ("Good job, ... Three cases ...", captura 26_10).
		outcome_pages.append(
			engine.get_rank_message(_strings) + "\r" + engine.get_success_countdown_page(_strings)
		)


## Contexto do epílogo 1990. Os valores vêm do motor (suspeito/mandado/cidade/
## tesouro/rank), nunca de texto inventado; as palavras de contagem e o
## singular/plural saem do `outcome_strings.json`.
func _outcome_context_1990() -> Dictionary:
	var count: int = 1
	if engine != null:
		count = engine.get_success_countdown_count()
	count = clampi(count, 1, 10)
	var number_keys: Array[String] = [
		"one", "two", "three", "four", "five",
		"six", "seven", "eight", "nine", "ten",
	]
	var count_word: String = str(
		_strings.get("outcome_number_" + number_keys[count - 1], "")
	)
	var case_word: String = str(
		_strings.get("outcome_case_singular" if count == 1 else "outcome_case_plural", "")
	)
	return {
		"suspect": engine.get_suspect_name() if engine != null else "",
		"warrant_suspect": (
			engine.get_suspect_name_for(engine.warrant_suspect_index)
			if engine != null and engine.warrant_suspect_index >= 0 else ""
		),
		"city": engine.get_city_name() if engine != null else "",
		"item": engine.get_stolen_item_name() if engine != null else "",
		"detective": detective_name,
		"rank": engine.get_rank_name() if engine != null else "",
		"count_word": count_word,
		"case_word": case_word,
		"promoted": engine.promoted if engine != null else false,
	}


## Junta os blocos do transcript 1990 no texto que o papel do save/restore
## conserva. O papel do desenho usa a lista de blocos (com as pausas), não esta
## string.
func _outcome_transcript_1990() -> String:
	var text: String = ""
	for index: int in range(outcome_blocks_1990.size()):
		var block: Dictionary = outcome_blocks_1990[index]
		var value: String = str(block.get("text", ""))
		if value.is_empty() and index > 0:
			continue
		if not text.is_empty():
			text += "\r\r" if bool(block.get("blank_before", true)) else "\r"
		text += value
	return text


## Monta os blocos do epílogo 1990 por ramo. Função estática para os testes
## headless conferirem a ordem e os textos sem depender do RNG nem do save.
## Cada bloco: `text`, `delay` (segundos antes de imprimir, medidos no burst do
## timeout: 2 s para 0x3c e 1 s para 0x1e) e `blank_before`.
static func build_outcome_1990_blocks(
	outcome: int,
	strings: Dictionary,
	context: Dictionary
) -> Array[Dictionary]:
	var blocks: Array[Dictionary] = []
	var suspect: String = str(context.get("suspect", ""))
	var warrant_suspect: String = str(context.get("warrant_suspect", ""))
	var city: String = str(context.get("city", ""))
	var item: String = str(context.get("item", ""))
	var detective: String = str(context.get("detective", ""))
	var rank: String = str(context.get("rank", ""))
	var count_word: String = str(context.get("count_word", ""))
	var case_word: String = str(context.get("case_word", ""))
	match outcome:
		EngineScript.Outcome.TIMEOUT:
			_append_outcome_1990(blocks, _outcome_string(strings, "timeout_header"), 0.0, false)
			_append_outcome_1990(blocks, _outcome_string(strings, "timeout_bad_news"), 2.0, true)
			_append_outcome_1990(
				blocks,
				_fill_outcome_1990(_outcome_string(strings, "timeout_text"), [suspect]),
				1.0,
				false
			)
		EngineScript.Outcome.NO_WARRANT:
			_append_outcome_1990(blocks, _outcome_string(strings, "chase_headline"), 0.0, false)
			_append_outcome_1990(blocks, _outcome_string(strings, "no_warrant_interpol"), 2.0, true)
			_append_outcome_1990(
				blocks, _fill_outcome_1990(_outcome_string(strings, "caught_up"), [suspect]), 2.0, true
			)
			_append_outcome_1990(blocks, _outcome_string(strings, "no_warrant_text"), 2.0, true)
			_append_outcome_1990(blocks, _outcome_string(strings, "gang_escaped"), 2.0, true)
		EngineScript.Outcome.WRONG_SUSPECT:
			_append_outcome_1990(blocks, _outcome_string(strings, "chase_headline"), 0.0, false)
			_append_outcome_1990(blocks, _outcome_string(strings, "wrong_interpol"), 2.0, true)
			_append_outcome_1990(
				blocks, _fill_outcome_1990(_outcome_string(strings, "trailed"), [suspect]), 2.0, true
			)
			_append_outcome_1990(
				blocks,
				_fill_outcome_1990(_outcome_string(strings, "wrong_warrant"), [warrant_suspect]),
				2.0,
				true
			)
			_append_outcome_1990(blocks, _outcome_string(strings, "false_arrest"), 2.0, true)
			_append_outcome_1990(blocks, _outcome_string(strings, "better_luck"), 2.0, true)
		EngineScript.Outcome.SUCCESS:
			_append_outcome_1990(blocks, _outcome_string(strings, "chase_headline"), 0.0, false)
			_append_outcome_1990(
				blocks,
				_fill_outcome_1990(_outcome_string(strings, "success_police"), [city, suspect]),
				2.0,
				true
			)
			_append_outcome_1990(
				blocks,
				_fill_outcome_1990(_outcome_string(strings, "success_loot"), [suspect, item, city]),
				2.0,
				true
			)
			_append_outcome_1990(blocks, _outcome_string(strings, "success_thanks"), 2.0, true)
			if bool(context.get("promoted", false)):
				_append_outcome_1990(
					blocks,
					_fill_outcome_1990(_outcome_string(strings, "promotion"), [detective]),
					2.0,
					true
				)
				_append_outcome_1990(
					blocks,
					_fill_outcome_1990(_outcome_string(strings, "new_rank"), [rank]),
					2.0,
					true
				)
			else:
				_append_outcome_1990(blocks, _outcome_string(strings, "success_record"), 2.0, true)
			_append_outcome_1990(
				blocks,
				_fill_outcome_1990(_outcome_string(strings, "countdown"), [count_word, case_word]),
				2.0,
				true
			)
		EngineScript.Outcome.CARMEN:
			_append_outcome_1990(blocks, _outcome_string(strings, "chase_headline"), 0.0, false)
			_append_outcome_1990(blocks, _outcome_string(strings, "carmen_fantastic"), 2.0, true)
			_append_outcome_1990(blocks, _outcome_string(strings, "carmen_caught"), 2.0, true)
			_append_outcome_1990(blocks, _outcome_string(strings, "carmen_hof"), 2.0, true)
	return blocks


static func _append_outcome_1990(
	blocks: Array[Dictionary],
	text: String,
	delay: float,
	blank_before: bool
) -> void:
	if text.is_empty():
		return
	blocks.append({"text": text, "delay": delay, "blank_before": blank_before})


static func _outcome_string(strings: Dictionary, key: String) -> String:
	return str(strings.get("outcome_" + key, ""))


## Substitui os marcadores `%Fs`/`%s` na ordem em que aparecem. Os templates
## do EXE usam `%Fs` para o nome do rank e a palavra de contagem (a formatação
## far string do original) e `%s` para os demais valores.
static func _fill_outcome_1990(template: String, values: Array) -> String:
	var result: String = template
	for value: Variant in values:
		var marker: String = "%Fs" if result.contains("%Fs") else "%s"
		var index: int = result.find(marker)
		if index < 0:
			continue
		result = (
			result.substr(0, index) + str(value)
			+ result.substr(index + marker.length())
		)
	return result


func get_state_name() -> String:
	match state:
		State.TITLE:
			return "title"
		State.SIGN_ON:
			return "sign_on"
		State.ASSIGNMENT:
			return "assignment"
		State.CITY:
			return "city"
	return "unknown"


func _build_pages() -> void:
	pages.clear()
	var rank: String = get_rank_name()
	pages.append(
		_string("sign_on_identified") + detective_name + _string("sign_on_period")
		+ _string("sign_on_rank") + rank + ".\r"
	)
	# A captura autentica (F10c, assignment.png) mostra "*** FLASH ***" e
	# "The treasure has been identified..." na mesma pagina.
	pages.append(
		_string("assignment_flash") + city_name + ".\r"
		+ _string("assignment_treasure") + item_name + ".\r"
	)
	var scene: String = _string("assignment_male") if suspect_sex == 1 else _string("assignment_female")
	var pronoun: String = _string("assignment_his") if suspect_sex == 1 else _string("assignment_her")
	pages.append(scene + _string("assignment_header") + city_name + pronoun)
	pages.append(
		_string("assignment_deadline") + rank + _string("assignment_space")
		+ detective_name + ".\r"
	)


func _string(key: String) -> String:
	return str(_strings.get(key, ""))


func _array(container: Dictionary, key: String) -> Array:
	var value: Variant = container.get(key, null)
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _dictionary(container: Dictionary, key: String) -> Dictionary:
	var value: Variant = container.get(key, null)
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value as Dictionary
