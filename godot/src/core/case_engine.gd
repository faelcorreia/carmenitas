extends RefCounted

## Loop de caso completo (F6), portado das funcoes 1986:
##
## - grafo de viagens: build_travel_graph (0x10a7c) / city_within_hops (0x10b01)
## - pistas: generate_clues (0x11e4e) e format_message (0x12770)
## - movimento do suspeito: move_suspect (0x1206c)
## - mandado: warrant_computer (0x1034c)
## - investigacao e prisao: city_map_investigate (0x11aaa)
## - relogio e prazo: advance_game_clock (0x126a8)
##
## Tudo e deterministico: nenhuma leitura de tempo real, e todo sorteio vem do
## LCG unico da sessao. A ordem segue o original: descricao da cidade, movimento
## do suspeito, pistas e relogio; o grafo e construido uma vez por sessao.

const RngBaseScript = preload("res://src/core/rng_base.gd")
const RngFactoryScript = preload("res://src/core/rng_factory.gd")
const Lcg32Script = preload("res://src/core/lcg32_1990.gd")
const ClockScript = preload("res://src/core/game_clock.gd")
const CaseFileScript = preload("res://src/core/case_file.gd")
const CaseTypesScript = preload("res://src/core/case_types.gd")
const TravelGraphScript = preload("res://src/core/travel_graph.gd")

const START_MINUTES: int = 9 * 60
const MAX_MOVES_FALLBACK: int = 4
const WARRANT_HOURS: int = 3
## `FUN_0000_E001` (`0xE001`): a animação "Wait..." é um `do..while` que
## consome `rng(4)` + `rng(0xF)` por iteração enquanto a cue 217 toca. Três
## medições no debugger (cycles 3000/10000, speaker ligado/desligado) deram
## exatamente 250 draws = 125 iterações por COMPUTE. O valor acompanha a
## duração da cue 217 no relógio de quadro; 125 é o valor medido no DOSBox e
## é a referência usada pelo port (ver `reference/1990/README.md` §5.12).
const WARRANT_WAIT_FRAMES_1990: int = 125
const FIRST_INVESTIGATION_HOURS: int = 2
const MAX_INVESTIGATION_HOURS: int = 4
const ATTRIBUTE_ATTEMPTS: int = 5
## O original repete `rng(3)` ate a categoria existir nas duas listas
## (0x12B42); o limite e' uma trava de seguranca do port, nao um valor provado.
const CATEGORY_ATTEMPTS_1990: int = 256
const AUDIO_SUSPECT_INTRO_SPAN: int = 2
const AUDIO_PREVIOUS_INTRO_SPAN: int = 2
const AUDIO_GROUP_1_SPAN: int = 3
const AUDIO_GROUP_2_SPAN: int = 3
const DEADLINE_DAY_NUMBER: int = 7
const DEADLINE_HOUR: int = 17

## Estilo da composição da fala da testemunha. O 1986 usa as tabelas do
## `.CIT`/`program.json`; o 1990 usa as tabelas 1990 do pack e acrescenta o
## sujeito antes da frase do país (as frases 1990 são só o predicado).
const CLUE_STYLE_1986: String = "1986"
const CLUE_STYLE_1990: String = "1990"

enum Outcome {
	NONE,
	TIMEOUT,
	NO_WARRANT,
	WRONG_SUSPECT,
	SUCCESS,
	CARMEN,
}

enum WarrantResult {
	UNSET,
	ELIMINATED,
	ONE,
	MANY,
}

var rng: RngBaseScript = null
var clock: ClockScript = null
var case_file: CaseFileScript = null

var seed: int = 0
var case_number: int = 1
var detective_name: String = ""
var solved_cases_before: int = 0

var cities: Array = []
var city_data_by_stem: Dictionary = {}
var suspects: Array = []
var ranks: Array = []
var rank_levels: Array = []
var clue_tables: Dictionary = {}
var warrant_labels: Array = []
var warrant_options: Array = []
var movement_budget: Array = []
var rng_spans: Dictionary = {}

var city_index: int = 0
var city_description: String = ""
var suspect_city_index: int = 0
var previous_suspect_city_index: int = -1
var suspect_index: int = 0
var moves_used: int = 0
var move_budget: int = MAX_MOVES_FALLBACK
var investigation_hours: int = FIRST_INVESTIGATION_HOURS
var hideout_location: int = 0
var henchman_flag: bool = false
## Variantes 1990 do resultado da investigacao (`FUN_1000_2edd`):
## `investigation_weapon_variant` e a arte/arma da transicao (`rng(2)` em
## `0x131A6`, linha 159 do decompilado); a mesma variante escolhe a pose de
## fuga (`investigation_escape_pose` repete o valor, sem novo draw).
## `investigation_transition_sound` e o som da transicao (`rng(2)` em
## `0x131FB`, linha 190). Sao expostos para a apresentacao usar o valor
## sorteado em vez de derivar.
var investigation_weapon_variant: int = -1
var investigation_transition_sound: int = -1
var investigation_escape_pose: int = -1

var warrant_fields: PackedInt32Array = PackedInt32Array()
var warrant_suspect_index: int = -1
var warrant_result: int = WarrantResult.UNSET
var warrant_names: PackedStringArray = PackedStringArray()

var clues: Array = []
var adjacency: Array = []

## Estilo das pistas desta sessão (`1986` ou `1990`); vem do programa.
## `last_role_index` é o índice do papel sorteado na última pista construída,
## guardado no clue para o retrato 1990 (1101 + (categoria-1)*3 + índice).
var clue_style: String = CLUE_STYLE_1986
## `1986` ou `1990`: muda movimento, pausa noturna e ordem da pista. Vem do
## programa; o caminho 1986 não define `case_style`.
var case_style: String = "1986"
var last_role_index: int = -1

var outcome: int = Outcome.NONE
var stolen_item_name: String = ""
var solved_after: int = 0
var rank_level_after: int = 0
var rank_level_before: int = 0
var promoted: bool = false
var finished: bool = false


## Atalho deterministico para testes e ferramentas: monta um grafo proprio a
## partir de `case_seed` e inicia o caso. O fluxo do jogo usa
## `start_in_session` para compartilhar um unico LCG e um unico grafo.
func start(
	case_seed: int,
	city_stem: String,
	actual_suspect: int,
	p_cities: Array,
	p_city_data_by_stem: Dictionary,
	program: Dictionary,
	p_detective_name: String,
	p_solved_cases: int,
	p_case_number: int = 1
) -> bool:
	var is_1990: bool = str(program.get("case_style", "")) == "1990"
	var session_rng: RngBaseScript
	var session_adjacency: Array
	if is_1990:
		session_rng = Lcg32Script.new(case_seed)
		session_adjacency = TravelGraphScript.build_1990(
			session_rng, p_cities.size(), p_cities
		)
	else:
		session_rng = RngFactoryScript.create(
			RngFactoryScript.MODE_CLASSIC, case_seed
		)
		session_adjacency = TravelGraphScript.build(session_rng, p_cities.size())
	return start_in_session(
		session_rng,
		session_adjacency,
		"",
		city_stem,
		actual_suspect,
		p_cities,
		p_city_data_by_stem,
		program,
		p_detective_name,
		p_solved_cases,
		p_case_number
	)


## Inicia um caso dentro da sessao: `session_rng` e `session_adjacency` sao os
## da sessao (o grafo foi construido antes do sign-on). `seed` vira o
## checkpoint do inicio do caso (estado do LCG antes de entrar na cidade).
func start_in_session(
	session_rng: RngBaseScript,
	session_adjacency: Array,
	p_stolen_item: String,
	city_stem: String,
	actual_suspect: int,
	p_cities: Array,
	p_city_data_by_stem: Dictionary,
	program: Dictionary,
	p_detective_name: String,
	p_solved_cases: int,
	p_case_number: int = 1
) -> bool:
	if session_rng == null or p_cities.is_empty() or p_city_data_by_stem.is_empty():
		return false
	if session_adjacency.size() != p_cities.size():
		return false
	seed = session_rng.get_state()
	case_number = p_case_number
	detective_name = p_detective_name
	solved_cases_before = maxi(p_solved_cases, 0)
	cities = p_cities
	city_data_by_stem = p_city_data_by_stem
	suspects = _array(program, "suspects")
	ranks = _array(program, "ranks")
	rank_levels = _array(program, "rank_levels")
	clue_tables = _dictionary(program, "clue_tables")
	warrant_labels = _array(program, "warrant_labels")
	warrant_options = _array(program, "warrant_options")
	movement_budget = _array(program, "movement_budget")
	rng_spans = _dictionary(program, "rng_spans")
	clue_style = str(program.get("clue_style", CLUE_STYLE_1986))
	case_style = str(program.get("case_style", "1986"))
	if suspects.is_empty():
		return false

	suspect_index = actual_suspect
	var city: int = _find_city_index(city_stem)
	if city < 0 or suspect_index < 0 or suspect_index >= suspects.size():
		return false
	city_index = city
	city_description = ""
	suspect_city_index = city
	previous_suspect_city_index = -1
	moves_used = 0
	move_budget = _movement_budget_for(solved_cases_before)
	investigation_hours = FIRST_INVESTIGATION_HOURS
	hideout_location = 0
	henchman_flag = false
	warrant_fields.resize(CaseTypesScript.WARRANT_FIELD_COUNT)
	for index: int in range(warrant_fields.size()):
		warrant_fields[index] = 0
	warrant_suspect_index = -1
	warrant_result = WarrantResult.UNSET
	warrant_names = PackedStringArray()
	clues.clear()
	outcome = Outcome.NONE
	stolen_item_name = p_stolen_item
	finished = false
	solved_after = solved_cases_before
	rank_level_before = _rank_level_for(solved_cases_before)
	rank_level_after = rank_level_before
	promoted = false

	rng = session_rng
	adjacency = _copy_adjacency(session_adjacency)
	clock = ClockScript.new()
	clock.advance_minutes(START_MINUTES)

	case_file = CaseFileScript.new(case_number, seed, StringName(city_stem))
	case_file.suspect_index = suspect_index
	var suspect: Dictionary = suspects[suspect_index] as Dictionary
	case_file.suspect_attributes[0] = int(suspect.get("sex", 1))
	var attributes: Array = _array(suspect, "attributes")
	for index: int in range(mini(attributes.size(), 5)):
		case_file.suspect_attributes[index + 1] = int(attributes[index])

	_enter_city()
	return true


func get_city_stem(index: int = -1) -> String:
	var resolved: int = city_index if index < 0 else index
	if resolved < 0 or resolved >= cities.size():
		return ""
	var value: Variant = cities[resolved]
	if typeof(value) != TYPE_DICTIONARY:
		return ""
	return str((value as Dictionary).get("stem", ""))


func get_city_name(index: int = -1) -> String:
	var resolved: int = city_index if index < 0 else index
	if resolved < 0 or resolved >= cities.size():
		return ""
	var value: Variant = cities[resolved]
	if typeof(value) != TYPE_DICTIONARY:
		return ""
	var city: Dictionary = value as Dictionary
	return str(city.get("name", city.get("stem", "")))


func get_neighbors() -> Array:
	if city_index < 0 or city_index >= adjacency.size():
		return []
	return adjacency[city_index]


## Custo em horas do voo. 1986 (`0x106ef`): `|dx|+|dy|` sobre 50, mais 3.
## 1990 (`FUN_0000_ecc2`, `0xecc2`): `(|dx|+|dy|+1)/40 + 2`, limitado a 7.
func get_travel_hours(destination: int) -> int:
	if not get_neighbors().has(destination):
		return 0
	var origin: Dictionary = _city_geo(city_index)
	var target: Dictionary = _city_geo(destination)
	var delta: int = absi(int(target.get("map_a", 0)) - int(origin.get("map_a", 0)))
	delta += absi(int(target.get("map_b", 0)) - int(origin.get("map_b", 0)))
	if case_style == "1990":
		return mini((delta + 1) / 40 + 2, 7)
	return delta / 50 + 3


func get_clue_location(index: int) -> String:
	if index < 0 or index >= clues.size():
		return ""
	return str((clues[index] as Dictionary).get("location", ""))


func get_clue_category(index: int) -> int:
	if index < 0 or index >= clues.size():
		return 0
	return int((clues[index] as Dictionary).get("category", 0))


## Índice do papel sorteado no clue (0..2); o retrato 1990 é
## `1101 + (categoria-1)*3 + role_index`.
func get_clue_role_index(index: int) -> int:
	if index < 0 or index >= clues.size():
		return -1
	return int((clues[index] as Dictionary).get("role_index", -1))


func get_suspect_name() -> String:
	if suspect_index < 0 or suspect_index >= suspects.size():
		return ""
	return str((suspects[suspect_index] as Dictionary).get("name", ""))


func get_suspect_sex() -> int:
	if suspect_index < 0 or suspect_index >= suspects.size():
		return 1
	return int((suspects[suspect_index] as Dictionary).get("sex", 1))


func get_rank_name(level: int = -1) -> String:
	var resolved: int = rank_level_after if level < 0 else level
	if ranks.is_empty():
		return ""
	return str(ranks[clampi(resolved - 1, 0, ranks.size() - 1)])


func get_solved_cases() -> int:
	return solved_after


func get_weekday_name() -> String:
	return ""


## ---- mandado -------------------------------------------------------------

func cycle_warrant_field(field_index: int, delta: int) -> void:
	if field_index < 0 or field_index >= warrant_fields.size():
		return
	var options: Array = []
	if field_index < warrant_options.size() and typeof(warrant_options[field_index]) == TYPE_ARRAY:
		options = warrant_options[field_index] as Array
	var maximum: int = options.size()
	var value: int = warrant_fields[field_index] + delta
	if maximum <= 0:
		value = 0
	elif value > maximum:
		value = 0
	elif value < 0:
		value = maximum
	warrant_fields[field_index] = value


func warrant_option_text(field_index: int) -> String:
	if field_index < 0 or field_index >= warrant_fields.size():
		return ""
	var value: int = warrant_fields[field_index]
	if value == 0:
		return ""
	if field_index >= warrant_options.size():
		return ""
	var options: Array = warrant_options[field_index] as Array
	if value - 1 >= options.size():
		return ""
	return str(options[value - 1])


## Executa o computador de mandados (0x1034c): confere todos os suspeitos,
## grava o mandado apenas quando sobra exatamente um, e avanca 3 horas.
func compute_warrant() -> Dictionary:
	# 1990 (`FUN_0000_E001`, `0xE001`): depois de varrer os 10 suspeitos, o
	# original imprime "Wait..." e consome `rng(4)` (`0xE09A`) + `rng(0xF)`
	# (`0xE0AE`) por iteracao de um `do..while`, enquanto a cue 217 toca. O
	# numero foi medido no debugger (250 draws = 125 iteracoes em tres runs);
	# a regra e 2 draws por quadro da cue, e `WARRANT_WAIT_FRAMES_1990` fixa o
	# valor medido para o relogio de quadro do DOSBox (README §5.12).
	var matches: Array[int] = []
	for index: int in range(suspects.size()):
		var suspect: Dictionary = suspects[index] as Dictionary
		var matched: bool = true
		for field: int in range(CaseTypesScript.WARRANT_FIELD_COUNT):
			var wanted: int = warrant_fields[field]
			if wanted != 0 and wanted != _suspect_field(suspect, field):
				matched = false
				break
		if matched:
			matches.append(index)
	if case_style == "1990":
		for _frame: int in range(WARRANT_WAIT_FRAMES_1990):
			rng.next_int(0, 4)
			rng.next_int(0, 15)
	warrant_names = PackedStringArray()
	if matches.size() == 0:
		warrant_result = WarrantResult.ELIMINATED
		warrant_suspect_index = -1
	elif matches.size() == 1:
		warrant_result = WarrantResult.ONE
		warrant_suspect_index = matches[0]
		warrant_names.append(get_suspect_name_for(matches[0]))
	else:
		warrant_result = WarrantResult.MANY
		warrant_suspect_index = -1
		for index: int in matches:
			warrant_names.append(get_suspect_name_for(index))
	_advance_hours(WARRANT_HOURS, true)
	return {
		"result": warrant_result,
		"names": warrant_names,
		"suspect_index": warrant_suspect_index,
	}


func get_suspect_name_for(index: int) -> String:
	if index < 0 or index >= suspects.size():
		return ""
	return str((suspects[index] as Dictionary).get("name", ""))


## ---- viagem --------------------------------------------------------------

func travel_to(destination: int) -> bool:
	if finished or outcome != Outcome.NONE:
		return false
	var neighbors: Array = get_neighbors()
	if not neighbors.has(destination):
		return false
	var hours: int = get_travel_hours(destination)
	city_index = destination
	# Durante a viagem o original desliga a pausa noturna (flag 0x14 = 0).
	_advance_hours(hours, false)
	if outcome != Outcome.NONE:
		return true
	_enter_city()
	return true


## ---- investigacao --------------------------------------------------------

func investigate(location_index: int) -> Dictionary:
	if finished or outcome != Outcome.NONE:
		return _investigation_result("finished", "")
	if location_index < 1 or location_index > clues.size():
		return _investigation_result("invalid", "")
	investigation_weapon_variant = -1
	investigation_transition_sound = -1
	investigation_escape_pose = -1
	var suspect_city: bool = case_style == "1990" and city_index == suspect_city_index
	# 0x13143: com esconderijo ja sorteado, investigar o proprio esconderijo
	# prende. O sorteio (0x1312F) so acontece na primeira investigacao na
	# cidade do suspeito, depois do resultado e repetindo enquanto cair no
	# local investigado (ver abaixo).
	var arrest: bool = hideout_location > 0 and location_index == hideout_location
	# O caminho 1986 prende antes do relogio/audio; so o resultado 1990
	# (`FUN_1000_2edd`) continua ate os draws de transicao depois do arrest.
	if arrest and case_style != "1990":
		_resolve_arrest()
		return _investigation_result("arrest", "")
	var hours: int = investigation_hours
	if investigation_hours < MAX_INVESTIGATION_HOURS:
		investigation_hours += 1
	var hint: bool = false
	# Latch 0xEC04 do original: o som group_2 (0x11d80) toca sempre que o
	# suspeito saiu desta cidade com [0x12] != 0; a mensagem do capanga so
	# aparece enquanto [0x12] < 3. Os dois sinais ficam separados em
	# `henchman_sound` (som) e no kind "henchman" (mensagem).
	var henchman_sound: bool = false
	if city_index == previous_suspect_city_index:
		henchman_sound = henchman_flag
		if henchman_flag and moves_used < 3:
			hint = true
		henchman_flag = false
	_advance_hours(hours, true)
	# 0x11d47/0x11d80: dois draws de audio antes de tratar o timeout.
	if city_index == suspect_city_index:
		rng.next_int(0, _rng_span("investigate_intro_suspect", AUDIO_SUSPECT_INTRO_SPAN) - 1)
		rng.next_int(0, _rng_span("investigate_group_1", AUDIO_GROUP_1_SPAN) - 1)
	elif henchman_sound:
		rng.next_int(0, _rng_span("investigate_group_2", AUDIO_GROUP_2_SPAN) - 1)
		rng.next_int(0, _rng_span("investigate_intro_previous", AUDIO_PREVIOUS_INTRO_SPAN) - 1)
	if outcome == Outcome.TIMEOUT:
		return _investigation_result("timeout", "")
	# 0x1312F..0x13141: o esconderijo e' sorteado *depois* do resultado da
	# investigacao (o port antes sorteava na entrada, antes dos draws de
	# audio) e o `do..while` repete `rng(2)+1` enquanto cair no local
	# confirmado (`local_12`). O original nao tem contador; o port usa o mesmo
	# limite de seguranca do retry de categoria para nao travar quando a
	# cidade so tem um local.
	if suspect_city and hideout_location == 0:
		var hideout: int = rng.next_int(0, 2) + 1
		var attempts: int = 0
		while hideout == location_index and attempts < CATEGORY_ATTEMPTS_1990:
			hideout = rng.next_int(0, 2) + 1
			attempts += 1
		hideout_location = hideout
	var previous_city: bool = (
		case_style == "1990"
		and previous_suspect_city_index > 0
		and city_index == previous_suspect_city_index
		and city_index != suspect_city_index
	)
	if suspect_city:
		# `FUN_1000_2edd` depois do relogio: arte/pose da transicao
		# (`rng(2)` em 0x131A6, que o decompilado mostra como linha 159) e
		# som da transicao (`rng(2)` em 0x131FB, linha 190). A mesma variante
		# escolhe a arma e a pose de fuga (`FUN_1000_3eb1`), por isso o port
		# expoe os dois campos com o mesmo valor em vez de consumir um
		# terceiro draw que o original nao faz.
		investigation_weapon_variant = rng.next_int(0, 2)
		investigation_transition_sound = rng.next_int(0, 2)
		investigation_escape_pose = investigation_weapon_variant
	elif previous_city:
		# Ramo da cidade anterior: som `rng(3)` (0x13281) e arte `rng(2)`
		# (0x132A5), na ordem do disassembly.
		investigation_transition_sound = rng.next_int(0, 3)
		investigation_weapon_variant = rng.next_int(0, 2)
	if arrest:
		_resolve_arrest()
		var arrest_result: Dictionary = _investigation_result("arrest", "")
		_attach_investigation_variants(arrest_result)
		return arrest_result
	if suspect_city:
		var fled: Dictionary = _investigation_result("suspect_fled", "")
		_attach_investigation_variants(fled)
		return fled
	var result: Dictionary = _investigation_result("henchman" if hint else "suspicious", "")
	result["henchman_sound"] = henchman_sound
	_attach_investigation_variants(result)
	return result


func _attach_investigation_variants(result: Dictionary) -> void:
	result["weapon_variant"] = investigation_weapon_variant
	result["transition_sound"] = investigation_transition_sound
	result["escape_pose"] = investigation_escape_pose


func _investigation_result(kind: String, message: String) -> Dictionary:
	return {"kind": kind, "message": message, "outcome": outcome, "finished": finished}


func _resolve_arrest() -> void:
	finished = true
	if warrant_suspect_index == suspect_index:
		if suspect_index == 0:
			outcome = Outcome.CARMEN
			solved_after = solved_cases_before
		else:
			outcome = Outcome.SUCCESS
			solved_after = solved_cases_before + 1
		rank_level_after = _rank_level_for(solved_after)
		promoted = rank_level_after != rank_level_before
	else:
		solved_after = solved_cases_before
		rank_level_after = rank_level_before
		if warrant_suspect_index < 0:
			outcome = Outcome.NO_WARRANT
		else:
			outcome = Outcome.WRONG_SUSPECT


## ---- epilogo -------------------------------------------------------------

func get_outcome_text(strings: Dictionary) -> String:
	match outcome:
		Outcome.TIMEOUT:
			return (
				str(strings.get("timeout_prefix", "")) + get_suspect_name()
				+ str(strings.get("timeout_suffix", ""))
			)
		Outcome.NO_WARRANT:
			return (
				str(strings.get("no_warrant_prefix", "")) + get_suspect_name()
				+ str(strings.get("no_warrant_suffix", ""))
				+ str(strings.get("gang_escaped", ""))
			)
		Outcome.WRONG_SUSPECT:
			return (
				str(strings.get("wrong_suspect_prefix", "")) + get_suspect_name()
				+ str(strings.get("wrong_suspect_middle", ""))
				+ get_suspect_name_for(warrant_suspect_index)
				+ str(strings.get("sign_on_period", ""))
				+ str(strings.get("wrong_suspect_suffix", ""))
			)
		Outcome.CARMEN:
			return (
				str(strings.get("carmen_caught", ""))
				+ str(strings.get("carmen_hof", ""))
			)
		Outcome.SUCCESS:
			return (
				str(strings.get("success_prefix", "")) + get_city_name()
				+ str(strings.get("success_police", "")) + get_suspect_name()
				+ str(strings.get("success_loot", ""))
				+ _stolen_item_text()
				+ str(strings.get("success_return", "")) + get_city_name()
				+ str(strings.get("sign_on_period", ""))
				+ str(strings.get("success_thanks", ""))
			)
	return ""


## Substitui @0/@1/@2 (e, quando a tabela tem a 4.ª forma, @3) pelos
## pronomes do sexo do suspeito (0x12770). O 1986 traz três formas; o 1990
## acrescenta a forma objeto (him/her) sem mudar o caminho clássico.
func substitute_pronouns(text: String, sex: int = -1) -> String:
	var resolved_sex: int = get_suspect_sex() if sex < 0 else sex
	var pronouns: Dictionary = _dictionary(clue_tables, "pronouns")
	var values: Array = _array(pronouns, "male" if resolved_sex == 1 else "female")
	var result: String = text
	for index: int in range(values.size()):
		result = result.replace("@%d" % index, str(values[index]))
	return result


func get_clue_display_text(index: int) -> String:
	if index < 0 or index >= clues.size():
		return ""
	var clue: Dictionary = clues[index] as Dictionary
	return substitute_pronouns(str(clue.get("text", "")))


func get_rank_message(strings: Dictionary) -> String:
	if outcome != Outcome.SUCCESS:
		return ""
	if promoted:
		return (
			str(strings.get("rank_promotion", "")) + detective_name
			+ str(strings.get("rank_new", "")) + get_rank_name()
			+ str(strings.get("sign_on_period", ""))
		)
	return str(strings.get("rank_same", ""))


## Paginas iniciais de cada desfecho, na ordem do original.
func get_outcome_intro_pages(strings: Dictionary) -> Array[String]:
	var pages: Array[String] = []
	match outcome:
		Outcome.TIMEOUT:
			pages.append(
				str(strings.get("timeout_prefix", "")) + get_suspect_name()
				+ str(strings.get("timeout_suffix", ""))
			)
		Outcome.NO_WARRANT:
			pages.append(
				str(strings.get("no_warrant_prefix", "")) + get_suspect_name()
				+ str(strings.get("no_warrant_suffix", ""))
			)
			pages.append(str(strings.get("gang_escaped", "")))
		Outcome.WRONG_SUSPECT:
			pages.append(
				str(strings.get("wrong_suspect_prefix", "")) + get_suspect_name()
				+ str(strings.get("wrong_suspect_middle", ""))
				+ get_suspect_name_for(warrant_suspect_index)
				+ str(strings.get("sign_on_period", ""))
			)
			pages.append(str(strings.get("wrong_suspect_suffix", "")))
		Outcome.CARMEN:
			pages.append(str(strings.get("carmen_caught", "")))
			pages.append(str(strings.get("carmen_hof", "")))
		Outcome.SUCCESS:
			var period: String = str(strings.get("success_period", strings.get("sign_on_period", "")))
			pages.append(
				str(strings.get("success_prefix", "")) + get_city_name()
				+ str(strings.get("success_police", "")) + get_suspect_name()
				+ period
			)
			pages.append(
				get_suspect_name() + str(strings.get("success_loot", ""))
				+ _stolen_item_text()
				+ str(strings.get("success_return", "")) + get_city_name()
				+ period
			)
	return pages


## Pagina 3 do sucesso: agradecimento + mensagem de rank (0x11516).
func get_success_rank_page(strings: Dictionary) -> String:
	if outcome != Outcome.SUCCESS:
		return ""
	return str(strings.get("success_thanks", "")) + get_rank_message(strings)


## Pagina final do sucesso: quantos casos faltam para a proxima promocao.
## O original conta as entradas iguais de `rank_levels` a partir do total
## resolvido (inclusive), limitado a 4 (0x115c9).
func get_success_countdown_page(strings: Dictionary) -> String:
	if outcome != Outcome.SUCCESS:
		return ""
	var count: int = 1
	var start: int = clampi(solved_after, 0, maxi(rank_levels.size() - 1, 0))
	var level: int = rank_level_after
	var index: int = start + 1
	while index < rank_levels.size() and int(rank_levels[index]) == level:
		count += 1
		index += 1
	count = clampi(count, 1, 4)
	var keys: Array[String] = ["rank_count_one", "rank_count_two", "rank_count_three", "rank_count_four"]
	return str(strings.get(keys[count - 1], "")) + str(strings.get("rank_count_suffix", ""))


## Conta os casos que faltam para a próxima promoção, sem o limite de 4 do
## 1986. O 1990 usa a tabela One..Ten do EXE no lugar das quatro strings de
## contagem; a ponte do pack troca `rank_levels` pela tabela de limiares 1990,
## então o mesmo cálculo devolve o número do original.
func get_success_countdown_count() -> int:
	var count: int = 1
	var start: int = clampi(solved_after, 0, maxi(rank_levels.size() - 1, 0))
	var level: int = rank_level_after
	var index: int = start + 1
	while index < rank_levels.size() and int(rank_levels[index]) == level:
		count += 1
		index += 1
	return count


## Item roubado sorteado por `attach_city`; o epilogo precisa citar o mesmo
## tesouro mostrado na atribuicao. Sem ele, cai no item da cidade atual.
func get_stolen_item_name() -> String:
	return _stolen_item_text()


func set_stolen_item_name(value: String) -> void:
	stolen_item_name = value


func _stolen_item_text() -> String:
	if not stolen_item_name.is_empty():
		return stolen_item_name
	var city: Dictionary = _city_data(city_index)
	var items: Array = _array(city, "items")
	if items.is_empty():
		return ""
	var index: int = clampi((seed + case_number) % items.size(), 0, items.size() - 1)
	return str(items[index])


## ---- internos ------------------------------------------------------------

func _enter_city() -> void:
	# 0x120d3: descricao (registro 3), movimento do suspeito, pistas.
	var city: Dictionary = _city_data(city_index)
	var descriptions: Array = _array(city, "descriptions")
	city_description = ""
	if not descriptions.is_empty():
		var description_index: int = rng.next_int(0, descriptions.size() - 1)
		city_description = str(descriptions[description_index])
	_move_suspect()
	investigation_hours = FIRST_INVESTIGATION_HOURS
	_generate_clues()
	# 0x120d3: ao entrar na cidade, [0x14]=0xffff e advance_game_clock(0),
	# que aplica a pausa noturna (+9 h) quando a hora e >=22 ou <=6. A viagem
	# em si (0x106ef) roda com [0x14]=0; o pulo acontece na chegada.
	_advance_hours(0, true)


## 0x1206c: um draw; se cair na cidade anterior, avanca o indice em anel sem
## novo draw, desistindo quando todos os vizinhos sao a cidade anterior.
func _move_suspect() -> void:
	if city_index != suspect_city_index:
		return
	if moves_used >= move_budget:
		return
	var neighbors: Array = get_neighbors()
	if neighbors.is_empty():
		return
	var count: int = neighbors.size()
	var draw: int = rng.next_int(0, count - 1)
	var candidate: int = int(neighbors[draw])
	if case_style == "1990":
		# 0xEA28..0xEA4E: repete o draw enquanto cair na cidade anterior.
		while candidate == previous_suspect_city_index and count > 1:
			draw = rng.next_int(0, count - 1)
			candidate = int(neighbors[draw])
	else:
		var remaining: int = count
		while candidate == previous_suspect_city_index and remaining > 1:
			draw = (draw + 1) % count
			candidate = int(neighbors[draw])
			remaining -= 1
	previous_suspect_city_index = suspect_city_index
	suspect_city_index = candidate
	if moves_used != 0:
		henchman_flag = true
	moves_used += 1


func _generate_clues() -> void:
	clues.clear()
	hideout_location = 0
	if case_style == "1990":
		_generate_clues_1990()
		return
	var suspect_city: Dictionary = _city_data(suspect_city_index)
	var current_city: Dictionary = _city_data(city_index)
	var candidates: Array = _array(suspect_city, "available_clue_categories").duplicate()
	# A pista e entregue na cidade atual: a categoria precisa existir tambem
	# nela, para haver um local/testemunha (0x11e4e).
	var required: Array = _array(current_city, "available_clue_categories")
	for category: int in range(1, 4):
		var category_value: int = _pick_category(candidates, required)
		if category_value <= 0:
			break
		var text: String = _build_clue_text(category_value, suspect_city)
		var location: String = ""
		var locations: Array = _array(clue_tables, "locations")
		if category_value - 1 < locations.size():
			location = str(locations[category_value - 1])
		clues.append({
			"index": category,
			"category": category_value,
			"location": location,
			"text": text,
			"role_index": last_role_index,
		})
	if city_index == suspect_city_index:
		hideout_location = rng.next_int(0, 2) + 1


## Pista 1990 (`FUN_1000_2B42`, `0x12B42`): tres grupos de tres categorias
## (1-3, 5-7, 9-11), fonte e atributo na ordem provada e a variante do papel
## sorteada por ultimo. A categoria escolhida precisa existir nas duas listas
## (cidade do suspeito e cidade atual); o original repete `rng(3)` ate achar.
## O port limita o retry a `CATEGORY_ATTEMPTS_1990` (trava de seguranca, nao
## provada) e entao pode terminar com menos de tres pistas.
func _generate_clues_1990() -> void:
	var suspect_city: Dictionary = _city_data(suspect_city_index)
	var current_city: Dictionary = _city_data(city_index)
	var suspect_categories: Array = _array(suspect_city, "available_clue_categories")
	var current_categories: Array = _array(current_city, "available_clue_categories")
	var roles_all: Array = _array(clue_tables, "roles")
	var locations: Array = _array(clue_tables, "locations")
	for slot: int in range(3):
		var category: int = -1
		for _attempt: int in range(CATEGORY_ATTEMPTS_1990):
			var candidate: int = slot * 4 + rng.next_int(0, 2) + 1
			if (
				_contains_int(suspect_categories, candidate)
				and _contains_int(current_categories, candidate)
			):
				category = candidate
				break
		if category < 0:
			break
		var body: String = ""
		if city_index == suspect_city_index:
			var sources: Array = _array(clue_tables, "at_suspect_city")
			if not sources.is_empty():
				body = str(sources[rng.next_int(0, sources.size() - 1)])
		elif city_index == previous_suspect_city_index:
			var prefixes: Array = _array(clue_tables, "at_previous_city")
			var prefix: String = ""
			if not prefixes.is_empty():
				prefix = str(prefixes[rng.next_int(0, prefixes.size() - 1)])
			var phrases: Array = _city_clue_phrases(suspect_city, category)
			var phrase: String = ""
			if not phrases.is_empty():
				phrase = str(phrases[rng.next_int(0, phrases.size() - 1)])
			body = compose_speech_1990(prefix, phrase, _attribute_clue(category))
		else:
			var generic: Array = _array(clue_tables, "generic")
			if category - 1 < generic.size():
				body = str(generic[category - 1])
		# O original desenha a variante do papel depois do texto e usa o indice
		# 1-based `categoria*3 - rng(2)`; aqui o indice 0-based e' `2 - rng(2)`.
		var variant: int = 2 - rng.next_int(0, 2)
		last_role_index = variant
		var role: String = ""
		if category - 1 < roles_all.size():
			var group: Array = roles_all[category - 1] as Array
			if variant < group.size():
				role = str(group[variant])
		var location: String = ""
		if category - 1 < locations.size():
			location = str(locations[category - 1])
		clues.append({
			"index": slot + 1,
			"category": category,
			"location": location,
			"text": role + ":\r" + body,
			"role_index": variant,
		})


## 0x11e4e: um unico draw escolhe a posicao; a varredura em anel avanca sem
## novos draws, pulando entradas zeradas e categorias que nao existem na
## cidade atual (a lista exigida). A categoria escolhida e zerada.
func _pick_category(candidates: Array, required: Array) -> int:
	var count: int = candidates.size()
	if count == 0 or required.is_empty():
		return 0
	var index: int = rng.next_int(0, count - 1)
	for _scan: int in range(count):
		var value: int = int(candidates[index])
		if value != 0 and _contains_int(required, value):
			candidates[index] = 0
			return value
		index = (index + 1) % count
	return 0


## JSON decodifica numeros como float; comparar por valor inteiro.
func _contains_int(values: Array, wanted: int) -> bool:
	for value: Variant in values:
		if int(value) == wanted:
			return true
	return false


func _build_clue_text(category: int, suspect_city: Dictionary) -> String:
	var role: String = _pick_role(category)
	if clue_style == CLUE_STYLE_1990:
		return _build_clue_text_1990(category, suspect_city, role)
	var text: String = role + ":\r"
	if city_index == previous_suspect_city_index:
		var source: Array = _array(clue_tables, "at_previous_city")
		if not source.is_empty():
			text += str(source[rng.next_int(0, source.size() - 1)])
		var phrases: Array = _city_clue_phrases(suspect_city, category)
		if not phrases.is_empty():
			text += str(phrases[rng.next_int(0, phrases.size() - 1)])
		text += _attribute_clue(category)
	elif city_index == suspect_city_index:
		var sources: Array = _array(clue_tables, "at_suspect_city")
		if not sources.is_empty():
			text += str(sources[rng.next_int(0, sources.size() - 1)])
	else:
		var generic: Array = _array(clue_tables, "generic")
		if category - 1 < generic.size():
			text += str(generic[category - 1])
	return text


## Sorteia o papel da testemunha e guarda o índice (0..2) da última escolha,
## para o retrato 1990. O caminho 1986 não lê `last_role_index`.
func _pick_role(category: int) -> String:
	last_role_index = -1
	var roles_all: Array = _array(clue_tables, "roles")
	if category - 1 >= roles_all.size():
		return ""
	var roles: Array = roles_all[category - 1] as Array
	if roles.is_empty():
		return ""
	last_role_index = rng.next_int(0, roles.size() - 1)
	return str(roles[last_role_index])


## Composição 1990 da fala da testemunha: prefixo + sujeito + frase do país,
## com ponto final, e depois o atributo completo. As frases 1990 do país são
## só o predicado ("left in a plane..."), então o sujeito é inserido aqui. O
## ponto depois do atributo não é duplicado quando a frase já termina em
## `.`/`!`/`?`.
static func compose_speech_1990(
	prefix: String, city_phrase: String, attribute_phrase: String
) -> String:
	var body: String = prefix.strip_edges()
	var phrase: String = city_phrase.strip_edges()
	if not phrase.is_empty():
		body += " @1 " + _sentence_end(phrase)
	var attribute: String = attribute_phrase.strip_edges()
	if not attribute.is_empty():
		body += " " + _sentence_end(attribute)
	return body


static func _sentence_end(text: String) -> String:
	var value: String = text.strip_edges()
	if value.is_empty():
		return ""
	var last: int = value.unicode_at(value.length() - 1)
	if last == 46 or last == 33 or last == 63:
		return value
	return value + "."


## Fala 1990. Usa as tabelas 1990 do pack: prefixos sem espaço à direita,
## respostas genéricas, falas da cidade do suspeito e papéis. O atributo sai
## de `_attribute_clue`, que lê as frases 1990 (sem ponto final). O caminho
## 1986 não entra aqui.
func _build_clue_text_1990(
	category: int, suspect_city: Dictionary, role: String
) -> String:
	var text: String = role + ":\r"
	if city_index == previous_suspect_city_index:
		var prefixes: Array = _array(clue_tables, "at_previous_city")
		var prefix: String = ""
		if not prefixes.is_empty():
			prefix = str(prefixes[rng.next_int(0, prefixes.size() - 1)])
		var phrases: Array = _city_clue_phrases(suspect_city, category)
		var phrase: String = ""
		if not phrases.is_empty():
			phrase = str(phrases[rng.next_int(0, phrases.size() - 1)])
		var attribute: String = _attribute_clue(category)
		text += compose_speech_1990(prefix, phrase, attribute)
	elif city_index == suspect_city_index:
		var sources: Array = _array(clue_tables, "at_suspect_city")
		if not sources.is_empty():
			text += str(sources[rng.next_int(0, sources.size() - 1)])
	else:
		var generic: Array = _array(clue_tables, "generic")
		if category - 1 < generic.size():
			text += str(generic[category - 1])
	return text


func _attribute_clue(category: int) -> String:
	var thresholds_all: Array = _array(clue_tables, "attribute_thresholds")
	var phrases_all: Array = _array(clue_tables, "attribute_phrases")
	var attribute: int = rng.next_int(0, maxi(thresholds_all.size() - 1, 0))
	var chosen: int = -1
	for _attempt: int in range(ATTRIBUTE_ATTEMPTS):
		var table: Array = []
		if attribute < thresholds_all.size() and typeof(thresholds_all[attribute]) == TYPE_ARRAY:
			table = thresholds_all[attribute] as Array
		var threshold: int = 0
		if category - 1 < table.size():
			threshold = int(table[category - 1])
		if threshold >= rng.next_int(0, 256):
			chosen = attribute
			break
		attribute = (attribute + 1) % maxi(thresholds_all.size(), 1)
	if chosen < 0:
		return ""
	var suspect: Dictionary = suspects[suspect_index] as Dictionary
	var value: int = _suspect_attribute(suspect, chosen)
	if chosen >= phrases_all.size() or value <= 0:
		return ""
	var values: Array = phrases_all[chosen] as Array
	if value - 1 >= values.size():
		return ""
	var phrases: Array = values[value - 1] as Array
	if phrases.is_empty():
		return ""
	return " " + str(phrases[rng.next_int(0, phrases.size() - 1)])


func _city_clue_phrases(city_data: Dictionary, category: int) -> Array:
	var clues_table: Dictionary = _dictionary(city_data, "clues")
	var value: Variant = clues_table.get(str(category), [])
	if typeof(value) != TYPE_ARRAY:
		return []
	return value as Array


func _suspect_field(suspect: Dictionary, field: int) -> int:
	if field == 0:
		return int(suspect.get("sex", 1))
	return _suspect_attribute(suspect, field - 1)


func _suspect_attribute(suspect: Dictionary, index: int) -> int:
	var attributes: Array = _array(suspect, "attributes")
	if index < 0 or index >= attributes.size():
		return 0
	return int(attributes[index])


func _rank_level_for(solved: int) -> int:
	if rank_levels.is_empty():
		return 1
	var index: int = clampi(solved, 0, rank_levels.size() - 1)
	return int(rank_levels[index])


func _movement_budget_for(solved: int) -> int:
	if movement_budget.is_empty():
		return MAX_MOVES_FALLBACK
	var index: int = clampi(solved, 0, movement_budget.size() - 1)
	return int(movement_budget[index])


## 0x126a8: avanca o bloco de horas; depois, se a pausa noturna esta ligada,
## cada passada fora de 7..21 acrescenta 9 horas e reavalia.
func _advance_hours(hours: int, overnight_skip: bool) -> void:
	if clock == null:
		return
	var remaining: int = maxi(hours, 0)
	while remaining > 0:
		clock.advance_minutes(ClockScript.MINUTES_PER_HOUR)
		remaining -= 1
	while overnight_skip and _needs_overnight_skip():
		clock.advance_minutes(9 * ClockScript.MINUTES_PER_HOUR)
	_check_timeout()


func _needs_overnight_skip() -> bool:
	var hour: int = clock.get_hour()
	if case_style == "1990":
		# 0x13B69/0x13B70: hora < 8 ou >= 23.
		return hour >= 23 or hour < 8
	return hour >= 22 or hour < 7


func _check_timeout() -> void:
	if outcome != Outcome.NONE and outcome != Outcome.TIMEOUT:
		return
	if clock.get_day_number() >= DEADLINE_DAY_NUMBER and clock.get_hour() >= DEADLINE_HOUR:
		outcome = Outcome.TIMEOUT
		finished = true
		solved_after = solved_cases_before
		rank_level_after = rank_level_before


func _find_city_index(stem: String) -> int:
	var wanted: String = stem.to_lower()
	for index: int in range(cities.size()):
		var value: Variant = cities[index]
		if typeof(value) != TYPE_DICTIONARY:
			continue
		if str((value as Dictionary).get("stem", "")).to_lower() == wanted:
			return index
	return -1


func _city_data(index: int) -> Dictionary:
	var stem: String = get_city_stem(index)
	if stem.is_empty():
		return {}
	var value: Variant = city_data_by_stem.get(stem, {})
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value as Dictionary


## Coordenadas de mapa ficam no bloco "city" do JSON gerado.
func _city_geo(index: int) -> Dictionary:
	return _dictionary(_city_data(index), "city")


func _copy_adjacency(source: Array) -> Array:
	var copy: Array = []
	for row_value: Variant in source:
		var row: Array = []
		if typeof(row_value) == TYPE_ARRAY:
			for neighbor: Variant in row_value as Array:
				row.append(int(neighbor))
		copy.append(row)
	return copy


## Estado completo para testes dourados e depuracao.
func snapshot() -> Dictionary:
	var clue_state: Array = []
	for clue: Dictionary in clues:
		clue_state.append({
			"category": int(clue.get("category", 0)),
			"location": str(clue.get("location", "")),
			"text": str(clue.get("text", "")),
		})
	return {
		"seed": seed,
		"case_number": case_number,
		"city": get_city_stem(),
		"city_description": city_description,
		"suspect_city": get_city_stem(suspect_city_index),
		"previous_city": get_city_stem(previous_suspect_city_index) if previous_suspect_city_index >= 0 else "",
		"suspect_index": suspect_index,
		"moves_used": moves_used,
		"move_budget": move_budget,
		"clock_minutes": clock.elapsed_minutes if clock != null else 0,
		"warrant_fields": Array(warrant_fields),
		"warrant_suspect": warrant_suspect_index,
		"warrant_result": warrant_result,
		"clues": clue_state,
		"hideout": hideout_location,
		"outcome": outcome,
		"solved_after": solved_after,
		"rank_level": rank_level_after,
		"promoted": promoted,
	}


## ---- saves (F8) ----------------------------------------------------------

## Estado completo e serializavel (JSON) do motor. Inclui o estado interno do
## RNG e o grafo de viagens para que a retomada nao dependa de repetir sorteios.
func to_save_dict() -> Dictionary:
	var clue_state: Array = []
	for clue_value: Variant in clues:
		if typeof(clue_value) != TYPE_DICTIONARY:
			continue
		var clue: Dictionary = clue_value as Dictionary
		clue_state.append({
			"index": int(clue.get("index", 0)),
			"category": int(clue.get("category", 0)),
			"location": str(clue.get("location", "")),
			"text": str(clue.get("text", "")),
			"role_index": int(clue.get("role_index", -1)),
		})
	var adjacency_state: Array = []
	for row_value: Variant in adjacency:
		if typeof(row_value) != TYPE_ARRAY:
			adjacency_state.append([])
			continue
		var row: Array = row_value as Array
		var row_copy: Array = []
		for value: Variant in row:
			row_copy.append(int(value))
		adjacency_state.append(row_copy)
	return {
		"seed": seed,
		"case_number": case_number,
		"detective_name": detective_name,
		"solved_cases_before": solved_cases_before,
		"city_index": city_index,
		"city_description": city_description,
		"suspect_city_index": suspect_city_index,
		"previous_suspect_city_index": previous_suspect_city_index,
		"suspect_index": suspect_index,
		"moves_used": moves_used,
		"move_budget": move_budget,
		"investigation_hours": investigation_hours,
		"hideout_location": hideout_location,
		"henchman_flag": henchman_flag,
		"warrant_fields": Array(warrant_fields),
		"warrant_suspect_index": warrant_suspect_index,
		"warrant_result": warrant_result,
		"warrant_names": Array(warrant_names),
		"clues": clue_state,
		"adjacency": adjacency_state,
		"outcome": outcome,
		"stolen_item_name": stolen_item_name,
		"solved_after": solved_after,
		"rank_level_after": rank_level_after,
		"rank_level_before": rank_level_before,
		"promoted": promoted,
		"finished": finished,
		"clock_minutes": clock.elapsed_minutes if clock != null else 0,
		"rng_state": rng.get_state() if rng != null else 0,
		"rng_mode": RngFactoryScript.mode_of(rng),
	}


## Restaura o motor sem repetir sorteios. Devolve false (sem alterar dados do
## jogo) quando o documento esta truncado, tem indices fora da faixa ou um
## estado de RNG invalido; o chamador decide pelo fallback.
func restore_from_save(
	data: Dictionary,
	p_cities: Array,
	p_city_data_by_stem: Dictionary,
	program: Dictionary
) -> bool:
	if data.is_empty() or p_cities.is_empty() or p_city_data_by_stem.is_empty():
		return false
	var saved_cities: Array = p_cities
	var saved_suspects: Array = _array(program, "suspects")
	if saved_suspects.is_empty():
		return false
	var saved_city_index: int = int(data.get("city_index", -1))
	var saved_suspect_city: int = int(data.get("suspect_city_index", -1))
	var saved_previous_city: int = int(data.get("previous_suspect_city_index", -1))
	var saved_suspect: int = int(data.get("suspect_index", -1))
	if saved_city_index < 0 or saved_city_index >= saved_cities.size():
		return false
	if saved_suspect_city < 0 or saved_suspect_city >= saved_cities.size():
		return false
	if saved_previous_city >= saved_cities.size():
		return false
	if saved_suspect < 0 or saved_suspect >= saved_suspects.size():
		return false
	var saved_clock: int = int(data.get("clock_minutes", -1))
	if saved_clock < 0:
		return false
	var saved_rng_state: int = int(data.get("rng_state", 0))
	var saved_rng_mode: String = RngFactoryScript.normalize_mode(
		data.get("rng_mode", RngFactoryScript.MODE_CLASSIC)
	)
	var is_1990: bool = str(program.get("case_style", "")) == "1990"
	var restored_rng: RngBaseScript
	if is_1990:
		restored_rng = Lcg32Script.new(0)
	else:
		restored_rng = RngFactoryScript.create(saved_rng_mode, 0)
	if not restored_rng.set_state(saved_rng_state):
		return false
	var saved_outcome: int = int(data.get("outcome", -1))
	if saved_outcome < Outcome.NONE or saved_outcome > Outcome.CARMEN:
		return false
	var saved_warrant_result: int = int(data.get("warrant_result", -1))
	if saved_warrant_result < WarrantResult.UNSET or saved_warrant_result > WarrantResult.MANY:
		return false
	var saved_fields_value: Variant = data.get("warrant_fields", null)
	if typeof(saved_fields_value) != TYPE_ARRAY:
		return false
	var saved_fields: Array = saved_fields_value as Array
	if saved_fields.size() != CaseTypesScript.WARRANT_FIELD_COUNT:
		return false
	var saved_adjacency_value: Variant = data.get("adjacency", null)
	if typeof(saved_adjacency_value) != TYPE_ARRAY:
		return false
	var saved_adjacency: Array = saved_adjacency_value as Array
	if saved_adjacency.size() != saved_cities.size():
		return false
	var saved_clues_value: Variant = data.get("clues", null)
	if typeof(saved_clues_value) != TYPE_ARRAY:
		return false

	cities = saved_cities
	city_data_by_stem = p_city_data_by_stem
	suspects = saved_suspects
	ranks = _array(program, "ranks")
	rank_levels = _array(program, "rank_levels")
	clue_tables = _dictionary(program, "clue_tables")
	warrant_labels = _array(program, "warrant_labels")
	warrant_options = _array(program, "warrant_options")
	movement_budget = _array(program, "movement_budget")
	rng_spans = _dictionary(program, "rng_spans")
	clue_style = str(program.get("clue_style", CLUE_STYLE_1986))
	case_style = str(program.get("case_style", "1986"))

	seed = int(data.get("seed", 0))
	case_number = maxi(int(data.get("case_number", 1)), 1)
	detective_name = str(data.get("detective_name", ""))
	solved_cases_before = maxi(int(data.get("solved_cases_before", 0)), 0)
	city_index = saved_city_index
	suspect_city_index = saved_suspect_city
	city_description = str(data.get("city_description", ""))
	previous_suspect_city_index = saved_previous_city
	suspect_index = saved_suspect
	moves_used = maxi(int(data.get("moves_used", 0)), 0)
	move_budget = maxi(int(data.get("move_budget", MAX_MOVES_FALLBACK)), 0)
	investigation_hours = clampi(
		int(data.get("investigation_hours", FIRST_INVESTIGATION_HOURS)),
		FIRST_INVESTIGATION_HOURS,
		MAX_INVESTIGATION_HOURS
	)
	hideout_location = clampi(int(data.get("hideout_location", 0)), 0, 3)
	henchman_flag = bool(data.get("henchman_flag", false))
	warrant_fields = PackedInt32Array()
	warrant_fields.resize(CaseTypesScript.WARRANT_FIELD_COUNT)
	for index: int in range(CaseTypesScript.WARRANT_FIELD_COUNT):
		warrant_fields[index] = int(saved_fields[index])
	warrant_suspect_index = int(data.get("warrant_suspect_index", -1))
	if warrant_suspect_index < -1 or warrant_suspect_index >= suspects.size():
		return false
	warrant_result = saved_warrant_result
	warrant_names = PackedStringArray()
	var saved_names: Array = _array(data, "warrant_names")
	for name_value: Variant in saved_names:
		warrant_names.append(str(name_value))

	adjacency = []
	for row_value: Variant in saved_adjacency:
		if typeof(row_value) != TYPE_ARRAY:
			return false
		var row: Array = row_value as Array
		var restored_row: Array = []
		for value: Variant in row:
			var neighbor: int = int(value)
			if neighbor < 0 or neighbor >= cities.size():
				return false
			restored_row.append(neighbor)
		adjacency.append(restored_row)

	clues = []
	var saved_clues: Array = saved_clues_value as Array
	for clue_value: Variant in saved_clues:
		if typeof(clue_value) != TYPE_DICTIONARY:
			return false
		var clue: Dictionary = clue_value as Dictionary
		clues.append({
			"index": int(clue.get("index", 0)),
			"category": int(clue.get("category", 0)),
			"location": str(clue.get("location", "")),
			"text": str(clue.get("text", "")),
			"role_index": int(clue.get("role_index", -1)),
		})

	outcome = saved_outcome
	stolen_item_name = str(data.get("stolen_item_name", ""))
	solved_after = maxi(int(data.get("solved_after", solved_cases_before)), 0)
	rank_level_after = maxi(int(data.get("rank_level_after", 1)), 1)
	rank_level_before = maxi(int(data.get("rank_level_before", rank_level_after)), 1)
	promoted = bool(data.get("promoted", false))
	finished = bool(data.get("finished", false))

	rng = restored_rng
	clock = ClockScript.new()
	clock.advance_minutes(saved_clock)

	case_file = CaseFileScript.new(case_number, seed, StringName(get_city_stem(city_index)))
	case_file.suspect_index = suspect_index
	var suspect: Dictionary = suspects[suspect_index] as Dictionary
	case_file.suspect_attributes[0] = int(suspect.get("sex", 1))
	var attributes: Array = _array(suspect, "attributes")
	for index: int in range(mini(attributes.size(), 5)):
		case_file.suspect_attributes[index + 1] = int(attributes[index])
	return true


func _rng_span(key: String, fallback: int) -> int:
	return maxi(int(rng_spans.get(key, fallback)), 1)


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
