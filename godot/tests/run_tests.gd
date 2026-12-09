extends SceneTree

## Headless test runner for the F3 scaffold.
##
## Usage (from the repository root):
##   godot --headless --path godot --script res://tests/run_tests.gd
##
## Exits with code 0 when every test passes and 1 otherwise.

const MAIN_SCENE: PackedScene = preload("res://src/app/main.tscn")
const RngScript = preload("res://src/core/deterministic_rng.gd")
const Lcg32Script = preload("res://src/core/lcg32_1990.gd")
const Lcg32_1992Script = preload("res://src/core/lcg32_1992.gd")
const CaseEngine1992Script = preload("res://src/core/case_engine_1992.gd")
const TravelGraphScript = preload("res://src/core/travel_graph.gd")
const MapLabelLayout1990Script = preload("res://src/core/map_label_layout_1990.gd")
const AltRngScript = preload("res://src/core/alternate_rng.gd")
const RngBaseScript = preload("res://src/core/rng_base.gd")
const RngFactoryScript = preload("res://src/core/rng_factory.gd")
const GameScreenScript = preload("res://src/app/game_screen.gd")
const ClockScript = preload("res://src/core/game_clock.gd")
const CaseTypesScript = preload("res://src/core/case_types.gd")
const CaseFileScript = preload("res://src/core/case_file.gd")
const ScreenScalerScript = preload("res://src/app/screen_scaler.gd")
const ResourcePackScript = preload("res://src/assets/resource_pack.gd")
const ResourcePack1990Script = preload("res://src/assets/resource_pack_1990.gd")
const GameScreen1990Script = preload("res://src/app/game_screen_1990.gd")
const FontScript = preload("res://src/core/bitmap_font.gd")
const Font1990Script = preload("res://src/core/bitmap_font_1990.gd")
const FlowScript = preload("res://src/core/game_flow.gd")
const EngineScript = preload("res://src/core/case_engine.gd")
const PcSpeakerScript = preload("res://src/core/pc_speaker.gd")
const SoundBoardScript = preload("res://src/app/sound_board.gd")
const AudioPack1990Script = preload("res://src/core/audio_pack_1990.gd")
const AudioPack1992Script = preload("res://src/core/audio_pack_1992.gd")
const SaveStoreScript = preload("res://src/core/save_store.gd")
const AppPathsScript = preload("res://src/app/app_paths.gd")
const AppControllerScript = preload("res://src/app/app_controller.gd")
const DosFontScript = preload("res://src/app/dos_font.gd")
const BootMenuScript = preload("res://src/app/boot_menu.gd")
const BOOT_MENU_SCENE: PackedScene = preload("res://src/app/boot_menu.tscn")
const MAIN_1990_SCENE: PackedScene = preload("res://src/app/main_1990.tscn")

## Adjacencia do grafo 1990 extraida dos dois dumps do DOSBox (run1/run2 em
## build/1990/ui/dbg). A lista de cidades e' a ordem alfabetica do pack
## (Athens..Tokyo, indices 0..29). O estado inicial do RNG e' 0x0EDAC6/0x0EE26E
## e o estado final e' 0x565BB9B3/0x47B0DEDC; ver README 1990 §5.12.
const GRAPH_1990_A: Array = [
	[28, 29, 20, 25],
	[8, 25, 9, 4],
	[25, 6, 3, 11],
	[21, 27, 2],
	[16, 5, 19, 1],
	[6, 4, 14, 29],
	[5, 2, 18],
	[29, 8, 11, 22],
	[1, 7, 12],
	[17, 18, 1, 27],
	[11, 28, 13],
	[10, 19, 7, 2],
	[13, 14, 8, 20],
	[12, 16, 10],
	[15, 12, 5],
	[14, 24, 25],
	[4, 13, 21],
	[9, 20, 22],
	[26, 9, 6],
	[20, 11, 4, 24],
	[19, 17, 0, 12],
	[3, 22, 16],
	[23, 21, 17, 7],
	[22, 26, 24],
	[27, 15, 23, 19],
	[2, 1, 15, 0],
	[18, 23, 28],
	[24, 3, 29, 9],
	[0, 10, 26],
	[7, 0, 27, 5],
]
const GRAPH_1990_B: Array = [
	[12, 9, 2, 26],
	[7, 10, 6, 16],
	[3, 11, 0, 20],
	[2, 4, 5],
	[21, 3, 7, 27],
	[29, 24, 3, 15],
	[8, 12, 1],
	[1, 13, 4],
	[6, 14, 11, 21],
	[10, 0, 14],
	[9, 1, 22, 19],
	[13, 2, 8],
	[0, 6, 18],
	[11, 7, 15, 18],
	[24, 8, 9],
	[25, 23, 13, 5],
	[17, 20, 24, 1],
	[16, 18, 21],
	[19, 17, 12, 13],
	[18, 29, 27, 10],
	[28, 16, 23, 2],
	[4, 22, 17, 8],
	[23, 21, 10],
	[22, 15, 20],
	[14, 5, 16],
	[15, 26],
	[27, 25, 0],
	[26, 28, 19, 4],
	[20, 27],
	[5, 19],
]
## Terceiro dump (`build/1990/ui/dbg/run3`, estado inicial 0x0EF028, final
## 0x8266C031). A simulacao sem `FUN_0000_F31E` reproduz a adjacencia exata,
## ou seja, F31E nao rejeitou nenhuma aresta nesse seed (README 1990 §5.12).
const GRAPH_1990_C: Array = [
	[17, 24, 8],
	[29, 26, 10],
	[14, 25, 27],
	[15, 18, 29, 20],
	[5, 19, 25],
	[4, 20, 13],
	[13, 7, 15],
	[24, 6, 11],
	[9, 27, 0],
	[8, 29, 12, 13],
	[11, 22, 1],
	[10, 12, 7],
	[25, 11, 9, 21],
	[6, 14, 5, 9],
	[2, 13, 16, 22],
	[3, 28, 6],
	[26, 17, 14],
	[0, 16, 18],
	[19, 3, 17],
	[18, 4, 22],
	[21, 5, 24, 3],
	[20, 23, 26, 12],
	[23, 10, 19, 14],
	[22, 21, 28],
	[7, 0, 20],
	[12, 2, 4],
	[16, 1, 21],
	[28, 8, 2],
	[27, 15, 23],
	[1, 9, 3],
]

var _passed: int = 0
var _failed: int = 0
var _f6_pack: ResourcePackScript = null
var _f6_city_map: Dictionary = {}
var _f6_pack_checked: bool = false


func _initialize() -> void:
	# Deferred so the scene tree is fully active and _ready() has run before
	# the scene smoke test adds the main scene to the root.
	_run_tests.call_deferred()


func _run_tests() -> void:
	_prepare_save_environment()
	print("== F3 core/app tests ==")
	_test_rng_determinism()
	_test_rng_1990_dump_vectors()
	_test_1992_core()
	_test_game_clock()
	_test_case_types()
	_test_screen_scaler()
	_test_scene_smoke()
	_test_app_paths()
	_test_app_controller_hotkeys()
	_test_boot_menu()
	_test_boot_scene()
	_test_no_gameplay_hud()
	_test_resource_pack()
	_test_resource_pack_1990()
	_test_ui_1990()
	_test_f5_program_and_font()
	_test_f5_flow_determinism()
	_test_f5_scene_keyboard_and_touch()
	_test_f15_mouse_and_touch_pointer()
	_test_f23_title_original_keys()
	_test_f16_opaque_panels()
	_test_f24_travel_layout()
	_test_f25_investigate_layout()
	_test_f26_warrant_layout()
	_test_f27_warrant_message()
	_test_f28_outcome_layout()
	_test_f29_next_case_layout()
	_test_f32_promotion_transcript()
	_test_f30_roster_page()
	_test_f7_hall_of_fame()
	_test_f30b_roster_screen()
	_test_f9_ctrl_d_menu()
	_test_f33_signon_refusals()
	_test_f6_case_engine()
	_test_f6_flow_case_loop()
	_test_f11_golden_vectors()
	_test_f6_scene_city_input()
	_test_f21_investigate_message()
	_test_f25c_investigate_testimony()
	_test_f7_pc_speaker()
	_test_f7_sound_board()
	_test_f12_sound_groups()
	_test_f12_investigation_sound()
	_test_f13a_audio_1990()
	_test_f13b_audio_1992()
	_test_f8_save_store()
	_test_f8_case_resume()
	_test_f8_flow_persistence()
	_test_f14_randomization()
	print("")
	print("RESULT: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


## JSON decodifica números como float; compara matrizes por valor inteiro.
func _int_rows(value: Array) -> Array:
	var rows: Array = []
	for row_value: Variant in value:
		if typeof(row_value) != TYPE_ARRAY:
			return []
		var row: Array = []
		for cell: Variant in row_value as Array:
			row.append(int(cell))
		rows.append(row)
	return rows


func _check(condition: bool, message: String) -> void:
	if condition:
		_passed += 1
		print("  PASS  %s" % message)
	else:
		_failed += 1
		print("  FAIL  %s" % message)


func _section(name: String) -> void:
	print("")
	print("[%s]" % name)


## Vetores do LCG32 e do grafo 1990 extraidos de dois dumps do DOSBox.
func _test_rng_1990_dump_vectors() -> void:
	_section("rng_1990")
	var cities: Array = []
	if ResourcePack1990Script.pack_exists(ResourcePack1990Script.DEFAULT_PACK_PATH):
		var pack: ResourcePack1990Script = ResourcePack1990Script.new()
		if pack.load_pack(ResourcePack1990Script.DEFAULT_PACK_PATH):
			cities = pack.get_cities()
	if cities.size() != 30:
		print("  SKIP  generated 1990 pack not present; F31E layout checks skipped")

	var first: Lcg32Script = Lcg32Script.new(0x0EDAC6)
	var first_graph: Array = TravelGraphScript.build_1990(first, 30, cities)
	_check(
		first.get_state() == 0x565BB9B3,
		"1990 LCG32 state after graph dump A"
	)
	_check(first_graph == GRAPH_1990_A, "1990 graph matches DOSBox dump A")

	var second: Lcg32Script = Lcg32Script.new(0x0EE26E)
	var second_graph: Array = TravelGraphScript.build_1990(second, 30, cities)
	_check(
		second.get_state() == 0x47B0DEDC,
		"1990 LCG32 state after graph dump B"
	)
	_check(second_graph == GRAPH_1990_B, "1990 graph matches DOSBox dump B")

	var third: Lcg32Script = Lcg32Script.new(0x0EF028)
	var third_graph: Array = TravelGraphScript.build_1990(third, 30, cities)
	_check(
		third.get_state() == 0x8266C031,
		"1990 LCG32 state after graph dump C"
	)
	_check(third_graph == GRAPH_1990_C, "1990 graph matches DOSBox dump C")

	# `FUN_0000_F31E`: os três dumps são aceitos e o layout reproduz os
	# retângulos; a fixture densa de Atenas é rejeitada.
	if cities.size() == 30:
		var layout: MapLabelLayout1990Script = MapLabelLayout1990Script.new()
		_check(layout.configure(cities), "F31E configures the 30 city labels")
		_check(
			layout.fits(24, [27, 15, 23, 19]),
			"F31E accepts Rio + Singapore/Moroni/Reykjavik/Oslo"
		)
		_check(
			layout.fits(18, [19, 17, 12, 13]),
			"F31E accepts New York + Oslo/New Delhi/London/Mexico City"
		)
		_check(
			layout.fits(22, [23, 10, 19, 14]),
			"F31E accepts Port Moresby + Reykjavik/Kigali/Oslo/Montreal"
		)
		_check(
			not layout.fits(0, [4, 12, 25, 26]),
			"F31E rejects dense Athens + Budapest/London/Rome/San Marino"
		)

	# Vetor do inicio do caso (dump B): o estado depois do grafo e' 0x47B0DEDC
	# e os proximos draws sao cidade (20 = Paris) e tesouro (2).
	second.set_state(0x47B0DEDC)
	_check(second.next_int(0, 29) == 20, "1990 case city draw is 20 (Paris)")
	_check(
		second.next_int(0, 2) == 2,
		"1990 case treasure draw is 2 (third Paris item)"
	)
	_check(second.get_state() == 0x1A78C436, "1990 case state after city+treasure")


## Fatia 1 do 1992: LCG32, startup, seletor sem repetição e draws de caso que
## não dependem de `OFNI`, do grafo ou do mandado combinado.
func _test_1992_core() -> void:
	_section("1992_core")
	var vectors: Array = [
		[
			0x00000000,
			[0x00269EC3, 0x1E278E7A, 0xD2F65B55, 0x098520C4, 0xA2974C77],
			[2, 3, 2, 1, 3],
			[3, 4, 1, 2, 3],
			[0, 5, 8, 5, 13],
			[38, 24, 6, 7, 43],
		],
		[
			0x12345678,
			[0xB3E97B5B, 0x5B3F58B2, 0xCC0DDCAD, 0xE0A1FCBC, 0x5B96988F],
			[1, 3, 1, 1, 2],
			[2, 4, 2, 0, 1],
			[1, 8, 6, 11, 0],
			[22, 4, 37, 40, 1],
		],
		[
			0xDEADBEEF,
			[0xC7A1DDF6, 0x42185CE1, 0xC92C4C20, 0x4D3A3A63, 0x3F233B9A],
			[1, 0, 0, 2, 3],
			[0, 0, 0, 0, 3],
			[14, 10, 10, 10, 13],
			[30, 0, 20, 15, 8],
		],
	]
	for row: Array in vectors:
		var seed: int = int(row[0])
		var expected_states: Array = row[1]
		var state_rng: Lcg32_1992Script = Lcg32_1992Script.new(seed)
		for step: int in range(expected_states.size()):
			state_rng.next_u16()
			_check(
				state_rng.get_state() == int(expected_states[step]),
				"1992 LCG32 state seed %X step %d" % [seed, step + 1]
			)
		var max_values: Array = [3, 4, 18, 44]
		for column: int in range(max_values.size()):
			var column_rng: Lcg32_1992Script = Lcg32_1992Script.new(seed)
			var expected: Array = row[column + 2]
			for step: int in range(expected.size()):
				_check(
					column_rng.next_int(0, int(max_values[column])) == int(expected[step]),
					"1992 rand(%d) seed %X step %d" % [max_values[column], seed, step + 1]
				)

	var engine: CaseEngine1992Script = CaseEngine1992Script.new()
	_check(
		not engine.configure(_pack_1992_locations(44), _pack_1992_villains()),
		"1992 core rejeita pack sem 45 locais"
	)
	_check(
		not engine.configure(_pack_1992_locations(45), _pack_1992_villains(19)),
		"1992 core rejeita pack sem 20 viloes"
	)
	_check(
		engine.configure(_pack_1992_locations(45), _pack_1992_villains()),
		"1992 core aceita 45 locais e 20 viloes"
	)
	_check(engine.start_session(0), "1992 core inicia sessao com semente injetada")
	_check(
		engine.start_hour_offset == 9 and engine.start_weekday_offset == 4,
		"1992 startup: 0x2100 = 9 e 0x20FE = 4"
	)
	var high_rng: Lcg32_1992Script = Lcg32_1992Script.new(0)
	_check(high_rng.next_u16() == 0x0026, "1992 next_u16 devolve o high16")
	_check(high_rng.get_state() == 0x00269EC3, "1992 next_u16 avanca o estado")
	var invalid_rng: Lcg32_1992Script = Lcg32_1992Script.new(0)
	_check(
		not invalid_rng.set_state(-1) and not invalid_rng.set_state(0x100000000),
		"1992 set_state recusa fora de 32 bits"
	)

	_check(engine.draw_case_parameter() == 0, "1992 caso: primeiro parametro e 0")
	_check(engine.draw_case_parameter() == 1, "1992 caso: segundo parametro e 1")
	_check(engine.draw_case_parameter() == 2, "1992 caso: terceiro parametro e 2")
	_check(
		engine.select_without_repeat(0, 3, 4) == 1,
		"1992 a53c reinicia o slot quando os 3 bits acabam"
	)

	var sequence: CaseEngine1992Script = _engine_1992(0)
	_check(sequence.draw_initial_country() == 7, "1992 primeiro pais (descartado) e 7")
	_check(sequence.country_id == 1700, "1992 primeiro pais expoe o id 1700")
	var date: Dictionary = sequence.draw_date()
	_check(
		int(date.get("draw", -1)) == 1
			and int(date.get("field_2104", -1)) == 17
			and int(date.get("field_2102", -1)) == 3
			and int(date.get("field_2106", -1)) == 152,
		"1992 data do caso: campos 0x2104/0x2102/0x2106 = 17/3/152"
	)
	_check(sequence.draw_initial_country() == 44, "1992 segundo pais (vale) e 44")
	_check(sequence.country_id == 5400, "1992 segundo pais expoe o id 5400")
	_check(sequence.draw_treasure() == 1, "1992 tesouro depois do segundo pais e 1")
	_check(sequence.draw_suspect() == 6, "1992 suspeito depois do tesouro e o indice 6")
	_check(sequence.suspect_ds_index == 7, "1992 suspeito grava 0x20FC = 7")

	var carmen_engine: CaseEngine1992Script = _engine_1992(0xDEADBEEF)
	var carmen_state: int = carmen_engine.get_rng_state()
	_check(
		carmen_engine.draw_suspect(6, 0x100, 0x264) == 0,
		"1992 dificuldade 6 sorteia 0..19 e Carmen pode sair"
	)
	_check(carmen_engine.get_rng_state() != carmen_state, "1992 Carmen sorteada consome draw")
	_check(carmen_engine.suspect_ds_index == 1, "1992 Carmen grava 0x20FC = 1")

	var forced_engine: CaseEngine1992Script = _engine_1992(0xDEADBEEF)
	var forced_state: int = forced_engine.get_rng_state()
	_check(
		forced_engine.draw_suspect(6, 0x300, 0x264) == 0,
		"1992 dificuldade 6 e 0x33EF >= 0x0264 forca Carmen"
	)
	_check(forced_engine.get_rng_state() == forced_state, "1992 Carmen forcada nao consome draw")
	_check(forced_engine.suspect_ds_index == 1, "1992 Carmen forcada grava 0x20FC = 1")

	var no_limit_engine: CaseEngine1992Script = _engine_1992(0)
	_check(
		no_limit_engine.draw_suspect(6, 0x100) == -1,
		"1992 sem o valor de DS:0x0264 nao decide Carmen"
	)

	var flags_engine: CaseEngine1992Script = _engine_1992(0xDEADBEEF)
	_check(
		flags_engine.draw_suspect(6, 0x300, 0x264) == 0,
		"1992 flags: Carmen forcada marca o indice 0"
	)
	var seen: Dictionary = {}
	for _index: int in range(19):
		var drawn: int = flags_engine.draw_suspect()
		seen[drawn] = true
	_check(
		seen.size() == 19 and not seen.has(0),
		"1992 flags: 19 suspeitos 1..19 nao se repetem"
	)
	var after_reset: int = flags_engine.draw_suspect()
	_check(
		after_reset >= 1 and after_reset <= 19,
		"1992 flags: o reset dos 20 permite um novo suspeito"
	)

	var number_engine: CaseEngine1992Script = _engine_1992(0)
	_check(
		number_engine.draw_case_number_letter() == "T",
		"1992 numero do caso: letra T com a semente 0"
	)

	var bonus_engine: CaseEngine1992Script = _engine_1992(0)
	_check(bonus_engine.draw_bonus() == 1, "1992 bonus 0x20F6 e 1 com dificuldade 0")

	var injected_engine: CaseEngine1992Script = _engine_1992(0)
	_check(injected_engine.set_rng_state(0x1E278E7A), "1992 aceita estado intermediario")
	_check(
		injected_engine.draw_initial_country() == 7,
		"1992 estado intermediario reproduz o pais seguinte"
	)


func _engine_1992(seed_value: int) -> CaseEngine1992Script:
	var engine: CaseEngine1992Script = CaseEngine1992Script.new()
	assert(engine.configure(_pack_1992_locations(45), _pack_1992_villains()))
	assert(engine.start_session(seed_value))
	return engine


func _pack_1992_locations(count: int) -> Array:
	var result: Array = []
	for index: int in range(count):
		result.append({
			"country_id": 1000 + index * 100,
			"treasures": ["A", "B", "C", "D", "E", "F"],
		})
	return result


func _pack_1992_villains(count: int = 20) -> Array:
	var result: Array = []
	for index: int in range(count):
		result.append({
			"id": 9020 + index,
			"traits": [1, 2, 3, 4, 1, 2],
		})
	return result


func _test_rng_determinism() -> void:
	_section("rng")

	# LCG16 do original: state = ror16((state + 0x9248) & 0xFFFF, 3).
	var expected: Array[int] = [3729, 13339, 30924, 33122, 17013, 47767, 59803, 28540]
	var rng_a: RngScript = RngScript.new(123456)
	var rng_b: RngScript = RngScript.new(123456)
	var seq_a: Array[int] = []
	var seq_b: Array[int] = []
	var in_range: bool = true
	for _index: int in range(8):
		var value_a: int = rng_a.next_u16()
		var value_b: int = rng_b.next_u16()
		seq_a.append(value_a)
		seq_b.append(value_b)
		if value_a < 0 or value_a > 0xFFFF:
			in_range = false
	_check(seq_a == seq_b, "same seed yields the same 8-value LCG sequence")
	_check(seq_a == expected, "LCG sequence matches the golden vector for seed 123456")
	_check(in_range, "next_u16 stays inside the unsigned 16-bit range")

	var rng_other: RngScript = RngScript.new(123457)
	_check(rng_other.next_u16() != seq_a[0], "different seeds diverge")

	rng_a.set_seed(123456)
	_check(rng_a.next_u16() == seq_a[0], "set_seed replays the sequence")

	var rng_ints_a: RngScript = RngScript.new(4242)
	var rng_ints_b: RngScript = RngScript.new(4242)
	var ints_a: Array[int] = []
	var ints_b: Array[int] = []
	var ints_in_range: bool = true
	for _iteration: int in range(1000):
		var value_a: int = rng_ints_a.next_int(3, 7)
		var value_b: int = rng_ints_b.next_int(3, 7)
		ints_a.append(value_a)
		ints_b.append(value_b)
		if value_a < 3 or value_a > 7:
			ints_in_range = false
	_check(ints_a == ints_b, "next_int is deterministic for the same seed")
	_check(ints_in_range, "next_int respects the inclusive bounds")

	# Estado 0 é válido no original: o primeiro passo soma 0x9248.
	var zero_a: RngScript = RngScript.new(0)
	var zero_seq: Array[int] = []
	for _iteration: int in range(4):
		zero_seq.append(zero_a.next_u16())
	_check(zero_seq == [4681, 13458, 22747, 32100], "seed 0 runs the LCG from state 0")
	_check(zero_a.set_state(0) and zero_a.next_u16() == 4681, "set_state(0) is valid and restarts")

	var rng_state: RngScript = RngScript.new(99)
	_check(rng_state.set_state(39735), "set_state accepts a 16-bit state")
	_check(rng_state.get_state() == 39735, "get_state returns the restored state")
	_check(not rng_state.set_state(-1), "set_state rejects negative values")
	_check(not rng_state.set_state(0x10000), "set_state rejects values above 16 bits")
	rng_state.set_seed(0x1E240)
	_check(rng_state.get_initial_seed() == 0xE240, "set_seed keeps only the low 16 bits")


func _test_game_clock() -> void:
	_section("game_clock")

	var clock: ClockScript = ClockScript.new(30)
	_check(clock.turn_index == 0 and clock.elapsed_minutes == 0, "clock starts at zero")
	_check(clock.get_day_number() == 1 and clock.get_hour() == 0, "day 1 starts at 00:00")

	clock.advance_turn(4)
	_check(clock.turn_index == 4, "advance_turn updates the turn index")
	_check(clock.elapsed_minutes == 120, "advance_turn uses minutes_per_turn")
	_check(clock.get_hour() == 2 and clock.get_minute() == 0, "clock reports 02:00")

	clock.advance_minutes(ClockScript.MINUTES_PER_DAY - 120)
	_check(clock.get_day_number() == 2, "clock rolls to the next day")
	_check(clock.get_hour() == 0 and clock.get_minute() == 0, "clock reports 00:00 on day 2")

	clock.reset()
	_check(clock.turn_index == 0 and clock.elapsed_minutes == 0, "reset returns to zero")

	var untouched: ClockScript = ClockScript.new()
	var snapshot: int = untouched.elapsed_minutes
	_check(untouched.elapsed_minutes == snapshot and snapshot == 0, "clock never advances on its own")


func _test_case_types() -> void:
	_section("case_types")

	_check(CaseTypesScript.SUSPECT_COUNT == 10, "suspect roster size matches the 1986 reference")
	_check(CaseTypesScript.ATTRIBUTE_COUNT == 6, "six suspect attributes")
	_check(CaseTypesScript.WARRANT_FIELD_COUNT == 5, "five warrant fields")
	_check(CaseTypesScript.CITY_COUNT == 30, "thirty cities")

	var case_file: CaseFileScript = CaseFileScript.new(7, 42, &"city_x")
	_check(case_file.case_id == 7 and case_file.case_seed == 42, "case identifiers are stored")
	_check(case_file.city_id == &"city_x", "city id is stored as StringName")
	_check(case_file.suspect_attributes.size() == 6, "suspect record has six slots")
	_check(case_file.warrant_fields.size() == 5, "warrant has five slots")
	_check(case_file.is_structurally_valid(), "fresh case file is structurally valid")
	_check(
		case_file.status == CaseTypesScript.CaseStatus.UNSOLVED,
		"fresh case starts unsolved"
	)

	case_file.suspect_index = CaseTypesScript.SUSPECT_COUNT
	_check(not case_file.is_structurally_valid(), "out-of-range suspect index is rejected")
	case_file.suspect_index = 0
	case_file.status = CaseTypesScript.CaseStatus.SOLVED
	_check(case_file.status == CaseTypesScript.CaseStatus.SOLVED, "status field is typed and mutable")


func _test_screen_scaler() -> void:
	_section("screen_scaler")

	_check(ScreenScalerScript.integer_scale(Vector2i(1152, 648)) == 3, "1152x648 uses 3x")
	_check(ScreenScalerScript.integer_scale(Vector2i(1280, 800)) == 4, "1280x800 uses 4x")
	_check(ScreenScalerScript.integer_scale(Vector2i(1920, 1080)) == 5, "1920x1080 uses 5x")
	_check(ScreenScalerScript.integer_scale(Vector2i(640, 400)) == 2, "640x400 uses 2x")
	_check(
		ScreenScalerScript.integer_scale(Vector2i(390, 844)) == 1,
		"phone portrait stays at 1x"
	)
	_check(ScreenScalerScript.integer_scale(Vector2i(319, 199)) == 1, "tiny windows clamp to 1x")
	_check(ScreenScalerScript.integer_scale(Vector2i(0, 0)) == 1, "empty viewport clamps to 1x")

	_check(
		ScreenScalerScript.fit_rect(Vector2i(1152, 648))
		== Rect2(Vector2(96.0, 24.0), Vector2(960.0, 600.0)),
		"desktop fit rect is centered and integer scaled"
	)
	_check(
		ScreenScalerScript.fit_rect(Vector2i(390, 844))
		== Rect2(Vector2(35.0, 322.0), Vector2(320.0, 200.0)),
		"phone portrait fit rect keeps 320x200 centered"
	)
	_check(
		ScreenScalerScript.fit_rect(Vector2i(844, 390))
		== Rect2(Vector2(262.0, 95.0), Vector2(320.0, 200.0)),
		"phone landscape fit rect keeps 320x200 centered"
	)


func _test_scene_smoke() -> void:
	_section("scene_smoke")

	var main: Node = MAIN_SCENE.instantiate()
	_check(main != null, "main scene instantiates")
	if main == null:
		return
	root.add_child(main)

	var viewport: SubViewport = main.get_node_or_null("GameViewport") as SubViewport
	var screen_texture: TextureRect = main.get_node_or_null("ScreenTexture") as TextureRect
	_check(viewport != null, "SubViewport exists")
	_check(screen_texture != null, "TextureRect exists")
	if viewport == null or screen_texture == null:
		root.remove_child(main)
		main.free()
		return

	_check(viewport.size == Vector2i(320, 200), "SubViewport renders at 320x200")
	_check(
		viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS,
		"SubViewport keeps its texture updated"
	)
	_check(
		screen_texture.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST,
		"TextureRect uses nearest filtering"
	)
	_check(screen_texture.texture != null, "TextureRect is fed by the SubViewport texture")
	_check(screen_texture.texture == viewport.get_texture(), "TextureRect uses the viewport texture")

	var placeholder: Control = viewport.get_node_or_null("PlaceholderScreen") as Control
	_check(placeholder != null, "placeholder screen exists inside the SubViewport")
	if placeholder != null:
		_check(int(placeholder.get("press_count")) == 0, "placeholder starts with no input")
		main.call("handle_placeholder_action", &"test")
		_check(
			int(placeholder.get("press_count")) == 1,
			"shared action entry point reaches placeholder"
		)

		var key_event: InputEventKey = InputEventKey.new()
		key_event.pressed = true
		key_event.keycode = KEY_A
		main.call("_input", key_event)
		_check(
			int(placeholder.get("press_count")) == 2,
			"keyboard input reaches the placeholder"
		)

		var screen_rect: Rect2 = screen_texture.get_global_rect()
		var touch_event: InputEventScreenTouch = InputEventScreenTouch.new()
		touch_event.pressed = true
		touch_event.position = screen_rect.get_center()
		main.call("_input", touch_event)
		_check(
			int(placeholder.get("press_count")) == 3,
			"touch inside the 320x200 screen reaches the placeholder"
		)

	_check(
		is_equal_approx(screen_texture.size.x / screen_texture.size.y, 1.6),
		"displayed area keeps the 16:10 aspect ratio"
	)
	_check(
		is_equal_approx(fmod(screen_texture.size.x, 320.0), 0.0)
		and is_equal_approx(fmod(screen_texture.size.y, 200.0), 0.0),
		"displayed area is scaled by a whole number"
	)

	# Mobile-viewport smoke: drive the real scene through a phone-sized frame.
	main.call("apply_layout_for", Vector2i(390, 844))
	_check(
		screen_texture.size == Vector2(320.0, 200.0),
		"placeholder stays 320x200 on a 390x844 phone viewport"
	)
	_check(
		screen_texture.position == Vector2(35.0, 322.0),
		"placeholder is centered on a 390x844 phone viewport"
	)

	root.remove_child(main)
	main.free()


func _test_resource_pack() -> void:
	_section("resource_pack")

	var pack_path: String = ResourcePackScript.DEFAULT_PACK_PATH
	if not ResourcePackScript.pack_exists(pack_path):
		print("  SKIP  generated pack not present (%s)" % pack_path)
		return

	var pack: ResourcePackScript = ResourcePackScript.new()
	var loaded: bool = pack.load_pack(pack_path)
	_check(loaded, "generated manifest validates format, sizes and SHA-256")
	if not loaded:
		for message: String in pack.errors:
			print("      error: %s" % message)
		return
	_check(pack.errors.is_empty(), "pack reports no validation errors")

	var counts: Dictionary = pack.get_counts()
	var cities: Array = pack.get_cities()
	var images: Array = pack.get_resources()
	_check(cities.size() > 0, "city index is not empty")
	_check(images.size() > 0, "CARMEN.DAT image index is not empty")
	_check(cities.size() == int(counts.get("cities", -1)), "city count matches manifest")
	_check(images.size() == int(counts.get("dat_images", -1)), "DAT image count matches manifest")
	_check(pack.count_outputs() == int(counts.get("outputs", -1)), "output count matches manifest")

	var loaded_images: Dictionary = pack.load_all_textures()
	_check(int(loaded_images.get("failed", -1)) == 0, "every generated image loads as a texture")
	_check(int(loaded_images.get("cities", -1)) == cities.size(), "all city textures load")
	_check(int(loaded_images.get("resources", -1)) == images.size(), "all DAT textures load")

	if not cities.is_empty():
		var first_city_value: Variant = cities[0]
		if typeof(first_city_value) == TYPE_DICTIONARY:
			var first_city: Dictionary = first_city_value as Dictionary
			var stem: String = str(first_city.get("stem", ""))
			var city_data: Dictionary = pack.load_city_data(stem)
			_check(not city_data.is_empty(), "city data JSON loads")
			if not city_data.is_empty():
				_check(
					typeof(city_data.get("clues")) == TYPE_DICTIONARY,
					"city data carries clue templates"
				)
			_check(pack.load_city_texture(stem) != null, "sample city texture loads by stem")

	if not images.is_empty():
		var first_image_value: Variant = images[0]
		if typeof(first_image_value) == TYPE_DICTIONARY:
			var first_image: Dictionary = first_image_value as Dictionary
			var resource_id: int = int(first_image.get("id", -1))
			_check(
				pack.load_resource_texture(resource_id) != null,
				"sample DAT texture loads by id"
			)
		if int(counts.get("dat_aliases", 0)) > 0:
			_check(not pack.get_aliases().is_empty(), "alias index is populated")


func _test_resource_pack_1990() -> void:
	_section("resource_pack_1990")

	var pack_path: String = ResourcePack1990Script.DEFAULT_PACK_PATH
	if not ResourcePack1990Script.pack_exists(pack_path):
		print("  SKIP  generated 1990 pack not present (%s)" % pack_path)
		return

	var pack: ResourcePack1990Script = ResourcePack1990Script.new()
	var loaded: bool = pack.load_pack(pack_path)
	_check(loaded, "1990 manifest validates format, sizes and SHA-256")
	if not loaded:
		for message: String in pack.errors:
			print("      error: %s" % message)
		return
	_check(pack.errors.is_empty(), "1990 pack reports no validation errors")

	var counts: Dictionary = pack.get_counts()
	_check(int(counts.get("cities", -1)) == 30, "1990 city count is 30")
	_check(int(counts.get("screens", -1)) == 21, "1990 screen count is 21")
	_check(int(counts.get("palettes", -1)) == 30, "1990 palette count is 30")
	_check(int(counts.get("resources", -1)) == 135, "1990 UI resource count is 135")
	_check(pack.get_cities().size() == 30, "1990 city index is not empty")
	_check(pack.get_screens().size() == 21, "1990 screen index is not empty")
	_check(pack.get_resources().size() == 135, "1990 UI resource index is not empty")
	_check(int(counts.get("locations", -1)) == 12, "1990 location count is 12")
	_check(pack.get_locations().size() == 12, "1990 location index is not empty")
	_check(pack.find_location(1) == "Bank", "1990 location 1 is Bank")
	_check(
		pack.find_location(12) == "Foreign Ministry",
		"1990 location 12 is Foreign Ministry"
	)
	_check(int(counts.get("fonts", -1)) == 3, "1990 font count is 3")
	_check(pack.get_fonts().size() == 3, "1990 font index is not empty")
	var body_data: Dictionary = pack.find_font("body")
	_check(not body_data.is_empty(), "1990 body font is present")
	if not body_data.is_empty():
		var body_font: Font1990Script = Font1990Script.new()
		body_font.load_font(body_data)
		_check(body_font.baseline == 7, "1990 body font baseline is 7")
		_check(body_font.advance_of_char("A") == 7, "1990 body A step is 7")
		_check(body_font.measure_line("San Marino") == 65, "1990 body San Marino is 65 px")
		_check(body_font.get_line_height() == 10, "1990 body line height is 10")
		_check(
			body_font.wrap_text("Postage stamps and tourism", 120).size() >= 2,
			"1990 body wraps at the panel width"
		)

	_check(int(counts.get("strings", -1)) == 37, "1990 UI string count is 37")
	_check(
		pack.find_string("intro_caper")
			== "Carmen's gang has pulled another caper!"
			and pack.find_string("intro_crack")
			== "and it's up to you to crack the case...",
		"1990 pack carries the ACME poster lines"
	)
	_check(pack.has_strings(), "1990 UI strings are indexed")
	_check(
		pack.find_string("sign_on_prompt")
			== "Detective at keyboard, please identify yourself:",
		"1990 sign-on prompt comes from the EXE strings"
	)
	_check(
		pack.find_string("sign_on_no_record")
			== "There is no record of your name on Interpol files.",
		"1990 no-record message comes from the EXE strings"
	)
	_check(
		pack.find_string("footer_continue_line2") == "button to continue.",
		"1990 continue footer comes from the EXE strings"
	)
	_check(
		pack.find_string("roster_title") == "Acme Detective Roster"
			and pack.find_string("roster_name") == "Name"
			and pack.find_string("roster_rank") == "Rank"
			and pack.find_string("roster_cases") == "Cases",
		"1990 roster title and columns come from the EXE strings"
	)
	_check(
		pack.find_string("hall_title") == "Hall of Fame"
			and pack.find_string("hall_empty") == "The Hall of Fame is empty.",
		"1990 Hall title and empty message come from the EXE strings"
	)

	_check(int(counts.get("about_strings", -1)) == 14, "1990 about string count is 14")
	_check(pack.has_about_strings(), "1990 About/New strings are indexed")
	_check(
		pack.find_about_string("about_title")
			== "Where in the World is Carmen Sandiego?"
			and pack.find_about_string("about_version") == "MS-DOS Version 2.1",
		"1990 About title and version come from the EXE strings"
	)
	_check(
		pack.find_about_string("about_design_label") == "Design:"
			and pack.find_about_string("about_design_names")
				== "Gene Portwood\rLauren Elliott",
		"1990 About design label/names come from the EXE strings"
	)
	_check(
		pack.find_about_string("next_case_prompt")
			== "Ready for your next case, %s? ",
		"1990 next-case prompt comes from the EXE, not the 1986 program"
	)
	_check(
		pack.find_about_string("about_copyright").unicode_at(18) == 0x7F,
		"1990 About copyright keeps the original 0x7F glyph"
	)

	_check(
		int(counts.get("outcome_strings", -1)) == 35,
		"1990 outcome string count is 35"
	)
	_check(pack.has_outcome_strings(), "1990 epilogue strings are indexed")
	_check(
		pack.find_outcome_string("timeout_header") == "Message from Interpol:"
			and pack.find_outcome_string("timeout_bad_news") == "Bad news...",
		"1990 timeout header comes from the EXE"
	)
	_check(
		pack.find_outcome_string("timeout_text")
			== "We've just received word that %s slipped through your fingers "
			+ "because your investigation took too long!",
		"1990 timeout body comes from the EXE"
	)
	_check(
		pack.find_outcome_string("chase_headline")
			== "There goes\rthe suspect!"
			and pack.find_outcome_string("no_warrant_text")
				== "However, without a warrant we cannot make a legal arrest!",
		"1990 chase/no-warrant texts come from the EXE"
	)
	_check(
		pack.find_outcome_string("success_police")
			== "Thanks to your help, the %s police have apprehended %s."
			and pack.find_outcome_string("carmen_hof")
				== "Congratulations, your name will go into the Interpol Hall "
				+ "of Fame!",
		"1990 success/Carmen texts come from the EXE"
	)
	_check(
		pack.find_outcome_string("number_one") == "One"
			and pack.find_outcome_string("number_ten") == "Ten",
		"1990 countdown words One..Ten come from the EXE"
	)
	_check(
		int(counts.get("resume_strings", -1)) == 3,
		"1990 resume string count is 3"
	)
	_check(pack.has_resume_strings(), "1990 resume strings are indexed")
	_check(
		pack.find_resume_string("resume_prompt")
			== "Do you wish to resume your saved game (if not, it will be "
			+ "erased)?"
			and pack.find_resume_string("resume_yes_no") == "(Y/N)"
			and pack.find_resume_string("resume_failed")
				== "Sorry, it was not possible to resume your saved game.",
		"1990 resume question and notices come from the EXE"
	)
	_check(
		int(counts.get("rank_thresholds", -1)) == 6
			and pack.get_rank_thresholds().size() == 6
			and int(pack.get_rank_thresholds()[0]) == 0
			and int(pack.get_rank_thresholds()[1]) == 1
			and int(pack.get_rank_thresholds()[2]) == 5
			and int(pack.get_rank_thresholds()[3]) == 12
			and int(pack.get_rank_thresholds()[4]) == 20
			and int(pack.get_rank_thresholds()[5]) == 30,
		"1990 rank thresholds come from the EXE"
	)
	_check(
		int(counts.get("attribute_thresholds", -1)) == 12
			and pack.has_attribute_thresholds()
			and pack.get_attribute_thresholds().size() == 12,
		"1990 attribute thresholds come from the EXE"
	)
	var attribute_rows: Array = pack.get_attribute_thresholds()
	_check(
		attribute_rows.size() == 12
			and _int_rows([attribute_rows[0]])[0] == [0, 32, 40, 48, 0]
			and _int_rows([attribute_rows[11]])[0] == [32, 32, 32, 48, 0],
		"1990 attribute thresholds keep the category-major 12x5 layout"
	)

	_check(int(counts.get("clue_strings", -1)) == 100, "1990 clue string count is 100")
	_check(pack.has_clue_strings(), "1990 witness clue strings are indexed")
	var clue_strings: Dictionary = pack.get_clue_strings()
	var clue_roles: Array = clue_strings.get("roles", []) as Array
	_check(clue_roles.size() == 12, "1990 clue roles cover the 12 locations")
	_check(
		clue_roles.size() > 5 and (clue_roles[5] as Array).size() == 3
			and str((clue_roles[5] as Array)[2]) == "Baggage clerk",
		"1990 Airport's third role is Baggage clerk"
	)
	_check(
		(clue_strings.get("at_previous_city", []) as Array).size() == 8,
		"1990 witness prefixes come from the EXE"
	)
	_check(
		(clue_strings.get("generic", []) as Array).size() == 12,
		"1990 generic answers come from the EXE"
	)
	var attr_groups: Array = clue_strings.get("attribute_phrases", []) as Array
	_check(
		attr_groups.size() == 5
			and (attr_groups[3] as Array).size() == 4
			and str(((attr_groups[3] as Array)[1] as Array)[2])
				== "\u0080had\u0082driver along",
		"1990 vehicle attribute keeps the gender tokens"
	)

	_check(int(counts.get("dossiers", -1)) == 10, "1990 dossier record count is 10")
	_check(
		int(counts.get("dossier_strings", -1)) == 98,
		"1990 dossier string count is 98"
	)
	_check(pack.has_dossier_strings(), "1990 dossier records are indexed")
	_check(
		pack.get_dossier_labels()
			== ["Name", "Sex", "Occupation", "Hobby", "Hair Color", "Auto",
				"Feature", "Other"],
		"1990 dossier labels match the EXE block"
	)
	var dossier_names: Array = pack.get_dossier_menu_names()
	_check(
		dossier_names.size() == 10
			and str(dossier_names[0]) == "Carmen Sandiego"
			and str(dossier_names[9]) == "Katherine Drib",
		"1990 dossier menu names match the Dossiers dropdown"
	)
	var carmen_dossier: Dictionary = pack.get_dossier_record(0)
	_check(
		str(carmen_dossier.get("name", "")) == "Carmen Sandiego"
			and str(carmen_dossier.get("sex", "")) == "Female"
			and str(carmen_dossier.get("occupation", ""))
				== "Former spy for the Intelligence Service of Monaco"
			and str(carmen_dossier.get("hobby", "")) == "Tennis"
			and str(carmen_dossier.get("hair_color", "")) == "Reddish-brown"
			and str(carmen_dossier.get("auto", ""))
				== "1939 Packard convertible"
			and str(carmen_dossier.get("feature", ""))
				== "Never appears in public without her ruby necklace."
			and str(carmen_dossier.get("other", ""))
				== "Great fondness for tacos.",
		"1990 dossier record 0 is Carmen Sandiego's full card"
	)
	_check(
		str(pack.get_dossier_record(6).get("name", "")) == "Nick Brunch"
			and str(pack.get_dossier_record(9).get("name", ""))
				== 'Katherine "Boom-Boom" Drib'
			and str(pack.get_dossier_record(9).get("auto", ""))
				== "Honcho-1250 motorcycle",
		"1990 dossier records 7 and 10 match the EXE"
	)
	var all_dossiers: bool = pack.get_dossier_count() == 10
	for dossier_index: int in range(10):
		var dossier_record: Dictionary = pack.get_dossier_record(dossier_index)
		if dossier_record.size() != 8 or str(
			dossier_record.get("name", "")
		).is_empty():
			all_dossiers = false
	_check(
		all_dossiers,
		"1990 all ten dossier records carry the eight EXE fields"
	)

	var first_city: Dictionary = pack.find_city(100)
	_check(not first_city.is_empty(), "1990 city 100 is present")
	_check(pack.get_palette(100).size() == 16, "1990 city palette has 16 colours")
	var city_map: Dictionary = first_city.get("map", {})
	_check(not city_map.is_empty(), "1990 city 100 has a map record")
	_check(
		int(city_map.get("x", -1)) == 170 and int(city_map.get("y", -1)) == 35,
		"1990 city 100 map point is x=170 y=35"
	)
	var categories: Array = first_city.get("categories", [])
	_check(
		categories.size() == 11
		and int(categories[0]) == 1
		and int(categories[categories.size() - 1]) == 12,
		"1990 city 100 categories index the location table"
	)
	_check(not categories.has(0), "1990 city categories exclude the padding byte")
	_check(pack.load_city_texture(100) != null, "1990 city texture loads")
	_check(pack.load_screen_texture("carmen12") != null, "1990 screen texture loads")

	for resource_id: int in [1001, 1002, 1003, 2101, 3001, 1201, 1101]:
		var resource: Dictionary = pack.find_resource(resource_id)
		_check(not resource.is_empty(), "1990 UI resource %d is indexed" % resource_id)
		_check(
			pack.load_resource_texture(resource_id) != null,
			"1990 UI resource %d texture loads" % resource_id
		)
	_check(
		int(pack.find_resource(1003).get("width", -1)) == 300
		and int(pack.find_resource(1003).get("height", -1)) == 107,
		"1990 map resource 1003 is 300x107"
	)
	_check(
		int(pack.find_resource(2101).get("width", -1)) == 320
		and int(pack.find_resource(2101).get("height", -1)) == 188,
		"1990 title resource 2101 is 320x188"
	)

	var loaded_images: Dictionary = pack.load_all_textures()
	_check(int(loaded_images.get("failed", -1)) == 0, "all 1990 textures load")
	_check(int(loaded_images.get("cities", -1)) == 30, "all 1990 city textures load")
	_check(int(loaded_images.get("screens", -1)) == 21, "all 1990 screen textures load")
	_check(
		int(loaded_images.get("resources", -1)) == 135,
		"all 1990 UI resource textures load"
	)


func _test_ui_1990() -> void:
	_section("ui_1990")

	var pack_path: String = ResourcePack1990Script.DEFAULT_PACK_PATH
	if not ResourcePack1990Script.pack_exists(pack_path):
		print("  SKIP  generated 1990 pack not present (%s)" % pack_path)
		return

	var pack: ResourcePack1990Script = ResourcePack1990Script.new()
	_check(pack.load_pack(pack_path), "1990 pack loads for the UI")
	if not pack.errors.is_empty():
		for message: String in pack.errors:
			print("      error: %s" % message)
		return

	var screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(screen.setup(pack, false), "1990 UI setup loads the title")
	_check(screen.get_state() == 0, "1990 UI starts on the title")
	var flow: FlowScript = screen.get_flow()
	_check(flow != null, "1990 UI owns a game flow")
	if flow == null:
		screen.free()
		return

	_press_screen(screen, KEY_ENTER)
	_check(screen.get_state() == 1, "1990 UI title advances to sign-on")
	_check(flow.state == FlowScript.State.SIGN_ON, "1990 flow enters sign-on")

	_press_screen(screen, KEY_A)
	_press_screen(screen, KEY_B)
	_press_screen(screen, KEY_C)
	_check(flow.detective_name == "ABC", "1990 sign-on echoes the typed name")
	_press_screen(screen, KEY_BACKSPACE)
	_check(flow.detective_name == "AB", "1990 sign-on backspace edits the name")

	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_sign_on_dialog() == "new_here",
		"1990 unknown name opens the Are you new here? dialog"
	)
	_check(
		flow.state == FlowScript.State.SIGN_ON,
		"1990 dialog stays on sign-on until Yes"
	)
	_press_screen(screen, KEY_BACKSPACE)
	_check(
		flow.detective_name == "A",
		"1990 name field remains active behind the dialog"
	)
	_press_screen(screen, KEY_ENTER)
	_check(screen.get_state() == 2, "1990 Return chooses Yes and enters assignment")
	_check(
		screen.get_sign_on_dialog() == "" and flow.detective_name == "A",
		"1990 Yes adopts the typed name"
	)
	_check(flow.pages.size() == 4, "1990 assignment has identification plus 3 pages")
	var pages_a: Array = flow.pages.duplicate()
	var city_a: String = flow.city_stem
	var suspect_a: int = flow.suspect_index

	for _page: int in range(4):
		_press_screen(screen, KEY_SPACE)
	_check(screen.get_state() == 3, "1990 pages advance to the city")
	_check(flow.state == FlowScript.State.CITY, "1990 flow reaches the city")
	_check(
		screen.get_city_id() == int(flow.city_stem),
		"1990 city hub follows the city drawn by the flow"
	)

	_press_screen(screen, KEY_RIGHT)
	_check(screen.get_focus_index() == 3, "1990 UI focus moves right")
	screen.handle_touch(Vector2(212, 182), false)
	_check(
		screen.get_last_action() == &"travel",
		"1990 UI DEPART button opens the travel screen"
	)
	_press_screen(screen, KEY_ESCAPE)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU,
		"1990 Esc leaves the travel screen"
	)

	var alt_a: InputEventKey = InputEventKey.new()
	alt_a.keycode = KEY_A
	alt_a.alt_pressed = true
	alt_a.pressed = true
	screen.handle_key(alt_a)
	_check(screen.get_menu_open() == "acme", "1990 UI Alt+A opens the Acme menu")

	# Determinismo: mesmo seed, mesmo caso e mesmas páginas 1990.
	_check(screen.setup(pack, false), "1990 UI restarts from the title")
	flow = screen.get_flow()
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_A, KEY_B, KEY_C]:
		_press_screen(screen, character)
	_press_screen(screen, KEY_BACKSPACE)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_BACKSPACE)
	_press_screen(screen, KEY_ENTER)
	var pages_b: Array = flow.pages.duplicate()
	_check(
		flow.city_stem == city_a and flow.suspect_index == suspect_a,
		"1990 flow draws the same city and suspect from the same seed"
	)
	_check(pages_b == pages_a, "1990 assignment pages are deterministic")

	# Toque: só toque real abre o teclado e digita; clique de mouse não digita.
	_check(screen.setup(pack, false), "1990 UI restarts for the touch flow")
	flow = screen.get_flow()
	screen.handle_touch(Vector2(160, 100), true)
	_check(screen.get_state() == 1, "1990 touch advances title to sign-on")
	screen.handle_touch(Vector2(160, 100), true)
	_check(bool(screen.get("_touch_mode")), "1990 real touch opens the on-screen keyboard")
	screen.handle_touch(Vector2(20, 155), true)
	_check(flow.detective_name == "A", "1990 touch keyboard types a letter")
	screen.handle_touch(Vector2(310, 187), true)
	_check(
		screen.get_sign_on_dialog() == "new_here",
		"1990 touch keyboard Enter submits and opens the dialog"
	)
	screen.handle_touch(Vector2(190, 183), true)
	_check(screen.get_state() == 2, "1990 touch Yes button enters assignment")
	for _page: int in range(4):
		screen.handle_touch(Vector2(160, 100), true)
	_check(screen.get_state() == 3, "1990 touch advances every page to the city")

	_check(screen.setup(pack, false), "1990 UI restarts for the mouse flow")
	flow = screen.get_flow()
	screen.handle_touch(Vector2(160, 100), false)
	_check(screen.get_state() == 1, "1990 mouse click advances title to sign-on")
	screen.handle_touch(Vector2(20, 155), false)
	_check(
		flow.detective_name == "" and not bool(screen.get("_touch_mode")),
		"1990 mouse click does not open the keyboard nor type"
	)
	screen.handle_touch(Vector2(190, 183), false)
	_check(
		screen.get_sign_on_dialog() == "" and flow.detective_name == "",
		"1990 mouse click outside the dialog does not answer Yes"
	)

	# Nome já no roster segue direto, sem o diálogo (comportamento do original).
	_check(screen.setup(pack, false), "1990 UI restarts for the known-name flow")
	flow = screen.get_flow()
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_T, KEY_E, KEY_S, KEY_T]:
		_press_screen(screen, character)
	flow.roster.append({"name": "TEST", "solved": 0})
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_sign_on_dialog() == ""
			and screen.get_state() == 2
			and flow.state == FlowScript.State.ASSIGNMENT,
		"1990 name already in the roster enters assignment without Yes/No"
	)

	# Recusa de submit (rostro cheio, G8): o diálogo não fica preso.
	_check(screen.setup(pack, false), "1990 UI restarts for the refusal flow")
	flow = screen.get_flow()
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_N, KEY_E, KEY_W]:
		_press_screen(screen, character)
	for index: int in range(13):
		flow.roster.append({"name": "P%d" % index, "solved": 0})
	_press_screen(screen, KEY_ENTER)
	_check(screen.get_sign_on_dialog() == "new_here", "1990 full-roster name opens the dialog")
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_sign_on_dialog() == ""
			and screen.get_state() == 1
			and flow.state == FlowScript.State.SIGN_ON,
		"1990 refused submit clears the dialog and returns to the prompt"
	)

	_test_ui_1990_intro(pack)
	_test_ui_1990_city(pack)
	_test_ui_1990_outcome_art(pack)
	_test_ui_1990_fine(pack)
	_test_ui_1990_travel(pack)
	_test_ui_1990_warrant(pack)
	_test_ui_1990_modals(pack)
	_test_ui_1990_options(pack)
	_test_ui_1990_saves(pack)
	_test_ui_1990_resume(pack)
	_test_ui_1990_game_menu(pack)

	screen.free()


## Item 10/19: splash 2001, intro com os quadros 1600 e cartaz 2200. A intro é
## explícita (`start_intro`), então o `setup()` continua abrindo no título; o
## avanço determinístico (`advance_intro`) mede as fases sem depender do
## relógio e a fachada é fixada em `start_intro(0)`.
func _test_ui_1990_intro(pack: ResourcePack1990Script) -> void:
	var screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(screen.setup(pack, false), "1990 intro restarts from the title")
	_check(screen.get_state() == 0, "1990 setup still starts on the title")
	_check(
		GameScreen1990Script.SPLASH_RESOURCE_ID == 2001,
		"1990 splash uses resource 2001"
	)
	_check(
		GameScreen1990Script.splash_rect() == Rect2(36, 35, 245, 142),
		"1990 splash logo sits at (36,35)-(280,176)"
	)
	# Cintilacao do splash (item 30): 2002..2005 em duas rajadas de 7 passos.
	var flicker_step: float = GameScreen1990Script.SPLASH_FLICKER_STEP_SECONDS
	var flicker_start: float = GameScreen1990Script.SPLASH_FLICKER_START_SECONDS
	var flicker_first: Dictionary = GameScreen1990Script.splash_flicker_frame(
		flicker_start
	)
	var flicker_peak: Dictionary = GameScreen1990Script.splash_flicker_frame(
		flicker_start + 3.0 * flicker_step
	)
	var flicker_pause: Dictionary = GameScreen1990Script.splash_flicker_frame(
		flicker_start + 7.0 * flicker_step
	)
	var flicker_second: Dictionary = GameScreen1990Script.splash_flicker_frame(
		flicker_start + 14.0 * flicker_step
	)
	_check(
		int(flicker_first.get("id", 0)) == 2002
			and int(flicker_peak.get("id", 0)) == 2005
			and flicker_pause.is_empty()
			and int(flicker_second.get("id", 0)) == 2002
			and (flicker_first.get("position", Vector2i.ZERO) as Vector2i)
				== Vector2i(122, 60)
			and (flicker_second.get("position", Vector2i.ZERO) as Vector2i)
				== Vector2i(185, 60),
		"1990 splash flicker runs 2002..2005 at (122,60) and (185,60)"
	)
	_check(
		GameScreen1990Script.splash_flicker_frame(flicker_start - 0.01).is_empty()
			and GameScreen1990Script.splash_flicker_frame(
				flicker_start + 21.0 * flicker_step
			).is_empty(),
		"1990 splash flicker stays inside the two 7-step bursts"
	)
	_check(
		pack.load_resource_texture(2002) != null
			and pack.load_resource_texture(2003) != null
			and pack.load_resource_texture(2004) != null
			and pack.load_resource_texture(2005) != null,
		"1990 pack loads the four splash flicker phases"
	)
	_check(
		GameScreen1990Script.intro_facade_index_for_second(0) == 0
			and GameScreen1990Script.intro_facade_index_for_second(3) == 1
			and GameScreen1990Script.intro_facade_index_for_second(6) == 2
			and GameScreen1990Script.intro_facade_index_for_second(9) == 3
			and GameScreen1990Script.intro_facade_index_for_second(12) == 0,
		"1990 facade follows (seconds % 12) / 3"
	)
	_check(
		GameScreen1990Script.intro_facade_id(0) == 2201
			and GameScreen1990Script.intro_facade_id(1) == 2301
			and GameScreen1990Script.intro_facade_id(2) == 2401
			and GameScreen1990Script.intro_facade_id(3) == 2501,
		"1990 facades are 2201/2301/2401/2501"
	)
	_check(
		pack.load_resource_texture(2201) != null
			and pack.load_resource_texture(2301) != null
			and pack.load_resource_texture(2401) != null
			and pack.load_resource_texture(2501) != null,
		"1990 pack loads all four ACME facades"
	)
	_check(
		GameScreen1990Script.intro_walk_frame_id("thief", 0) == 1617
			and GameScreen1990Script.intro_walk_frame_id("thief", 1) == 1615
			and GameScreen1990Script.intro_walk_frame_id("thief", 2) == 1613
			and GameScreen1990Script.intro_walk_frame_id("thief", 3) == 1619
			and GameScreen1990Script.intro_walk_frame_id("cops", 0) == 1611
			and GameScreen1990Script.intro_walk_frame_id("cops", 4) == 1608,
		"1990 intro cycles the 1600 frames proven in probe15"
	)

	screen.start_intro(0)
	_check(
		screen.get_state() == GameScreen1990Script.State.SPLASH,
		"1990 start_intro enters the splash"
	)
	_check(screen.get_intro_phase() == "splash", "1990 intro starts on the splash phase")
	_check(screen.has_splash_texture(), "1990 splash loads the 2001 texture")
	_check(screen.get_intro_facade_id() == 2201, "1990 intro selects the 2201 facade")
	_check(screen.has_intro_facade_texture(), "1990 intro loads the facade texture")

	screen.advance_intro(6.0)
	_check(
		screen.get_state() == GameScreen1990Script.State.SPLASH,
		"1990 splash holds during the measured 12.8 s"
	)
	screen.advance_intro(7.0)
	_check(
		screen.get_state() == GameScreen1990Script.State.INTRO,
		"1990 splash ends and the intro begins"
	)
	_check(
		screen.get_intro_phase() == "black",
		"1990 intro has a short black beat after the splash"
	)

	screen.advance_intro(0.4)
	_check(screen.get_intro_phase() == "thief", "1990 intro starts the thief walk")
	_check(
		screen.get_intro_frame_id() == 1617,
		"1990 thief walk starts on frame 1617"
	)
	_check(
		GameScreen1990Script.intro_sprite_rect("thief", 0.0) == Rect2(-20, 148, 48, 49),
		"1990 thief sprite starts off-screen left at y=148"
	)
	screen.advance_intro(0.4)
	_check(
		screen.get_intro_frame_id() == 1615,
		"1990 thief walk alternates to frame 1615"
	)
	_check(
		GameScreen1990Script.intro_sprite_rect("thief", 0.4) == Rect2(4, 148, 48, 49),
		"1990 thief sprite is at x=4 after 0.4 s (probe15)"
	)

	# Até o fim do ladrão (5,6 s desde o início da fase) e o intervalo medido.
	screen.advance_intro(5.0)
	_check(
		screen.get_intro_phase() == "black",
		"1990 thief walk is followed by the measured black gap"
	)
	screen.advance_intro(5.6)
	_check(screen.get_intro_phase() == "cops", "1990 black gap leads to the cops walk")
	_check(
		screen.get_intro_frame_id() == 1611,
		"1990 cops walk starts on the trio frame 1611"
	)
	screen.advance_intro(0.4)
	_check(
		screen.get_intro_frame_id() == 1609,
		"1990 cops walk cycles to frame 1609"
	)
	_check(
		GameScreen1990Script.intro_sprite_rect("cops", 0.4) == Rect2(26, 149, 48, 49),
		"1990 cops trio is at x=26,y=149 after 0.4 s (probe15)"
	)
	screen.advance_intro(0.4)
	_check(
		screen.get_intro_frame_id() == 1607,
		"1990 cops walk cycles to frame 1607"
	)

	# Cartaz da ACME: 4,8 s depois dos policiais, com a fachada carregada.
	screen.advance_intro(4.8)
	_check(
		screen.get_intro_phase() == "poster",
		"1990 cops walk leads to the ACME poster"
	)
	_check(
		screen.get_intro_frame_id() == 0,
		"1990 poster phase has no walk frame"
	)
	screen.advance_intro(4.8)
	_check(
		screen.get_state() == GameScreen1990Script.State.TITLE,
		"1990 intro ends on the title without freezing"
	)
	_check(screen.get_intro_phase() == "", "1990 intro clears its phase at the title")
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_state() == GameScreen1990Script.State.SIGN_ON,
		"1990 title still advances to sign-on after the intro"
	)

	# Pular: qualquer tecla, clique ou Esc vai direto ao título.
	screen.start_intro(0)
	_press_screen(screen, KEY_ESCAPE)
	_check(
		screen.get_state() == GameScreen1990Script.State.TITLE,
		"1990 Esc skips the intro to the title"
	)
	screen.start_intro(0)
	screen.handle_touch(Vector2(160, 100), false)
	_check(
		screen.get_state() == GameScreen1990Script.State.TITLE,
		"1990 click skips the intro to the title"
	)
	screen.start_intro(0)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_state() == GameScreen1990Script.State.TITLE,
		"1990 any key skips the intro to the title"
	)

	# O `_process` do app usa o mesmo avanço; aqui ele é chamado direto para
	# provar que o splash não fica preso esperando entrada.
	screen.start_intro(0)
	screen._process(13.0)
	_check(
		screen.get_state() == GameScreen1990Script.State.INTRO,
		"1990 _process advances the splash without input"
	)

	_check(screen.setup(pack, false), "1990 UI restarts after the intro")
	_check(
		screen.get_state() == 0 and screen.get_intro_phase() == "",
		"1990 setup resets the intro and keeps the title contract"
	)
	screen.free()


## Item 20: dados do caso no fluxo 1990, SEE/HIDE, Investigate e
## testemunha/suspeito. Se o motor ficar nulo (dados incompletos), falha em vez
## de pular.
func _test_ui_1990_city(pack: ResourcePack1990Script) -> void:
	var screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(screen.setup(pack, false), "1990 UI restarts for the city overlays")
	var flow: FlowScript = screen.get_flow()
	if flow == null:
		_check(false, "1990 flow exists for the city overlays")
		screen.free()
		return
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(screen, character)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	for _page: int in range(4):
		_press_screen(screen, KEY_SPACE)
	_check(screen.get_state() == 3, "1990 overlay flow reaches the city")
	_check(flow.engine != null, "1990 city data builds the case engine")
	if flow.engine == null:
		screen.free()
		return
	var seeded_clues: int = flow.get_clue_count()
	_check(
		seeded_clues >= 1 and seeded_clues <= 3,
		"1990 seeded city exposes 1..3 clues"
	)
	if seeded_clues == 3:
		_check(
			[flow.get_clue_category(0), flow.get_clue_category(1), flow.get_clue_category(2)]
				== [2, 6, 9]
				and [
					flow.get_clue_role_index(0),
					flow.get_clue_role_index(1),
					flow.get_clue_role_index(2)
				] == [0, 2, 1],
			"1990 seeded clue/role draw vector (port determinism)"
		)
	_check(
		flow.get_clue_location(0) != "" and flow.get_clue_category(0) > 0,
		"1990 clues expose a location and a category"
	)

	# SEE/HIDE: a lista usa as conexões do fluxo e o botão vira HIDE.
	_press_screen(screen, KEY_LEFT)
	_press_screen(screen, KEY_LEFT)
	_check(screen.get_focus_index() == 0, "1990 focus reaches SEE")
	_check(
		screen.get_button_icon_id(0) == GameScreen1990Script.BUTTON_ICON_SEE_ID,
		"1990 closed SEE button uses the 1005 icon"
	)
	_press_screen(screen, KEY_ENTER)
	_check(flow.connections_visible, "1990 SEE opens the connection list")
	_check(screen.get_button_label(0) == "HIDE", "1990 SEE button becomes HIDE")
	_check(
		screen.get_button_icon_id(0) == GameScreen1990Script.BUTTON_ICON_HIDE_ID,
		"1990 SEE button uses the 1004 HIDE icon"
	)
	_check(
		screen.has_button_icon_texture(0)
			and screen.has_button_icon_texture(1)
			and screen.has_button_icon_texture(2)
			and screen.has_button_icon_texture(3),
		"1990 city loads the 1004-1008 button icons"
	)
	_check(
		GameScreen1990Script.button_icon_rect(0) == Rect2(152, 172, 33, 23)
			and GameScreen1990Script.button_icon_rect(3) == Rect2(281, 172, 33, 23),
		"1990 button icons sit at (x+4,172) in 33x23"
	)
	_check(flow.get_connections().size() > 0, "1990 SEE list has the flow connections")
	_check(screen.get_last_action() == &"see", "1990 SEE registers the action")
	# G7 (`probe41/01..04`): Esc NÃO esconde o SEE; ele alterna o menu Game.
	# Quem esconde é o botão HIDE (Return).
	_press_screen(screen, KEY_ESCAPE)
	_check(
		screen.get_menu_open() == "game" and flow.connections_visible,
		"1990 Esc opens the Game menu and keeps SEE visible"
	)
	_press_screen(screen, KEY_ESCAPE)
	_check(screen.get_menu_open() == "", "1990 second Esc closes the Game menu")
	_press_screen(screen, KEY_ENTER)
	_check(
		not flow.connections_visible and screen.get_last_action() == &"hide",
		"1990 HIDE (Return) hides the connection list"
	)
	_press_screen(screen, KEY_ENTER)
	_check(flow.connections_visible, "1990 HIDE toggles back to SEE")
	_press_screen(screen, KEY_ENTER)
	_check(not flow.connections_visible, "1990 second activation hides the list")

	# Investigate: popup com os locais disponiveis (1..3), Esc fecha, Return e
	# clique confirmam. A interseccao de categorias do original pode gerar 2.
	_press_screen(screen, KEY_RIGHT)
	_press_screen(screen, KEY_RIGHT)
	_check(screen.get_focus_index() == 2, "1990 focus reaches the Investigate button")
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.MAP, "1990 ? opens the Investigate popup")
	_check(flow.map_index == 0, "1990 Investigate starts on the first location")
	_press_screen(screen, KEY_ESCAPE)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_last_action() == &"query_close",
		"1990 Esc closes the Investigate popup"
	)

	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.MAP, "1990 Investigate reopens")
	screen.handle_touch(Vector2(160, 140), false)
	_check(flow.screen == FlowScript.Screen.CITY_MENU, "1990 clicking a location investigates")
	_check(flow.map_index == 0, "1990 click selects the first location")
	_check(screen.get_city_panel() == "witness", "1990 investigation shows a witness")
	_check(
		screen.get_map_result_kind() == "suspicious"
			or screen.get_map_result_kind() == "henchman",
		"1990 witness result keeps the investigation kind"
	)
	_check(screen.get_last_action() == &"query_location", "1990 location confirms the action")
	_check(flow.map_message != "", "1990 investigation leaves the witness text")
	var clue_text: String = flow.get_clue_text(0)
	_check(
		clue_text != "" and not clue_text.contains("@"),
		"1990 witness text resolves the converted clue tokens"
	)
	_press_screen(screen, KEY_SPACE)
	_check(screen.get_city_panel() == "", "1990 any key returns to the city description")

	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_city_panel() == "witness" and flow.map_index == 0,
		"1990 Return investigates the focused location"
	)
	_press_screen(screen, KEY_SPACE)

	if seeded_clues >= 2:
		_press_screen(screen, KEY_ENTER)
		screen.handle_touch(Vector2(160, 152), false)
		_check(
			flow.map_index == 1 and screen.get_city_panel() == "witness",
			"1990 clicking the second location investigates it"
		)
		_press_screen(screen, KEY_SPACE)
	if seeded_clues >= 3:
		_press_screen(screen, KEY_ENTER)
		screen.handle_touch(Vector2(218, 100), false)
		_check(
			flow.map_index == 2 and screen.get_city_panel() == "witness",
			"1990 clicking the third location icon investigates it"
		)
		_press_screen(screen, KEY_SPACE)

	# Suspeito visto: o caminho real é entrar na cidade do suspeito (item 21).
	# Aqui o motor é posicionado nela para provar o desenho do corpo 1400.
	_press_screen(screen, KEY_ENTER)
	flow.engine.city_index = flow.engine.suspect_city_index
	flow.engine.previous_suspect_city_index = -1
	flow.engine.hideout_location = 1
	flow.engine.moves_used = flow.engine.move_budget
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_city_panel() == "suspect"
			and screen.get_map_result_kind() == "suspect_fled",
		"1990 suspect sighting shows the 1400 body"
	)
	_press_screen(screen, KEY_SPACE)

	# 0x1312F: a primeira investigacao na cidade do suspeito sorteia o
	# esconderijo com rng(2)+1, *depois* dos draws de audio e repetindo
	# enquanto cair no local investigado; em seguida `FUN_1000_2edd` faz
	# rng(2) da arte/pose (0x131A6) e rng(2) do som (0x131FB). O estado e as
	# variantes tem de bater com a simulacao dessa ordem exata.
	var hideout_state: int = flow.engine.rng.get_state()
	flow.engine.hideout_location = 0
	flow.engine.outcome = EngineScript.Outcome.NONE
	flow.engine.finished = false
	var start_state: int = 0x12345678
	flow.engine.rng.set_state(start_state)
	var sim: Lcg32Script = Lcg32Script.new(0)
	sim.set_state(start_state)
	var span1: int = maxi(int(flow.engine.rng_spans.get(
		"investigate_intro_suspect", EngineScript.AUDIO_SUSPECT_INTRO_SPAN)), 1)
	var span2: int = maxi(int(flow.engine.rng_spans.get(
		"investigate_group_1", EngineScript.AUDIO_GROUP_1_SPAN)), 1)
	sim.next_int(0, span1 - 1)
	sim.next_int(0, span2 - 1)
	var expected_hideout: int = sim.next_int(0, 2) + 1
	while expected_hideout == 1:
		expected_hideout = sim.next_int(0, 2) + 1
	var expected_weapon: int = sim.next_int(0, 2)
	var expected_sound: int = sim.next_int(0, 2)
	var result: Dictionary = flow.engine.investigate(1)
	_check(
		flow.engine.hideout_location == expected_hideout
			and flow.engine.hideout_location != 1
			and flow.engine.rng.get_state() == sim.get_state()
			and flow.engine.rng.get_state() != hideout_state,
		"1990 hideout is drawn after the result and avoids the investigated location"
	)
	_check(
		flow.engine.investigation_weapon_variant == expected_weapon
			and flow.engine.investigation_transition_sound == expected_sound
			and flow.engine.investigation_escape_pose == expected_weapon
			and int(result.get("weapon_variant", -1)) == expected_weapon
			and int(result.get("escape_pose", -1)) == expected_weapon,
		"1990 investigate consumes weapon/pose and sound draws in order"
	)

	# UI/fluxo com 2 pistas: lista sintetica (o pack real so tem 1 no unico
	# par sem interseccao). O mapa navega e faz wrap pelo tamanho real.
	var saved_clues: Array = flow.engine.clues.duplicate(true)
	if saved_clues.size() >= 2:
		flow.engine.clues = [saved_clues[0], saved_clues[1]]
		flow.map_index = 0
		flow.map_move(1)
		var second: bool = flow.map_index == 1 and flow.get_clue_count() == 2
		flow.map_move(1)
		_check(
			second and flow.map_index == 0,
			"1990 map navigates and wraps with two clues"
		)
		flow.engine.clues = saved_clues

	_test_ui_1990_city_data(pack)
	_test_ui_1990_witness_text(pack)
	_test_ui_1990_body_and_balloon(pack)
	_test_ui_1990_chase(pack)
	screen.free()


## Item 28 (FUN_1000_2edd): transição de investigação. As funções puras vêm do
## decompilado (`0x12edd.c:99-134`, passos 6/7, faixas 1501-1509 e 1410-1417) e
## da captura `probe28_suspect` (arma cruzando o painel, centro y≈133).
func _test_ui_1990_chase(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_chase")
	_check(
		GameScreen1990Script.investigation_weapon_steps(0) == 7
			and GameScreen1990Script.investigation_weapon_steps(1) == 6
			and GameScreen1990Script.investigation_weapon_steps(2) == 7,
		"1990 chase weapon steps are 6 on the second item and 7 otherwise"
	)
	_check(
		is_equal_approx(GameScreen1990Script.ANIMATION_TICK_SECONDS, 1.0 / 60.0)
			and is_equal_approx(
				GameScreen1990Script.INVESTIGATE_WEAPON_STEP_SECONDS,
				20.0 / 60.0
			),
		"1990 animation tick is 60 Hz and the weapon step is 20 ticks"
	)
	var weapon_ticks: Array[int] = [68, 86, 29]
	var weapon_sum: bool = true
	for variant: int in range(weapon_ticks.size()):
		var sequence: Array = GameScreen1990Script.weapon_script_sequence(variant)
		var total: int = 0
		for entry_value: Variant in sequence:
			total += int((entry_value as Array)[1])
		if total != weapon_ticks[variant]:
			weapon_sum = false
	_check(
		weapon_sum
			and GameScreen1990Script.weapon_script_ticks(0) == 68
			and GameScreen1990Script.weapon_script_ticks(1) == 86
			and GameScreen1990Script.weapon_script_ticks(2) == 29
			and GameScreen1990Script.script_frame_at(
				GameScreen1990Script.weapon_script_sequence(1), 0
			) == 1505
			and GameScreen1990Script.script_frame_at(
				GameScreen1990Script.weapon_script_sequence(1), 30
			) == 1506,
		"1990 weapon scripts sum to the decoded 68/86/29 ticks"
	)
	var escape_ticks: Array[int] = [280, 429, 315]
	var escape_sum: bool = true
	for variant: int in range(escape_ticks.size()):
		var sequence: Array = GameScreen1990Script.escape_script_sequence(variant)
		var total: int = 0
		for entry_value: Variant in sequence:
			total += int((entry_value as Array)[1])
		if total != escape_ticks[variant]:
			escape_sum = false
	_check(
		escape_sum
			and GameScreen1990Script.escape_script_ticks(0) == 280
			and GameScreen1990Script.escape_script_ticks(1) == 429
			and GameScreen1990Script.escape_script_ticks(2) == 315
			and GameScreen1990Script.script_frame_at(
				GameScreen1990Script.escape_script_sequence(0), 0
			) == 1402,
		"1990 escape scripts sum to the decoded 280/429/315 ticks"
	)
	var first: Rect2 = GameScreen1990Script.investigation_weapon_rect(0, 7, 54, 29)
	var last: Rect2 = GameScreen1990Script.investigation_weapon_rect(6, 7, 54, 29)
	_check(
		is_equal_approx(first.position.x, 99.0)
			and is_equal_approx(last.position.x, 255.0)
			and is_equal_approx(first.position.y, 118.5)
			and is_equal_approx(last.position.y, 118.5),
		"1990 chase weapon enters left and leaves right at y=133 center"
	)
	_check(
		GameScreen1990Script.investigation_weapon_jitter(0, 1) == Vector2i(1, 0)
			and GameScreen1990Script.investigation_weapon_jitter(0, 0) == Vector2i(0, 2)
			and GameScreen1990Script.investigation_weapon_jitter(2, 1) == Vector2i(1, 0),
		"1990 chase weapon jitter comes from DS:0x2720/0x2722"
	)
	_check(
		GameScreen1990Script.investigation_weapon_frame_id(0, 0) == 1501
			and GameScreen1990Script.investigation_weapon_frame_id(0, 1) == 1502
			and GameScreen1990Script.investigation_weapon_frame_id(1, 0) == 1505
			and GameScreen1990Script.investigation_weapon_frame_id(2, 0) == 1509,
		"1990 chase weapon alternates the proven 1500 ranges"
	)
	_check(
		GameScreen1990Script.investigation_run_frame_id(0) == 1410
			and GameScreen1990Script.investigation_run_frame_id(7) == 1417
			and GameScreen1990Script.investigation_run_frame_id(99) == 1417
			and GameScreen1990Script.investigation_run_frame_id(0, 0) == 1401
			and GameScreen1990Script.investigation_run_frame_id(3, 0) == 1404
			and GameScreen1990Script.investigation_run_frame_id(0, 1) == 1405
			and GameScreen1990Script.investigation_run_frame_id(4, 1) == 1409,
		"1990 chase run uses the 1401-1404/1405-1409/1410-1417 ranges"
	)
	_check(
		GameScreen1990Script.investigation_weapon_set(0, 0) == 0
			and GameScreen1990Script.investigation_weapon_set(1, 1) == 2,
		"1990 chase weapon set is deterministic (no RNG in presentation)"
	)

	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 chase opens the city screen")
		return
	var flow: FlowScript = screen.get_flow()
	# Visão do suspeito: cidade atual = cidade do suspeito e esconderijo em 1.
	flow.engine.city_index = flow.engine.suspect_city_index
	flow.engine.previous_suspect_city_index = -1
	flow.engine.hideout_location = 1
	flow.engine.moves_used = flow.engine.move_budget
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.MAP, "1990 chase opens the Investigate popup")
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.is_investigation_animation_active()
			and screen.get_investigation_animation_kind() == "arrest",
		"1990 hideout investigation starts the chase animation before the outcome"
	)
	var tick: float = GameScreen1990Script.ANIMATION_TICK_SECONDS
	var weapon_script: int = GameScreen1990Script.weapon_script_ticks(
		screen.get_investigation_weapon_set()
	)
	_check(
		is_equal_approx(
			screen.get_investigation_animation_duration(),
			7.0 * GameScreen1990Script.INVESTIGATE_WEAPON_STEP_SECONDS
				+ float(60 + weapon_script) * tick
		),
		"1990 chase duration is 7x20 ticks + gaps + weapon script (60 Hz)"
	)
	_check(
		screen.advance_investigation_animation(0.2)
			and screen.is_investigation_animation_active(),
		"1990 chase advances deterministically by delta"
	)
	_check(
		not screen.advance_investigation_animation(10.0)
			and not screen.is_investigation_animation_active(),
		"1990 chase ends after its duration"
	)
	_check(
		flow.screen == FlowScript.Screen.OUTCOME,
		"1990 chase does not change the outcome owned by the flow"
	)
	screen.free()

	# Testemunha (fora da cidade do suspeito): só a arma, sem pose de suspeito.
	screen = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 chase reopens the city screen")
		return
	flow = screen.get_flow()
	flow.engine.previous_suspect_city_index = -1
	flow.engine.hideout_location = 0
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.is_investigation_animation_active()
			and screen.get_investigation_animation_kind() != "arrest",
		"1990 witness investigation also runs the weapon transition"
	)
	var expected: float = 7.0 * GameScreen1990Script.INVESTIGATE_WEAPON_STEP_SECONDS
	if screen.get_investigation_animation_kind() == "suspect_fled":
		expected += float(
			60 + GameScreen1990Script.weapon_script_ticks(
				screen.get_investigation_weapon_set()
			)
		) * tick
	_check(
		is_equal_approx(screen.get_investigation_animation_duration(), expected),
		"1990 non-arrest transition is the weapon (plus the script when seen)"
	)
	# Uma tecla encerra a transição e o mesmo evento segue para o painel.
	_press_screen(screen, KEY_SPACE)
	_check(
		not screen.is_investigation_animation_active(),
		"1990 any key finishes the chase transition"
	)
	screen.free()


## Item 29: preso 1631/1632 na jaula do ramo de prisao e manchete no painel.
func _test_ui_1990_outcome_art(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_outcome_art")
	_check(
		GameScreen1990Script.OUTCOME_INMATE_RECT == Rect2(211, 60, 45, 67),
		"1990 inmate sits inside the 1630 cage at (211,60)"
	)
	_check(
		GameScreen1990Script.OUTCOME_HEADLINE_TOPS == [129, 139]
			and is_equal_approx(
				GameScreen1990Script.OUTCOME_HEADLINE_CENTER_X, 232.5
			),
		"1990 chase headline uses the measured panel geometry"
	)
	_check(
		pack.load_resource_texture(1631) != null
			and pack.load_resource_texture(1632) != null,
		"1990 pack loads the 1631/1632 inmate art"
	)
	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 outcome art opens the city screen")
		return
	var flow: FlowScript = screen.get_flow()
	flow.engine.outcome = EngineScript.Outcome.SUCCESS
	_check(screen._outcome_shows_inmate(), "1990 success shows the cuffed inmate")
	flow.engine.outcome = EngineScript.Outcome.CARMEN
	_check(screen._outcome_shows_inmate(), "1990 Carmen shows the cuffed inmate")
	flow.engine.outcome = EngineScript.Outcome.TIMEOUT
	_check(not screen._outcome_shows_inmate(), "1990 timeout keeps the cage empty")
	flow.engine.outcome = EngineScript.Outcome.WRONG_SUSPECT
	_check(
		not screen._outcome_shows_inmate(),
		"1990 wrong-suspect branch keeps the cage empty"
	)
	screen.free()


## Abre o shell 1990 e leva um detetive novo até a cidade. Devolve a cena ou
## nulo (o teste que chamou registra a falha).
func _make_1990_city_screen(pack: ResourcePack1990Script) -> GameScreen1990Script:
	var screen: GameScreen1990Script = GameScreen1990Script.new()
	if not screen.setup(pack, false):
		screen.free()
		return null
	var flow: FlowScript = screen.get_flow()
	if flow == null:
		screen.free()
		return null
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(screen, character)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	for _page: int in range(4):
		_press_screen(screen, KEY_SPACE)
	if screen.get_state() != 3 or flow.engine == null:
		screen.free()
		return null
	return screen


## Como `_make_1990_city_screen`, mas avança as páginas com clique de mouse.
## O teste de foco precisa da cidade recém-chegada sem nenhum Space, porque
## Space anda o foco dos quatro botões (G7, `probe39/c05`).
func _make_1990_city_screen_clicks(
	pack: ResourcePack1990Script
) -> GameScreen1990Script:
	var screen: GameScreen1990Script = GameScreen1990Script.new()
	if not screen.setup(pack, false):
		screen.free()
		return null
	var flow: FlowScript = screen.get_flow()
	if flow == null:
		screen.free()
		return null
	_press_screen(screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(screen, character)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	for _page: int in range(6):
		if screen.get_state() == 3:
			break
		screen.handle_touch(Vector2(160, 100), false)
	if screen.get_state() != 3 or flow.engine == null:
		screen.free()
		return null
	return screen


## Item 16 (G7): foco inicial, Space/setas, Esc/menu, setas nos dropdowns e no
## popup, Left/Right do CRIME e o roster (navegação, clique, Ctrl-D/Delete).
## As provas estão em `probe39`, `probe40` e `probe41`.
func _test_ui_1990_fine(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_fine")

	var screen: GameScreen1990Script = _make_1990_city_screen_clicks(pack)
	if screen == null:
		_check(false, "1990 fine test boots into the city")
		return
	var flow: FlowScript = screen.get_flow()

	# probe40/c00: chegando por clique, o foco inicial é o `?` (índice 2).
	_check(
		screen.get_focus_index() == 2,
		"1990 city starts focused on ? (probe40/c00)"
	)
	# Space anda o foco (com volta), não ativa; Down/Up não movem.
	_press_screen(screen, KEY_SPACE)
	_check(
		screen.get_focus_index() == 3 and not flow.connections_visible,
		"1990 Space moves the city focus instead of activating"
	)
	_check(
		screen.get_last_action() != &"crime",
		"1990 Space does not open the focused button"
	)
	_press_screen(screen, KEY_SPACE)
	_check(screen.get_focus_index() == 0, "1990 Space wraps to SEE")
	_press_screen(screen, KEY_LEFT)
	_check(screen.get_focus_index() == 3, "1990 Left wraps back to CRIME")
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_UP)
	_check(
		screen.get_focus_index() == 3,
		"1990 Down/Up do not move the four city buttons"
	)
	# probe40/e01..e03 e probe41/01..04: Esc alterna o menu Game e não
	# esconde o SEE.
	_press_screen(screen, KEY_ESCAPE)
	_check(
		screen.get_menu_open() == "game",
		"1990 Esc opens the Game menu on the city"
	)
	_press_screen(screen, KEY_ESCAPE)
	_check(screen.get_menu_open() == "", "1990 Esc closes the Game menu")

	# probe40/n00..n16: Down vai de -1 a 0 e para no último; Up volta a 0 e
	# depois a -1, sem dar a volta.
	screen.handle_key(_alt_key(KEY_A))
	_check(
		screen.get_menu_open() == "acme" and screen.get_menu_index() == -1,
		"1990 dropdown opens without a focused item"
	)
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_menu_index() == 0, "1990 first Down focuses the first item")
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_menu_index() == 1, "1990 Down moves to the second item")
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_menu_index() == 1, "1990 Down stops at the last item")
	_press_screen(screen, KEY_UP)
	_check(screen.get_menu_index() == 0, "1990 Up returns to the first item")
	_press_screen(screen, KEY_UP)
	_check(screen.get_menu_index() == -1, "1990 Up clears the focus")
	_press_screen(screen, KEY_UP)
	_check(screen.get_menu_index() == -1, "1990 Up stays cleared at the top")
	_press_screen(screen, KEY_ESCAPE)

	# probe40/q00..q13: Up/Down no popup de investigar com volta.
	screen.set("focus_index", 2)
	_press_screen(screen, KEY_ENTER)
	_check(
		flow.screen == FlowScript.Screen.MAP and flow.map_index == 0,
		"1990 Investigate starts on the first location"
	)
	var clue_count: int = flow.get_clue_count()
	_press_screen(screen, KEY_DOWN)
	_check(
		flow.map_index == (1 % clue_count),
		"1990 popup Down moves to the next location"
	)
	for _step: int in range(clue_count - 1):
		_press_screen(screen, KEY_DOWN)
	_check(flow.map_index == 0, "1990 popup Down wraps to the first location")
	_press_screen(screen, KEY_UP)
	_check(
		flow.map_index == clue_count - 1,
		"1990 popup Up wraps to the last location"
	)
	for _step: int in range(clue_count - 1):
		_press_screen(screen, KEY_UP)
	_check(flow.map_index == 0, "1990 popup Up reaches the first location")
	_press_screen(screen, KEY_UP)
	_check(flow.map_index == clue_count - 1, "1990 popup Up wraps again")
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_city_panel() == "witness"
			and screen.get_last_action() == &"query_location",
		"1990 Return investigates the arrow-selected location"
	)
	_press_screen(screen, KEY_SPACE)
	_check(screen.get_city_panel() == "", "1990 Space returns from the witness")

	# probe39/w03..w08: Left/Right no CRIME andam os valores do atributo.
	screen.set("focus_index", 3)
	_press_screen(screen, KEY_ENTER)
	_check(screen.get_city_overlay() == "warrant", "1990 CRIME opens for Left/Right")
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_check(flow.warrant_field_index == 2, "1990 Left/Right test focuses HAIR")
	_press_screen(screen, KEY_ENTER)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 HAIR starts at brown")
	_press_screen(screen, KEY_LEFT)
	_check(flow.get_warrant_field_text(2) == "", "1990 Left goes to the empty value")
	_press_screen(screen, KEY_RIGHT)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 Right returns to brown")
	_press_screen(screen, KEY_RIGHT)
	_check(flow.get_warrant_field_text(2) == "blond", "1990 Right advances to blond")
	_press_screen(screen, KEY_LEFT)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 Left returns to brown")
	_press_screen(screen, KEY_ESCAPE)
	_check(screen.get_city_overlay() == "", "1990 Esc leaves the computer")

	# Roster (probe39/r01..r13, probe40/r00..r14, probe41): navegação,
	# clique na linha, Delete sem efeito e Ctrl-D/Delete apagando e gravando.
	var store: SaveStoreScript = SaveStoreScript.new(
		_f8_dir("ui_1990_roster_delete"), "1990"
	)
	flow.attach_save_store(store)
	flow.roster.clear()
	for index: int in range(12):
		flow.roster.append({"name": "DET%d" % index, "solved": index})
	screen.handle_key(_alt_key(KEY_A))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		flow.roster_open and screen.get_roster_index() == 0,
		"1990 roster opens on the first row"
	)
	_press_screen(screen, KEY_UP)
	_check(screen.get_roster_index() == 0, "1990 roster Up at the top clamps")
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_roster_index() == 3, "1990 roster Down reaches the fourth row")
	_press_screen(screen, KEY_PAGEUP)
	_check(
		screen.get_roster_index() == 0 and screen.get_roster_offset() == 0,
		"1990 roster PageUp goes one page up"
	)
	_press_screen(screen, KEY_PAGEDOWN)
	_check(
		screen.get_roster_index() == 10 and screen.get_roster_offset() == 1,
		"1990 roster PageDown lands on the last visible row"
	)
	_press_screen(screen, KEY_DOWN)
	_check(
		screen.get_roster_index() == 11 and screen.get_roster_offset() == 2,
		"1990 roster scrolls to keep the last row visible"
	)
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_roster_index() == 11, "1990 roster Down at the end clamps")
	# Clique na segunda linha visível (offset 2 -> índice 3).
	screen.handle_touch(
		Vector2(160, GameScreen1990Script.ROSTER_SELECTION.position.y + 11 + 5),
		false
	)
	_check(screen.get_roster_index() == 3, "1990 clicking a roster row selects it")
	# Return/Space/letra/Delete não fecham nem apagam (probe41/21..24).
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_SPACE)
	_press_screen(screen, KEY_X)
	_press_screen(screen, KEY_DELETE)
	_check(
		flow.roster_open and flow.roster.size() == 12,
		"1990 Return/Space/letter/Delete do nothing in the roster"
	)
	# Ctrl-D apaga a linha selecionada e grava (DET3).
	var ctrl_d: InputEventKey = InputEventKey.new()
	ctrl_d.keycode = KEY_D
	ctrl_d.ctrl_pressed = true
	ctrl_d.pressed = true
	screen.handle_key(ctrl_d)
	_check(
		flow.roster.size() == 11
			and screen.get_roster_index() == 3
			and screen.get_last_action() == &"roster_delete",
		"1990 Ctrl-D deletes the selected roster row"
	)
	var persisted: Dictionary = store.load_detective()
	var persisted_names: Array = []
	for entry: Variant in (persisted.get("roster", []) as Array):
		if typeof(entry) == TYPE_DICTIONARY:
			persisted_names.append(str((entry as Dictionary).get("name", "")))
	_check(
		not persisted_names.has("DET3")
			and persisted_names.size() == 11,
		"1990 Ctrl-D persists the roster without the deleted row"
	)
	# O botão Delete faz o mesmo (agora o índice 3 é DET4).
	screen.handle_touch(
		GameScreen1990Script.ROSTER_DELETE_RECT.get_center(), false
	)
	_check(
		flow.roster.size() == 10
			and str((flow.roster[3] as Dictionary).get("name", "")) == "DET5",
		"1990 Delete button deletes the selected row"
	)
	screen.handle_touch(
		GameScreen1990Script.ROSTER_CANCEL_RECT.get_center(), false
	)
	_check(not flow.roster_open, "1990 Cancel closes the roster")
	# Scrollbar: o polegar branco acompanha o índice (probe39/probe40).
	_check(
		GameScreen1990Script.roster_scrollbar_top(0, 17) == 59
			and GameScreen1990Script.roster_scrollbar_top(11, 17) == 121
			and GameScreen1990Script.roster_scrollbar_top(16, 17) == 148,
		"1990 roster scrollbar thumb follows the selected index"
	)

	# Mouse fiel: clique na barra não abre menu e clique no item só fecha
	# (probe39/m01..m11, probe40/i00..i03). O toque mantém a adaptação.
	screen.handle_touch(Vector2(22, 5), false)
	_check(screen.get_menu_open() == "", "1990 mouse click on the bar does not open a menu")
	screen.handle_touch(Vector2(22, 5), true)
	_check(screen.get_menu_open() == "game", "1990 touch on the bar opens the Game menu")
	screen.handle_touch(Vector2(60, 18), false)
	_check(
		screen.get_menu_open() == "" and screen.get_menu_dialog() == "",
		"1990 mouse click on a dropdown item only closes the menu"
	)

	screen.free()


## Item 21 (viagem): DEPART desenha a lista de destinos do fluxo e o mapa
## 1003; Up/Down movem o foco, Return viaja (relógio/cidade) e Esc fecha.
func _test_ui_1990_travel(pack: ResourcePack1990Script) -> void:
	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 travel screen boots into the city")
		return
	var flow: FlowScript = screen.get_flow()
	var origin_stem: String = flow.city_stem
	var origin_time: String = flow.get_header_time_text()
	var connections: Array = flow.get_connections()
	_check(connections.size() > 0, "1990 travel has destinations from the flow")

	# Fórmula 1990 provada em FUN_0000_ecc2 (0xecc2): o bloco `map` da cidade
	# origem/destino vira `city.map_a/map_b` no CaseEngine, e as horas são
	# min((|dx|+|dy|+1)/40 + 2, 7).
	var origin_city: Dictionary = pack.find_city(int(origin_stem))
	var origin_map: Dictionary = {}
	if typeof(origin_city.get("map", {})) == TYPE_DICTIONARY:
		origin_map = origin_city.get("map", {}) as Dictionary
	_check(not origin_map.is_empty(), "1990 travel reads the origin map point")
	var hours_match: bool = true
	var hours_in_range: bool = true
	for connection_value: Variant in connections:
		var connection: Dictionary = connection_value as Dictionary
		var target_city: Dictionary = pack.find_city(int(str(connection.get("stem", ""))))
		var target_map: Dictionary = {}
		if typeof(target_city.get("map", {})) == TYPE_DICTIONARY:
			target_map = target_city.get("map", {}) as Dictionary
		var delta: int = absi(int(target_map.get("x", 0)) - int(origin_map.get("x", 0)))
		delta += absi(int(target_map.get("y", 0)) - int(origin_map.get("y", 0)))
		var expected: int = mini((delta + 1) / 40 + 2, 7)
		var hours: int = int(connection.get("hours", -1))
		if hours != expected:
			hours_match = false
		if hours < 2 or hours > 7:
			hours_in_range = false
	_check(hours_match, "1990 travel hours follow min((delta+1)/40+2, 7)")
	_check(hours_in_range, "1990 travel hours stay within 2..7")

	# Geometria medida em probe9/03_depart (3 destinos) e BMP CARMEN10 (4).
	_check(
		GameScreen1990Script.TRAVEL_BOX_TOP == 28
			and GameScreen1990Script.TRAVEL_FIRST_BAR_TOP == 31
			and GameScreen1990Script.TRAVEL_LINE_STEP == 11,
		"1990 travel list matches the capture geometry"
	)
	_check(
		GameScreen1990Script.travel_box_rect(3) == Rect2(8, 28, 128, 39)
			and GameScreen1990Script.travel_box_rect(4) == Rect2(8, 28, 128, 50)
			and GameScreen1990Script.travel_interior_rect(3)
				== Rect2(10, 30, 124, 35),
		"1990 travel box grows 11 px per destination (3 and 4)"
	)
	_check(
		GameScreen1990Script.travel_bar_rect(0) == Rect2(11, 31, 122, 11)
			and GameScreen1990Script.travel_bar_rect(2) == Rect2(11, 53, 122, 11),
		"1990 destination focus bar matches probe9/03_depart"
	)
	_check(
		GameScreen1990Script.map_marker_rect(Vector2i(152, 24))
			== Rect2(150, 22, 4, 4),
		"1990 map marker sits at the city point (x-2,y-2)"
	)
	_check(
		GameScreen1990Script.map_label_origin(Vector2i(152, 24), 24)
			== Vector2i(156, 21),
		"1990 map label offset is (+4,-3) as in Paris"
	)
	_check(
		GameScreen1990Script.map_label_origin(Vector2i(272, 71), 62)
			== Vector2i(207, 68),
		"1990 map label flips left before the right edge (Port Moresby)"
	)

	# DEPART: o foco padrão é ?; SEE e DEPART ficam à esquerda.
	_press_screen(screen, KEY_LEFT)
	_press_screen(screen, KEY_LEFT)
	_check(screen.get_focus_index() == 0, "1990 travel test focuses SEE")
	_press_screen(screen, KEY_RIGHT)
	_check(screen.get_focus_index() == 1, "1990 travel test focuses DEPART")
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "1990 DEPART opens the travel screen")
	_check(screen.get_city_overlay() == "travel", "1990 travel is a city overlay")
	_check(screen.get_last_action() == &"travel", "1990 travel registers the action")
	_check(screen.get_state() == 3, "1990 travel keeps the city state")
	_check(flow.travel_index == 0, "1990 travel starts on the first destination")
	_check(
		flow.get_travel_count() == connections.size()
			and flow.get_travel_entries().size() == connections.size(),
		"1990 travel lists the flow connections"
	)
	var first: Dictionary = connections[0] as Dictionary
	_check(
		str((flow.get_travel_entries()[0] as Dictionary).get("stem", ""))
			== str(first.get("stem", ""))
			and str((flow.get_travel_entries()[0] as Dictionary).get("name", ""))
				== str(first.get("name", "")),
		"1990 travel entries keep the flow destination data"
	)
	var first_stem: String = str(first.get("stem", ""))

	# Foco e fechamento.
	_press_screen(screen, KEY_DOWN)
	_check(flow.travel_index == 1, "1990 Down moves the travel focus")
	_press_screen(screen, KEY_UP)
	_check(flow.travel_index == 0, "1990 Up moves the travel focus")
	_press_screen(screen, KEY_ESCAPE)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_last_action() == &"travel_close",
		"1990 Esc closes the travel screen"
	)

	# Confirma o primeiro destino: cidade, descrição e relógio mudam.
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "1990 DEPART reopens the travel screen")
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.CITY_MENU, "1990 Return confirms the destination")
	_check(
		screen.get_last_action() == &"travel_confirm",
		"1990 travel confirm registers the action"
	)
	_check(flow.city_stem == first_stem, "1990 travel moves to the chosen destination")
	_check(flow.city_stem != origin_stem, "1990 travel changes the city")
	_check(screen.get_city_id() == int(first_stem), "1990 city hub follows the destination")
	_check(
		flow.get_header_time_text() != origin_time,
		"1990 travel advances the clock through the flow"
	)
	_check(
		not (pack.find_city(int(flow.city_stem)).get("map", {}) as Dictionary).is_empty(),
		"1990 destination city keeps its map point"
	)

	# Clique numa linha: escolhe e viaja (§4.1).
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "1990 travel opens for the click")
	var next_connections: Array = flow.get_connections()
	var click_index: int = mini(1, next_connections.size() - 1)
	var click_stem: String = str(
		(next_connections[click_index] as Dictionary).get("stem", "")
	)
	screen.handle_touch(Vector2(72, 30 + 11 * click_index + 5), false)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_last_action() == &"travel_confirm",
		"1990 clicking a destination line travels"
	)
	_check(flow.city_stem == click_stem, "1990 clicked destination is confirmed")

	screen.free()


## Item 21 (mandado): o CRIME abre o computador in-place, seis linhas com
## SEX..VEHICLE + COMPUTE, Return troca o valor e COMPUTE devolve a mensagem
## 1990 do fluxo; Esc fecha. Left/Right não são implementados (G7).
func _test_ui_1990_warrant(pack: ResourcePack1990Script) -> void:
	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 warrant screen boots into the city")
		return
	var flow: FlowScript = screen.get_flow()
	_check(pack.has_computer_strings(), "1990 pack carries the CRIME strings")
	_check(
		pack.find_computer_string("ready") == "READY."
			and pack.find_computer_string("compute") == "COMPUTE"
			and pack.find_computer_string("vehicle") == "VEHICLE",
		"1990 CRIME strings come from the EXE block"
	)
	_check(screen.get_computer_string("sex") == "SEX", "1990 shell reads the CRIME strings")

	# O programa 1990 troca AUTO por VEHICLE e as mensagens do mandado.
	var classic_pack: ResourcePackScript = _load_f5_pack()
	if classic_pack != null and classic_pack.has_program_data():
		var classic: Dictionary = classic_pack.load_program_data()
		_check(
			str((classic.get("warrant_labels", []) as Array)[4]) == "AUTO",
			"1986 keeps the AUTO warrant label"
		)
		_check(
			not classic.has("warrant_one_template"),
			"1986 program has no 1990 warrant template"
		)
		var program: Dictionary = GameScreen1990Script.extend_program_1990(
			classic.duplicate(true),
			pack.get_locations(),
			pack.get_clue_strings(),
			pack.get_computer_strings()
		)
		var labels: Array = program.get("warrant_labels", []) as Array
		_check(
			labels == ["SEX", "HOBBY", "HAIR", "FEATURE", "VEHICLE"],
			"1990 warrant labels are SEX..VEHICLE"
		)
		var warrant_strings: Dictionary = program.get("strings", {}) as Dictionary
		_check(
			str(warrant_strings.get("warrant_eliminated", ""))
				== (
					"The information provided eliminates all possible suspects."
					+ "\r\rNo warrant has been issued.\r"
				),
			"1990 eliminated message keeps both sentences"
		)
		_check(
			str(warrant_strings.get("warrant_wait", "")) == "Wait...\r",
			"1990 wait message"
		)
		_check(
			str(warrant_strings.get("warrant_suspects", "")) == "Suspects:",
			"1990 suspects header"
		)
		_check(
			str(warrant_strings.get("warrant_one_template", ""))
				== (
					"Suspect:\r%s\r\rYou now have a warrant to arrest %s."
					+ "\r"
				),
			"1990 warrant template repeats the suspect name"
		)
		_check(
			str(program.get("warrant_style", "")) == "1990",
			"1990 program marks the warrant style"
		)

	# Geometria do formulário (probe14/08 e 10_warrant).
	_check(
		GameScreen1990Script.warrant_row_top(0) == 24
			and GameScreen1990Script.warrant_row_top(4) == 68
			and GameScreen1990Script.warrant_row_top(5) == 90,
		"1990 form rows are 24+11i with COMPUTE at 90"
	)
	_check(
		GameScreen1990Script.warrant_bar_rect(0) == Rect2(170, 23, 126, 11)
			and GameScreen1990Script.warrant_bar_rect(5) == Rect2(170, 89, 126, 11),
		"1990 focus bar geometry matches the captures"
	)

	# CRIME: foco padrão ? -> direita chega em CRIME.
	_press_screen(screen, KEY_RIGHT)
	_check(screen.get_focus_index() == 3, "1990 warrant test focuses CRIME")
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.WARRANT, "1990 CRIME opens the computer")
	_check(screen.get_city_overlay() == "warrant", "1990 computer is a city overlay")
	_check(screen.get_last_action() == &"warrant", "1990 CRIME registers the action")
	_check(screen.get_state() == 3, "1990 computer keeps the city state")
	_check(flow.warrant_field_index == 0, "1990 computer starts on SEX")
	var labels_now: Array = []
	for index: int in range(5):
		labels_now.append(flow.get_warrant_field_label(index))
	_check(labels_now == ["SEX", "HOBBY", "HAIR", "FEATURE", "VEHICLE"], "1990 form labels are 1990")

	# Seis linhas: cinco Downs chegam em COMPUTE e o sexto volta a SEX.
	for _step: int in range(5):
		_press_screen(screen, KEY_DOWN)
	_check(flow.warrant_field_index == 5, "1990 Down reaches COMPUTE in five steps")
	_press_screen(screen, KEY_DOWN)
	_check(flow.warrant_field_index == 0, "1990 Down wraps back to SEX")
	_press_screen(screen, KEY_UP)
	_check(flow.warrant_field_index == 5, "1990 Up wraps back to COMPUTE")
	# No COMPUTE (linha 6) Left/Right não há valor para trocar: o formulário
	# fica parado. Nos atributos elas percorrem os valores (G7, abaixo).
	_press_screen(screen, KEY_LEFT)
	_press_screen(screen, KEY_RIGHT)
	_check(
		flow.warrant_field_index == 5,
		"1990 Left/Right on COMPUTE leave the form alone"
	)

	# Return num atributo troca o valor (probe14: HAIR -> brown). O foco está
	# em COMPUTE; três Downs passam por SEX e HOBBY até HAIR.
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_check(flow.warrant_field_index == 2, "1990 focus reaches HAIR")
	_check(flow.get_warrant_field_text(2) == "", "1990 HAIR starts empty")
	_press_screen(screen, KEY_ENTER)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 Return on HAIR sets brown")
	_check(
		flow.screen == FlowScript.Screen.WARRANT
			and screen.get_last_action() == &"warrant_field",
		"1990 changing a field stays in the computer"
	)
	# G7 (`probe39/w03..w08`): Left/Right andam os valores do atributo focado,
	# no mesmo ciclo do `warrant_change`: brown -> vazio -> brown -> blond.
	_press_screen(screen, KEY_LEFT)
	_check(flow.get_warrant_field_text(2) == "", "1990 Left clears the HAIR value")
	_press_screen(screen, KEY_RIGHT)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 Right restores brown")
	_press_screen(screen, KEY_RIGHT)
	_check(flow.get_warrant_field_text(2) == "blond", "1990 Right advances to blond")
	_press_screen(screen, KEY_LEFT)
	_check(flow.get_warrant_field_text(2) == "brown", "1990 Left goes back to brown")
	_check(
		flow.warrant_field_index == 2
			and screen.get_last_action() == &"warrant_field",
		"1990 Left/Right keep the HAIR focus and register the action"
	)
	_check(flow.warrant_message.is_empty(), "1990 changing a field does not compute")

	# COMPUTE devolve a mensagem 1990 do fluxo e o papel começa em READY.
	for _step: int in range(3):
		_press_screen(screen, KEY_DOWN)
	_check(flow.warrant_field_index == 5, "1990 focus reaches COMPUTE")
	_press_screen(screen, KEY_ENTER)
	_check(screen.get_last_action() == &"warrant_compute", "1990 COMPUTE registers the action")
	_check(not flow.warrant_message.is_empty(), "1990 COMPUTE returns a message")
	var message: String = flow.warrant_message
	_check(
		message.contains("No warrant has been issued.")
			or (
				message.contains("You now have a warrant to arrest ")
					and not message.contains("warrant to arrest:\r")
			)
			or (
				message.contains("Suspects:\r")
					and not message.contains("Suspects:\r\r")
			),
		"1990 warrant message uses the 1990 strings"
	)
	_check(
		not message.contains(String.chr(0xB8)),
		"1990 warrant message has no 1986 pause byte"
	)
	var transcript: Array = screen.get_warrant_transcript_lines()
	_check(
		not transcript.is_empty() and str(transcript[0]) == "READY.",
		"1990 printer transcript starts with READY."
	)
	_check(transcript.size() > 1, "1990 printer transcript shows the result")

	# Esc fecha; reabrir limpa o resultado e volta ao SEX.
	_press_screen(screen, KEY_ESCAPE)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_last_action() == &"warrant_close",
		"1990 Esc closes the computer"
	)
	_press_screen(screen, KEY_ENTER)
	_check(
		flow.screen == FlowScript.Screen.WARRANT
			and flow.warrant_message == ""
			and flow.warrant_field_index == 0,
		"1990 reopening the computer clears the result and focus"
	)

	# Clique: foca uma linha e COMPUTE executa (§4.1).
	screen.handle_touch(Vector2(200, 51), false)
	_check(
		flow.warrant_field_index == 2 and screen.get_last_action() == &"warrant_focus",
		"1990 clicking HAIR focuses the field"
	)
	screen.handle_touch(Vector2(200, 94), false)
	_check(
		screen.get_last_action() == &"warrant_compute"
			and not flow.warrant_message.is_empty(),
		"1990 clicking COMPUTE computes the warrant"
	)

	# E001 mede 250 draws por COMPUTE (125 iteracoes de rng(4)+rng(0xF)).
	var saved_rng_state: int = flow.engine.rng.get_state()
	var expected_rng: Lcg32Script = Lcg32Script.new(0x12345678)
	for _frame: int in range(EngineScript.WARRANT_WAIT_FRAMES_1990):
		expected_rng.next_int(0, 4)
		expected_rng.next_int(0, 15)
	flow.engine.rng.set_state(0x12345678)
	flow.engine.compute_warrant()
	_check(
		flow.engine.rng.get_state() == expected_rng.get_state(),
		"1990 COMPUTE consumes 250 E001 draws (125 frames)"
	)
	flow.engine.rng.set_state(saved_rng_state)

	# O botão CRIME também fecha a tela (§3.8).
	_press_screen(screen, KEY_ENTER)
	_check(flow.screen == FlowScript.Screen.WARRANT, "1990 CRIME reopens the computer")
	screen.handle_touch(Vector2(298, 182), false)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_last_action() == &"warrant_close",
		"1990 clicking CRIME closes the computer"
	)

	screen.free()


## Item 22/23: menu Acme (roster/Hall), dropdown Dossiers, card do vilão e
## desfecho/próximo caso. O card do dossiê foi medido em `probe19/01_card` e
## `probe20/01_card` (G4); a geometria e os oito campos vêm do EXE 1990. O que
## continua sem captura (navegação do roster e layout do desfecho) fica
## documentado como lacuna.
func _test_ui_1990_modals(pack: ResourcePack1990Script) -> void:
	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 modals boot into the city")
		return
	var flow: FlowScript = screen.get_flow()

	# Geometria medida na captura do roster (probe14/05_hall).
	_check(
		GameScreen1990Script.ROSTER_INNER == Rect2(10, 28, 300, 156)
			and GameScreen1990Script.ROSTER_TITLE_BAR == Rect2(11, 29, 298, 9)
			and GameScreen1990Script.ROSTER_LIST_FIRST_TOP == 53
			and GameScreen1990Script.ROSTER_ROW_STEP == 11
			and GameScreen1990Script.ROSTER_SELECTION == Rect2(14, 51, 276, 12),
		"1990 roster matches the captured modal geometry"
	)
	_check(
		GameScreen1990Script.ROSTER_DELETE_RECT == Rect2(110, 167, 96, 13)
			and GameScreen1990Script.ROSTER_CANCEL_RECT == Rect2(210, 167, 96, 13),
		"1990 roster Delete/Cancel buttons match the capture"
	)
	# Hall populado (probe16/04_hall.png): o 3001 é recortado em 250 px e os
	# nomes usam a fonte small, com colunas centradas em 114/214 e passo 6.
	_check(
		GameScreen1990Script.HALL_FRAME == Rect2(35, 30, 250, 150)
			and GameScreen1990Script.HALL_TITLE_BAR == Rect2(36, 19, 248, 9)
			and GameScreen1990Script.HALL_LEFT_CENTER_X == 114
			and GameScreen1990Script.HALL_RIGHT_CENTER_X == 214
			and GameScreen1990Script.HALL_ROW_FIRST_TOP == 76
			and GameScreen1990Script.HALL_ROW_STEP == 6
			and GameScreen1990Script.HALL_CANCEL_RECT == Rect2(185, 163, 96, 13),
		"1990 Hall matches the captured modal geometry (probe16)"
	)
	_check(
		GameScreen1990Script.MENU_RECTS.get("dossiers", Rect2()) == Rect2(126, 11, 113, 112)
			and GameScreen1990Script.DOSSIER_NAMES.size() == 10,
		"1990 Dossiers dropdown is the captured 10-villain list"
	)
	_check(
		GameScreen1990Script.DOSSIER_PANEL == Rect2(21, 48, 274, 139)
			and GameScreen1990Script.DOSSIER_TITLE_TAB == Rect2(166, 36, 110, 12)
			and GameScreen1990Script.DOSSIER_PORTRAIT == Rect2(31, 58, 64, 76)
			and GameScreen1990Script.DOSSIER_FIELD_TOPS
				== [58, 70, 82, 106, 118, 130, 142, 166]
			and GameScreen1990Script.DOSSIER_WRAP_RIGHT == 294
			and GameScreen1990Script.dossier_field_x(0) == 107
			and GameScreen1990Script.dossier_field_x(6) == 31,
		"1990 dossier card matches the captured panel, portrait and fields"
	)
	_check(
		flow.get_suspect_count() == 10
			and str(flow.get_suspect_record(0).get("name", "")) == "Carmen Sandiego"
			and flow.get_warrant_option(1, 0) == "tennis",
		"1990 dossiers read the suspect table and warrant option values"
	)

	# Roster: o menu abre sem item focado (probe14/01_acme) e Down destaca.
	flow.roster.clear()
	for index: int in range(3):
		flow.roster.append({"name": "DET%d" % index, "solved": index})
	var alt_a: InputEventKey = InputEventKey.new()
	alt_a.keycode = KEY_A
	alt_a.alt_pressed = true
	alt_a.pressed = true
	screen.handle_key(alt_a)
	_check(
		screen.get_menu_open() == "acme" and screen.get_menu_index() == -1,
		"1990 Acme menu opens without a focused item"
	)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(flow.roster_open, "1990 Acme -> Detective Roster opens the roster")
	_check(screen.get_last_action() == &"roster", "1990 roster registers the action")
	var roster_lines: Array = flow.get_roster_lines()
	_check(
		roster_lines.size() == 3
			and str((roster_lines[1] as Dictionary).get("name", "")) == "DET1",
		"1990 roster reads the flow name/rank/cases lines"
	)
	_press_screen(screen, KEY_ESCAPE)
	_check(
		not flow.roster_open and screen.get_last_action() == &"roster_close",
		"1990 Esc closes the roster"
	)

	# Cancel do roster pelo clique (o Delete fica `[unk]`, G7).
	flow.open_roster()
	screen.handle_touch(
		GameScreen1990Script.ROSTER_CANCEL_RECT.get_center(), false
	)
	_check(not flow.roster_open, "1990 clicking Cancel closes the roster")

	# Hall: abre pelo segundo item e fecha só com Esc ou clique no Cancel.
	screen.handle_key(alt_a)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(flow.hall_of_fame_open, "1990 Acme -> Hall of Fame opens the Hall")
	_check(screen.get_last_action() == &"hall", "1990 Hall registers the action")
	_check(flow.get_hall_of_fame_lines().is_empty(), "1990 Hall starts empty")
	# Hall populado da captura: Ben, zygy, Hana e Hannah, na ordem por coluna
	# (0 esquerda/linha 0, 1 direita/linha 0, 2 esquerda/linha 1, …). A fonte
	# small desenha as minúsculas como maiúsculas e centraliza com divisão
	# inteira, o que fixa os x medidos (106/203 e 104/198).
	flow.hall_of_fame = [
		{"name": "Ben", "solved": 0},
		{"name": "zygy", "solved": 1},
		{"name": "Hana", "solved": 2},
		{"name": "Hannah", "solved": 3},
	]
	_check(
		flow.get_hall_of_fame_lines() == PackedStringArray(["Ben", "zygy", "Hana", "Hannah"]),
		"1990 Hall reads the populated entries in order"
	)
	_check(
		screen.get_hall_name_position(0, "Ben") == Vector2(106, 76)
			and screen.get_hall_name_position(1, "zygy") == Vector2(203, 76)
			and screen.get_hall_name_position(2, "Hana") == Vector2(104, 82)
			and screen.get_hall_name_position(3, "Hannah") == Vector2(198, 82),
		"1990 Hall names use the captured columns, rows and small-font metrics"
	)
	# O Hall 1990 não fecha com qualquer tecla: Space, Return e clique no
	# painel são ignorados (probe16/06, probe17/02, probe18).
	_press_screen(screen, KEY_SPACE)
	_press_screen(screen, KEY_ENTER)
	_check(flow.hall_of_fame_open, "1990 Space/Return do not close the Hall")
	screen.handle_touch(Vector2(160, 100), false)
	_check(flow.hall_of_fame_open, "1990 clicking the Hall panel does not close it")
	_press_screen(screen, KEY_ESCAPE)
	_check(
		not flow.hall_of_fame_open and screen.get_last_action() == &"hall_close",
		"1990 Esc closes the Hall"
	)
	# Reabre e fecha pelo botão Cancel (probe18/08).
	flow.open_hall_of_fame()
	screen.handle_touch(GameScreen1990Script.HALL_CANCEL_RECT.get_center(), false)
	_check(not flow.hall_of_fame_open, "1990 clicking Cancel closes the Hall")

	# Dossiers: dropdown com os 10 nomes e card do primeiro/último vilão.
	var alt_d: InputEventKey = InputEventKey.new()
	alt_d.keycode = KEY_D
	alt_d.alt_pressed = true
	alt_d.pressed = true
	screen.handle_key(alt_d)
	_check(screen.get_menu_open() == "dossiers", "1990 Alt+D opens the Dossiers dropdown")
	var items: Array = GameScreen1990Script.DOSSIER_NAMES
	_check(
		items.size() == 10
			and str(items[0]) == "Carmen Sandiego"
			and str(items[9]) == "Katherine Drib",
		"1990 Dossiers lists the captured villains in order"
	)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.is_dossier_open()
			and screen.get_dossier_name() == "Carmen Sandiego"
			and screen.get_dossier_portrait_id() == 1301,
		"1990 selecting a Dossiers item opens villain 1301"
	)
	_check(
		str(screen.get_dossier_record().get("occupation", ""))
			== "Former spy for the Intelligence Service of Monaco",
		"1990 dossier card reads the 1990 record, not the 1986 warrant"
	)
	_check(
		screen.get_dossier_value_lines(2)
			== PackedStringArray([
				"Former spy for the", "Intelligence Service of Monaco"
			]),
		"1990 dossier Occupation wraps like probe19/01_card"
	)
	_check(
		screen.get_dossier_value_lines(6)
			== PackedStringArray([
				"Never appears in public without her ruby", "necklace."
			]),
		"1990 dossier Feature wraps like probe19/01_card"
	)
	_check(
		screen.get_dossier_value_lines(7)
			== PackedStringArray(["Great fondness for tacos."]),
		"1990 dossier Other stays on one line like probe19/01_card"
	)
	_check(
		screen.get_dossier_name() == "Carmen Sandiego"
			and screen.get_dossier_name().to_upper() == "CARMEN SANDIEGO",
		"1990 dossier title uses the short menu name in uppercase"
	)
	_press_screen(screen, KEY_ESCAPE)
	_check(
		not screen.is_dossier_open()
			and screen.get_last_action() == &"dossier_close",
		"1990 Esc closes the dossier card"
	)
	screen.handle_key(alt_d)
	for _step: int in range(10):
		_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_dossier_name() == "Katherine Drib"
			and screen.get_dossier_portrait_id() == 1310,
		"1990 Dossiers reaches villain 1310"
	)
	_check(
		screen.get_dossier_value_lines(0)
			== PackedStringArray(['Katherine "Boom-Boom" Drib'])
			and screen.get_dossier_name() == "Katherine Drib",
		"1990 dossier Katherine keeps the full Name and the short title"
	)
	_check(
		screen.get_dossier_value_lines(7)
			== PackedStringArray([
				"Gourmet seafood cook; fascinated with health", "and fitness."
			]),
		"1990 dossier Katherine's Other wraps like probe20/10_card"
	)
	_press_screen(screen, KEY_ESCAPE)

	# O card fecha com qualquer tecla ou clique (`probe21`), não só Esc.
	screen.handle_key(alt_d)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(screen.is_dossier_open(), "1990 reopens the dossier for the close test")
	_press_screen(screen, KEY_X)
	_check(
		not screen.is_dossier_open()
			and screen.get_last_action() == &"dossier_close",
		"1990 any key closes the dossier card (probe21)"
	)
	screen.handle_key(alt_d)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	screen.handle_touch(Vector2(160, 100), false)
	_check(
		not screen.is_dossier_open()
			and screen.get_last_action() == &"dossier_close",
		"1990 any click closes the dossier card (probe21)"
	)

	# Desfecho: persegue o suspeito, investiga o esconderijo e avança as páginas
	# até a pergunta do próximo caso; N volta ao título sem travar.
	_check(_f6_flow_chase_1990(flow), "1990 outcome test reaches the suspect city")
	_check(flow.city_menu_activate(2) == "map", "1990 outcome test opens the locations")
	# O caso só termina em SUCCESS com mandado pelo suspeito certo; o teste
	# emite o mandado direto no motor (o caminho do CRIME já tem teste próprio).
	flow.engine.warrant_suspect_index = flow.engine.suspect_index
	for location: int in range(1, flow.get_clue_count() + 1):
		flow.city_menu_activate(2)
		flow.map_index = location - 1
		flow.map_confirm()
		if flow.engine.finished:
			break
	_check(
		flow.screen == FlowScript.Screen.OUTCOME
			and flow.engine.outcome == EngineScript.Outcome.SUCCESS,
		"1990 arrest enters the outcome screen"
	)
	_check(flow.get_outcome_page_count() > 0, "1990 outcome has pages")
	_check(
		flow.get_outcome_page_text() != "",
		"1990 outcome exposes the current page text"
	)
	_check(flow.outcome_is_1990(), "1990 outcome uses the EXE transcript")
	_check(
		flow.get_outcome_1990_blocks().size() >= 3,
		"1990 outcome has the ordered EXE blocks"
	)
	screen.call("advance_outcome_print", 0.1)
	_check(
		flow.screen == FlowScript.Screen.OUTCOME
			and not flow.is_outcome_prompt_ready(),
		"1990 paper printing starts without a key"
	)
	screen.handle_touch(Vector2(160, 100), false)
	_check(
		flow.screen == FlowScript.Screen.NEXT_CASE
			and flow.is_outcome_prompt_ready(),
		"1990 click skips the print and shows the next-case prompt"
	)
	var guard: int = 0
	while flow.screen == FlowScript.Screen.OUTCOME and guard < 12:
		guard += 1
		_press_screen(screen, KEY_SPACE)
	_check(flow.screen == FlowScript.Screen.NEXT_CASE, "1990 outcome advances to next case")
	_press_screen(screen, KEY_N)
	_check(
		screen.get_state() == GameScreen1990Script.State.SPLASH
			and flow.state == FlowScript.State.TITLE,
		"1990 N on the next-case prompt restarts the attract on the splash"
	)

	# Textos e ordem de cada ramo do epílogo 1990, direto do
	# `outcome_strings.json` extraído do EXE. O contexto é sintético, mas os
	# templates e as palavras One..Ten vêm do pack.
	var outcome_strings: Dictionary = {}
	for key_value: Variant in pack.get_outcome_strings().keys():
		var key: String = str(key_value)
		outcome_strings["outcome_" + key] = pack.find_outcome_string(key)
	var rank_levels: Array = GameScreen1990Script._rank_levels_from_thresholds(
		pack.get_rank_thresholds()
	)
	_check(
		rank_levels.size() == 31
			and int(rank_levels[0]) == 1
			and int(rank_levels[1]) == 2
			and int(rank_levels[4]) == 2
			and int(rank_levels[5]) == 3
			and int(rank_levels[11]) == 3
			and int(rank_levels[12]) == 4
			and int(rank_levels[20]) == 5,
		"1990 rank thresholds expand to the per-case rank levels"
	)
	var outcome_context: Dictionary = {
		"suspect": "Lady Agatha",
		"warrant_suspect": "Scar Graynolt",
		"city": "Cairo",
		"item": "the golden scarab",
		"detective": "probe",
		"rank": "Rookie",
		"count_word": "Three",
		"case_word": "cases",
		"promoted": false,
	}
	var timeout_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.TIMEOUT, outcome_strings, outcome_context
	)
	_check(
		timeout_blocks.size() == 3
			and str((timeout_blocks[0] as Dictionary).get("text", ""))
				== "Message from Interpol:"
			and str((timeout_blocks[1] as Dictionary).get("text", ""))
				== "Bad news..."
			and str((timeout_blocks[2] as Dictionary).get("text", ""))
				== "We've just received word that Lady Agatha slipped through "
				+ "your fingers because your investigation took too long!",
		"1990 timeout transcript has the EXE lines and suspect"
	)
	_check(
		float((timeout_blocks[0] as Dictionary).get("delay", -1.0)) == 0.0
			and float((timeout_blocks[1] as Dictionary).get("delay", -1.0)) == 2.0
			and float((timeout_blocks[2] as Dictionary).get("delay", -1.0)) == 1.0,
		"1990 timeout pauses match the burst (2 s / 1 s)"
	)
	var no_warrant_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.NO_WARRANT, outcome_strings, outcome_context
	)
	_check(
		no_warrant_blocks.size() == 4
			and str((no_warrant_blocks[0] as Dictionary).get("text", ""))
				!= "There goes\rthe suspect!"
			and str((no_warrant_blocks[1] as Dictionary).get("text", ""))
				== "You have caught up with Lady Agatha."
			and str((no_warrant_blocks[3] as Dictionary).get("text", ""))
				== "It looks like Carmen's gang has gotten away with another "
				+ "caper!",
		"1990 no-warrant transcript follows the EXE order"
	)
	var wrong_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.WRONG_SUSPECT, outcome_strings, outcome_context
	)
	_check(
		wrong_blocks.size() == 5
			and str((wrong_blocks[1] as Dictionary).get("text", ""))
				== "You have trailed Lady Agatha correctly."
			and str((wrong_blocks[2] as Dictionary).get("text", ""))
				== "Unfortunately, you have a warrant for Scar Graynolt."
			and str((wrong_blocks[4] as Dictionary).get("text", ""))
				== "We hope you do better on your next case.",
		"1990 wrong-suspect transcript follows the EXE order"
	)
	var success_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.SUCCESS, outcome_strings, outcome_context
	)
	_check(
		success_blocks.size() == 5
			and str((success_blocks[0] as Dictionary).get("text", ""))
				== "Thanks to your help, the Cairo police have apprehended "
				+ "Lady Agatha."
			and str((success_blocks[1] as Dictionary).get("text", ""))
				== "Lady Agatha had the loot, the golden scarab, which will be "
				+ "returned to the grateful residents of Cairo."
			and str((success_blocks[3] as Dictionary).get("text", ""))
				== "Your success will be noted on your record."
			and str((success_blocks[4] as Dictionary).get("text", ""))
				== "Three more cases until your next promotion.",
		"1990 success transcript (no promotion) follows the EXE order"
	)
	var promoted_context: Dictionary = outcome_context.duplicate(true)
	promoted_context["promoted"] = true
	var promoted_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.SUCCESS, outcome_strings, promoted_context
	)
	_check(
		promoted_blocks.size() == 6
			and str((promoted_blocks[3] as Dictionary).get("text", ""))
				== "Good job, probe, you have earned a promotion."
			and str((promoted_blocks[4] as Dictionary).get("text", ""))
				== "Your new rank is: Rookie."
			and str((promoted_blocks[5] as Dictionary).get("text", ""))
				== "Three more cases until your next promotion.",
		"1990 promotion transcript adds the rank page"
	)
	var carmen_blocks: Array = FlowScript.build_outcome_1990_blocks(
		EngineScript.Outcome.CARMEN, outcome_strings, outcome_context
	)
	_check(
		carmen_blocks.size() == 3
			and str((carmen_blocks[0] as Dictionary).get("text", ""))
				== "Fantastic!"
			and str((carmen_blocks[1] as Dictionary).get("text", ""))
				== "You have successfully arrested the ring-leader, Carmen "
				+ "Sandiego, and sent her to jail for good!"
			and str((carmen_blocks[2] as Dictionary).get("text", ""))
				== "Congratulations, your name will go into the Interpol Hall "
				+ "of Fame!",
		"1990 Carmen transcript has the Hall message"
	)

	screen.free()


## Item 14 (G6): Options > Sound/Joystick. O check e o diálogo foram medidos em
## `probe35`, as teclas/clique em `probe36`/`probe37` e a ausência de
## persistência em `ACME.DAT`/`DESKTOPD.CFG` em `probe37`. O teste usa um
## `SoundBoard` real em headless (nenhum áudio toca) e confere o flag.
func _test_ui_1990_options(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_options")

	_check(pack.has_options_strings(), "1990 Options strings are indexed")
	_check(
		int(pack.get_counts().get("options_strings", -1)) == 5,
		"1990 Options string count is 5"
	)
	_check(
		pack.find_options_string("options") == "Options",
		"1990 Options label comes from the EXE"
	)
	_check(
		pack.find_options_string("sound") == "Sound"
			and pack.find_options_string("joystick") == "Joystick",
		"1990 Sound/Joystick labels come from the EXE"
	)
	_check(
		pack.find_options_string("joystick_error")
			== "Joystick improperly centered or not present.",
		"1990 joystick message comes from the EXE"
	)
	_check(
		pack.find_options_string("ok") == "Ok",
		"1990 joystick Ok label comes from the EXE"
	)
	_check(
		GameScreen1990Script.JOYSTICK_DIALOG_FRAME == Rect2(79, 49, 162, 47)
			and GameScreen1990Script.JOYSTICK_OK_RECT == Rect2(180, 78, 56, 13)
			and GameScreen1990Script.CHECK_GLYPH == 0x80,
		"1990 joystick dialog and check geometry match probe35"
	)
	var body_font: Font1990Script = Font1990Script.new()
	body_font.load_font(pack.find_font("body"))
	_check(
		body_font.has_glyph(GameScreen1990Script.CHECK_GLYPH),
		"1990 body font carries the check glyph 0x80"
	)
	_check(
		body_font.advance_of_char(String.chr(GameScreen1990Script.CHECK_GLYPH)) == 8,
		"1990 check glyph advances 8 px like the capture"
	)

	var screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(screen.setup(pack, false), "1990 Options screen boots")
	var board: SoundBoardScript = SoundBoardScript.new()
	screen.set_sound_board(board)
	_check(
		screen.get_sound_enabled(),
		"1990 Sound starts enabled (check present at boot)"
	)
	_check(
		not board.enabled and not board.unlocked,
		"1990 SoundBoard stays muted until the first interaction"
	)

	# Options aberto sem item destacado, como os outros dropdowns.
	screen.handle_key(_alt_key(KEY_O))
	_check(screen.get_menu_open() == "options", "1990 Alt+O opens Options")
	_check(screen.get_menu_index() == -1, "1990 Options opens with no focus")
	var items: Array = screen.get_menu_items()
	_check(
		items == ["Sound", "Joystick"],
		"1990 Options lists Sound then Joystick"
	)

	# Sound alterna de verdade e o board acompanha.
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_menu_index() == 0, "1990 Down focuses Sound")
	_press_screen(screen, KEY_ENTER)
	_check(
		not screen.get_sound_enabled()
			and not board.enabled
			and board.unlocked
			and screen.get_last_action() == &"sound_off",
		"1990 Sound off mutes the 1990 SoundBoard"
	)
	_check(screen.get_menu_open() == "", "1990 choosing Sound closes Options")
	_press_screen(screen, KEY_ENTER)
	_check(screen.get_state() == 1, "1990 title advances to sign-on")
	screen.handle_key(_alt_key(KEY_O))
	_check(
		not screen.get_sound_enabled(),
		"1990 Sound state persists across screens in memory"
	)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_sound_enabled() and board.enabled,
		"1990 Sound on re-enables the 1990 SoundBoard"
	)

	# Novo lançamento volta ao padrão ligado (sem persistência em disco).
	_check(screen.setup(pack, false), "1990 Options screen reboots")
	_check(screen.get_sound_enabled(), "1990 new launch starts with Sound on")

	# Joystick: caixa modal e fechamento por Return/Esc/O/clique (Space não).
	screen.handle_key(_alt_key(KEY_O))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_check(screen.get_menu_index() == 1, "1990 Down twice focuses Joystick")
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.has_joystick_dialog()
			and screen.get_last_action() == &"joystick_dialog",
		"1990 Joystick opens the message box"
	)
	_check(
		screen.get_joystick_message()
			== "Joystick improperly centered or not present.",
		"1990 joystick message is drawn from the pack string"
	)
	_press_screen(screen, KEY_SPACE)
	_check(screen.has_joystick_dialog(), "1990 Space does not close the joystick box")
	_press_screen(screen, KEY_ENTER)
	_check(not screen.has_joystick_dialog(), "1990 Return closes the joystick box")

	screen.handle_key(_alt_key(KEY_O))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ESCAPE)
	_check(not screen.has_joystick_dialog(), "1990 Esc closes the joystick box")

	screen.handle_key(_alt_key(KEY_O))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	screen.handle_touch(GameScreen1990Script.JOYSTICK_OK_RECT.get_center(), false)
	_check(not screen.has_joystick_dialog(), "1990 clicking Ok closes the joystick box")

	screen.handle_key(_alt_key(KEY_O))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_O)
	_check(not screen.has_joystick_dialog(), "1990 O accelerator closes the joystick box")

	board.free()
	screen.free()


## Saves 1990: o shell cria `SaveStore` com `variant="1990"` no root padrão e
## carrega o perfil salvo; os arquivos não se misturam com os do 1986.
func _test_ui_1990_saves(pack: ResourcePack1990Script) -> void:
	var dir: String = _f8_dir("ui_1990_saves")
	ProjectSettings.set_setting("carmen/saves/root", dir)
	var screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(screen.setup(pack), "1990 save test boots the shell")
	var flow: FlowScript = screen.get_flow()
	_check(screen.get_saves() != null, "1990 shell attaches a save store")
	_check(
		flow != null and flow.has_save_store() and screen.get_saves().variant == "1990",
		"1990 save store uses variant 1990"
	)
	_check(
		screen.get_saves().detective_path().ends_with("carmen-1990-detectiv.json")
			and screen.get_saves().hall_of_fame_path().ends_with("carmen-1990-hallfame.json"),
		"1990 saves use the carmen-1990-* file names"
	)
	_check(
		screen.get_saves().base_dir == dir,
		"1990 saves use the configured root"
	)
	_check(
		screen.get_saves().save_profile(
			[{"name": "NINETY", "solved": 2}],
			[{"name": "HALL90", "solved": 2}],
			null
		),
		"1990 save test writes a profile"
	)
	var saved: GameScreen1990Script = GameScreen1990Script.new()
	_check(saved.setup(pack), "1990 shell restarts with saves")
	if saved.get_flow() != null:
		var names: Array = saved.get_flow().get_roster_lines()
		_check(
			names.size() == 1
				and str((names[0] as Dictionary).get("name", "")) == "NINETY",
			"1990 shell loads the saved roster"
		)
		var hall: PackedStringArray = saved.get_flow().get_hall_of_fame_lines()
		_check(
			hall.size() == 1 and hall[0] == "HALL90",
			"1990 shell loads the saved Hall"
		)
	var store_1986: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	var other: Dictionary = store_1986.load_detective()
	_check(
		bool(other.get("missing", false))
			and (other.get("roster", []) as Array).is_empty(),
		"1990 save does not leak into the 1986 store"
	)
	saved.free()
	screen.free()
	ProjectSettings.set_setting("carmen/saves/root", "user://f8_tests")


## Item 20 (G8): retomada de save 1990. A pergunta aparece no papel do sign-on
## depois da identificação/rank, quando o nome do roster tem um caso salvo
## (`probe43`). Yes restaura o caso e apaga o save; No apaga e segue o caso
## novo; sem save não pergunta; save ilegível imprime "Sorry..." e segue o caso
## novo depois de uma tecla.
func _test_ui_1990_resume(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_resume")
	var dir: String = _f8_dir("ui_1990_resume")
	ProjectSettings.set_setting("carmen/saves/root", dir)

	var base: GameScreen1990Script = _make_1990_city_screen(pack)
	if base == null:
		_check(false, "1990 resume test boots into the city")
		ProjectSettings.set_setting("carmen/saves/root", "user://f8_tests")
		return
	var base_flow: FlowScript = base.get_flow()
	var saved_city: int = base.get_city_id()
	var case_doc: Dictionary = base_flow.to_save_dict()
	_check(
		base_flow.save_current_case() and base_flow.has_saved_case(),
		"1990 resume test writes a current case to the 1990 store"
	)
	_check(
		base_flow.saved_case_detective_name() == "OVER",
		"1990 saved case keeps the detective name"
	)
	base.free()

	# Yes: retoma o caso e apaga o save (uso único).
	var yes_screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(yes_screen.setup(pack, true), "1990 resume shell boots with a saved case")
	var yes_flow: FlowScript = yes_screen.get_flow()
	_press_screen(yes_screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(yes_screen, character)
	_press_screen(yes_screen, KEY_ENTER)
	_check(
		yes_screen.get_sign_on_dialog() == "resume"
			and yes_screen.get_state() == GameScreen1990Script.State.SIGN_ON,
		"1990 resume asks the question for a known name with a saved case"
	)
	_check(
		yes_flow.state == FlowScript.State.ASSIGNMENT,
		"1990 resume question keeps the prepared assignment behind it"
	)
	_press_screen(yes_screen, KEY_ENTER)
	_check(
		yes_screen.get_state() == GameScreen1990Script.State.CITY
			and yes_flow.engine != null
			and yes_screen.get_city_id() == saved_city,
		"1990 Yes restores the saved case and returns to its city"
	)
	_check(
		yes_screen.get_last_action() == &"sign_on_resume_yes"
			and not yes_flow.has_saved_case(),
		"1990 Yes consumes the save after resuming"
	)
	yes_screen.free()

	# No: apaga o save e segue a atribuição do caso novo (página 1/flash).
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1990")
	_check(
		store.save_profile([{"name": "OVER", "solved": 0}], [], case_doc),
		"1990 resume test rewrites the case for the No branch"
	)
	var no_screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(no_screen.setup(pack, true), "1990 No branch boots with a saved case")
	var no_flow: FlowScript = no_screen.get_flow()
	_press_screen(no_screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(no_screen, character)
	_press_screen(no_screen, KEY_ENTER)
	_check(
		no_screen.get_sign_on_dialog() == "resume",
		"1990 No branch shows the resume question"
	)
	_press_screen(no_screen, KEY_N)
	_check(
		no_screen.get_sign_on_dialog() == ""
			and no_screen.get_state() == GameScreen1990Script.State.ASSIGNMENT
			and no_flow.page_index == 1
			and no_screen.get_last_action() == &"sign_on_resume_no",
		"1990 No erases the save and continues on the assignment flash"
	)
	_check(
		not no_flow.has_saved_case(),
		"1990 No leaves no saved case behind"
	)
	no_screen.free()

	# Sem save: o nome conhecido segue direto para a atribuição.
	_check(
		store.save_profile([{"name": "OVER", "solved": 0}], [], null),
		"1990 resume test clears the case"
	)
	var none_screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(none_screen.setup(pack, true), "1990 no-save flow boots")
	var none_flow: FlowScript = none_screen.get_flow()
	_press_screen(none_screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(none_screen, character)
	_press_screen(none_screen, KEY_ENTER)
	_check(
		none_screen.get_sign_on_dialog() == ""
			and none_screen.get_state() == GameScreen1990Script.State.ASSIGNMENT
			and none_flow.state == FlowScript.State.ASSIGNMENT,
		"1990 known name without a saved case does not ask to resume"
	)
	none_screen.free()

	# Save ilegível: Yes imprime "Sorry..." e a próxima tecla segue o caso novo.
	_check(
		store.save_profile([{"name": "OVER", "solved": 0}], [], case_doc),
		"1990 resume test rewrites the case for the invalid branch"
	)
	var bad_screen: GameScreen1990Script = GameScreen1990Script.new()
	_check(bad_screen.setup(pack, true), "1990 invalid-save flow boots")
	var bad_flow: FlowScript = bad_screen.get_flow()
	_press_screen(bad_screen, KEY_ENTER)
	for character: int in [KEY_O, KEY_V, KEY_E, KEY_R]:
		_press_screen(bad_screen, character)
	_press_screen(bad_screen, KEY_ENTER)
	_check(
		bad_screen.get_sign_on_dialog() == "resume",
		"1990 invalid-save flow shows the resume question first"
	)
	_write_file_text(store.detective_path(), "{not valid json")
	_press_screen(bad_screen, KEY_ENTER)
	_check(
		bad_screen.get_sign_on_dialog() == "resume_error"
			and bad_screen.get_state() == GameScreen1990Script.State.SIGN_ON
			and bad_screen.get_last_action() == &"sign_on_resume_failed",
		"1990 failed resume prints the Sorry notice and waits for a key"
	)
	_press_screen(bad_screen, KEY_SPACE)
	_check(
		bad_screen.get_sign_on_dialog() == ""
			and bad_screen.get_state() == GameScreen1990Script.State.ASSIGNMENT
			and bad_screen.get_last_action() == &"sign_on_resume_failed_dismiss",
		"1990 dismissed Sorry notice continues with a new case"
	)
	_check(
		not bad_flow.has_saved_case(),
		"1990 failed resume erases the unreadable save"
	)
	bad_screen.free()
	ProjectSettings.set_setting("carmen/saves/root", "user://f8_tests")


## Item 13 / G5: About Carmen, New, Save e Quit. A geometria vem de
## `probe27`, `probe29` e `probe34`; o texto, de `about_strings.json`. O Save
## é silencioso e grava o caso/perfil 1990; o Quit pede a volta ao menu.
func _test_ui_1990_game_menu(pack: ResourcePack1990Script) -> void:
	_section("ui_1990_game_menu")

	_check(
		GameScreen1990Script.ABOUT_FRAME == Rect2(59, 39, 202, 56)
			and GameScreen1990Script.ABOUT_PANEL == Rect2(60, 40, 200, 54)
			and GameScreen1990Script.ABOUT_SEPARATOR == Rect2(64, 74, 193, 1)
			and GameScreen1990Script.ABOUT_LABEL_RIGHT_X == 156
			and GameScreen1990Script.ABOUT_VALUE_X == 164
			and GameScreen1990Script.ABOUT_PAGE_COUNT == 5,
		"1990 About box matches the captured geometry (probe27/probe34)"
	)
	_check(
		GameScreen1990Script.DIALOG_YES_RECT == Rect2(150, 176, 80, 13)
			and GameScreen1990Script.DIALOG_NO_RECT == Rect2(234, 176, 80, 13)
			and GameScreen1990Script.DIALOG_YELLOW == Color(1.0, 1.0, 0.333)
			and GameScreen1990Script.DIALOG_RED == Color(0.667, 0.0, 0.0),
		"1990 Yes/No buttons match the captured size and colours"
	)

	var screen: GameScreen1990Script = _make_1990_city_screen(pack)
	if screen == null:
		_check(false, "1990 game menu boots into the city")
		return
	var flow: FlowScript = screen.get_flow()

	# Menu Game abre sem item destacado; Down/Return abre o About.
	screen.handle_key(_alt_key(KEY_G))
	_check(
		screen.get_menu_open() == "game" and screen.get_menu_index() == -1,
		"1990 Game menu opens without a focused item"
	)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.is_about_open()
			and screen.get_last_action() == &"about"
			and screen.get_menu_open() == "",
		"1990 Game -> About opens the credit dialog"
	)
	_check(
		screen.get_about_page() == 0
			and screen.get_about_page_count() == 5
			and screen.get_about_credit_label() == "Design:"
			and screen.get_about_credit_lines()
				== PackedStringArray(["Gene Portwood", "Lauren Elliott"]),
		"1990 About starts on the DESIGN page from the EXE strings"
	)
	# A página gira por um avanço determinístico, não pelo relógio real.
	screen.advance_about(2.5)
	_check(
		screen.get_about_page() == 1
			and screen.get_about_credit_label() == "Programming:"
			and screen.get_about_credit_lines() == PackedStringArray(["Glenn Axworthy"]),
		"1990 About advances to the PROGRAMMING page after 2.5 s"
	)
	screen.advance_about(10.0)
	_check(screen.get_about_page() == 0, "1990 About cycles back to DESIGN")
	screen.set_about_page(4)
	_check(
		screen.get_about_credit_label() == "Product Manager:"
			and screen.get_about_credit_lines() == PackedStringArray(["Cricket Rothrum"]),
		"1990 About reaches the PRODUCT MANAGER page"
	)
	# Return e Esc fecham sem mudar a tela de trás (probe34).
	_press_screen(screen, KEY_ENTER)
	_check(
		not screen.is_about_open()
			and screen.get_last_action() == &"about_close"
			and flow.screen == FlowScript.Screen.CITY_MENU
			and screen.get_state() == GameScreen1990Script.State.CITY,
		"1990 About closes with Return and returns to the city"
	)
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(screen.is_about_open(), "1990 About reopens for the Escape test")
	_press_screen(screen, KEY_ESCAPE)
	_check(
		not screen.is_about_open() and screen.get_last_action() == &"about_close",
		"1990 About closes with Escape"
	)
	# Qualquer tecla fecha e e consumida (item 30, probe30c: Space/letra/setas).
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_SPACE)
	_check(
		not screen.is_about_open()
			and screen.get_last_action() == &"about_close"
			and flow.screen == FlowScript.Screen.CITY_MENU,
		"1990 About closes with any key (Space)"
	)
	# Clique fecha no toque (adaptação do port; o original foi provado por tecla).
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	screen.handle_touch(Vector2(160, 100), false)
	_check(not screen.is_about_open(), "1990 About closes on a click (touch adaptation)")

	# New: pergunta 1990 no papel e sem o `(Y/N)` da string 1986.
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		flow.screen == FlowScript.Screen.NEXT_CASE
			and screen.get_last_action() == &"new_prompt",
		"1990 Game -> New opens the next-case prompt"
	)
	var prompt: String = screen.get_next_case_prompt_text()
	_check(
		prompt == "Ready for your next case, OVER? ",
		"1990 New uses the 1990 prompt string, not the 1986 one"
	)
	_check(
		not prompt.contains("(Y/N)"),
		"1990 New prompt does not reuse the 1986 (Y/N) suffix"
	)
	# No: o fluxo volta ao título e o attract reinicia no splash (probe30j).
	_press_screen(screen, KEY_N)
	_check(
		screen.get_state() == GameScreen1990Script.State.SPLASH
			and flow.state == FlowScript.State.TITLE
			and screen.get_last_action() == &"splash",
		"1990 New -> N restarts the attract on the splash"
	)
	screen.free()

	# Esc nao cancela: abre o menu Game sobre a pergunta (probe30k).
	screen = _make_1990_city_screen(pack)
	flow = screen.get_flow()
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ESCAPE)
	_check(
		flow.screen == FlowScript.Screen.NEXT_CASE
			and screen.get_menu_open() == "game",
		"1990 New -> Esc opens the Game menu instead of cancelling"
	)
	screen.free()

	# New -> Yes: recomeça um caso e cai na atribuição, como a captura.
	screen = _make_1990_city_screen(pack)
	flow = screen.get_flow()
	var case_before: int = flow.get_case_number()
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_state() == GameScreen1990Script.State.ASSIGNMENT
			and flow.state == FlowScript.State.ASSIGNMENT
			and screen.get_last_action() == &"next_case_yes"
			and flow.get_case_number() == case_before + 1,
		"1990 New -> Yes starts the next case in the assignment"
	)
	_check(flow.pages.size() > 0, "1990 New -> Yes rebuilds the assignment pages")
	screen.free()

	# Save: silencioso, grava o caso/perfil 1990 e restaura o estado.
	var dir: String = _f8_dir("ui_1990_game_menu_saves")
	ProjectSettings.set_setting("carmen/saves/root", dir)
	screen = _make_1990_city_screen(pack)
	flow = screen.get_flow()
	var city_before: String = flow.city_stem
	var case_number_before: int = flow.get_case_number()
	screen.handle_key(_alt_key(KEY_G))
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_last_action() == &"save"
			and screen.get_saves() != null
			and FileAccess.file_exists(screen.get_saves().detective_path()),
		"1990 Game -> Save writes the 1990 profile without a dialog"
	)
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1990")
	var profile: Dictionary = store.load_profile()
	_check(
		typeof(profile.get("current_case")) == TYPE_DICTIONARY,
		"1990 Save persists the current case"
	)
	var cities: Array = []
	for city_value: Variant in pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		cities.append({
			"stem": str(int(city.get("id", -1))),
			"name": str(city.get("name", "")),
		})
	var restored: GameScreen1990Script = GameScreen1990Script.new()
	_check(restored.setup(pack, true), "1990 shell restarts with the saved profile")
	if restored.get_flow() != null:
		_check(restored.get_flow().has_saved_case(), "1990 shell sees the saved case")
		_check(
			restored.get_flow().restore_saved_case(cities)
				and restored.get_flow().city_stem == city_before
				and restored.get_flow().get_case_number() == case_number_before,
			"1990 Save restores the city and case number"
		)
	var store_1986: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	var other: Dictionary = store_1986.load_detective()
	_check(
		bool(other.get("missing", false)),
		"1990 Game -> Save does not touch the 1986 store"
	)
	restored.free()
	screen.free()

	# Save desabilitado fora da cidade (o original mostra o item cinza).
	var title: GameScreen1990Script = GameScreen1990Script.new()
	if title.setup(pack, false):
		title.handle_key(_alt_key(KEY_G))
		_press_screen(title, KEY_DOWN)
		_press_screen(title, KEY_DOWN)
		_press_screen(title, KEY_DOWN)
		_press_screen(title, KEY_ENTER)
		_check(
			title.get_last_action() == &"save_unavailable",
			"1990 Save is disabled before a case starts"
		)
	title.free()

	# Quit: o app volta ao menu inicial; o pedido é consumido uma vez.
	screen = _make_1990_city_screen(pack)
	screen.handle_key(_alt_key(KEY_G))
	for _step: int in range(4):
		_press_screen(screen, KEY_DOWN)
	_press_screen(screen, KEY_ENTER)
	_check(
		screen.get_last_action() == &"quit" and screen.consume_quit_request(),
		"1990 Game -> Quit requests the boot menu"
	)
	_check(
		not screen.consume_quit_request()
			and screen.get_state() == GameScreen1990Script.State.CITY,
		"1990 Quit request is consumed once and leaves the city state"
	)
	screen.free()
	ProjectSettings.set_setting("carmen/saves/root", "user://f8_tests")


## Evento de teclado com Alt, usado pelos menus desenhados (Alt+G etc.).
func _alt_key(keycode: int) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.alt_pressed = true
	event.pressed = true
	return event


## Confere os 30 dicionários de cidade e o motor de caso sobre eles: o mesmo
## pack alimenta o `CaseEngine` 1986 sem passar pelo caminho 1986.
func _test_ui_1990_city_data(pack: ResourcePack1990Script) -> void:
	var case_map: Dictionary = GameScreen1990Script.build_city_case_data(pack)
	_check(case_map.size() == 30, "1990 case data covers the 30 pack cities")
	var data_ok: bool = true
	var tokens_ok: bool = true
	for stem_value: Variant in case_map.keys():
		var city_data: Dictionary = case_map[stem_value] as Dictionary
		var categories: Array = city_data.get("available_clue_categories", []) as Array
		var clues: Dictionary = city_data.get("clues", {}) as Dictionary
		if categories.is_empty() or clues.is_empty():
			data_ok = false
		if (city_data.get("items", []) as Array).is_empty():
			data_ok = false
		if (city_data.get("descriptions", []) as Array).is_empty():
			data_ok = false
		for category: Variant in categories:
			var phrases: Array = clues.get(str(int(category)), []) as Array
			if phrases.is_empty():
				data_ok = false
			for phrase: Variant in phrases:
				for index: int in range(str(phrase).length()):
					var code: int = str(phrase).unicode_at(index)
					if code >= 0x80 and code <= 0x83:
						tokens_ok = false
	_check(data_ok, "1990 every city carries categories, clues, items and descriptions")
	_check(tokens_ok, "1990 clue tokens are converted before reaching the engine")
	_check(
		ResourcePack1990Script.convert_clue_tokens("changed\u0082money")
			== "changed @2 money",
		"1990 0x82 becomes the possessive @2"
	)
	_check(
		ResourcePack1990Script.convert_clue_tokens("waiting for\u0083at")
			== "waiting for @3 at",
		"1990 0x83 becomes the object @3"
	)

	var classic_pack: ResourcePackScript = _load_f5_pack()
	if classic_pack == null or not classic_pack.has_program_data():
		_check(false, "1986 program data is available to build the 1990 case data")
		return
	var classic_program: Dictionary = classic_pack.load_program_data()
	var program: Dictionary = GameScreen1990Script.extend_program_1990(
		classic_program.duplicate(true), pack.get_locations(),
		pack.get_clue_strings()
	)
	var classic_tables: Dictionary = classic_program.get("clue_tables", {}) as Dictionary
	var classic_thresholds: Array = classic_tables.get("attribute_thresholds", []) as Array
	var program_with_table: Dictionary = GameScreen1990Script.extend_program_1990(
		classic_program.duplicate(true), pack.get_locations(),
		pack.get_clue_strings(), {}, {}, [], pack.get_attribute_thresholds()
	)
	var table_1990: Array = (program_with_table.get("clue_tables", {}) as Dictionary).get(
		"attribute_thresholds", []
	) as Array
	_check(
		classic_thresholds.size() == 5
			and (classic_thresholds[0] as Array).size() == 12
			and _int_rows(table_1990) == _int_rows(classic_thresholds),
		"1990 attribute thresholds transpose to the 1986 5x12 table"
	)
	var malformed: Dictionary = GameScreen1990Script.extend_program_1990(
		classic_program.duplicate(true), pack.get_locations(),
		pack.get_clue_strings(), {}, {}, [], [[1, 2, 3, 4, 5]]
	)
	var malformed_table: Array = (malformed.get("clue_tables", {}) as Dictionary).get(
		"attribute_thresholds", []
	) as Array
	_check(
		_int_rows(malformed_table) == _int_rows(classic_thresholds),
		"1990 malformed attribute table keeps the 1986 fallback"
	)
	var engine_cities: Array = []
	for city_value: Variant in pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		engine_cities.append({
			"stem": str(int(city.get("id", -1))),
			"name": str(city.get("name", "")),
		})
	# Vetor do dump B: o estado do RNG depois do grafo e' 0x0EE26E; a cidade
	# e' Paris (id 120), o terceiro item e o suspeito 4. O checkpoint final
	# (depois do suspeito) e' 0x117CAA21.
	var case_flow: FlowScript = FlowScript.new()
	case_flow.configure(program)
	case_flow.set_case_data(case_map)
	_check(
		case_flow.start(0x0EE26E, engine_cities),
		"1990 flow starts with the dumped graph state"
	)
	_check(
		case_flow.city_stem == "120"
			and case_flow.city_name == "Paris"
			and case_flow.item_name == "a secret recipe for escargot"
			and case_flow.suspect_index == 4
			and case_flow.case_file != null
			and case_flow.case_file.case_seed == 0x117CAA21,
		"1990 case order city -> treasure -> suspect matches dump B"
	)

	var all_three: bool = true
	var all_resolved: bool = true
	for index: int in range(engine_cities.size()):
		var engine: EngineScript = EngineScript.new()
		if not engine.start(
			424242 + index,
			str((engine_cities[index] as Dictionary).get("stem", "")),
			1,
			engine_cities,
			case_map,
			program,
			"TESTER",
			0,
			1
		):
			all_three = false
			break
		if engine.clues.size() < 1 or engine.clues.size() > 3:
			print("DEBUG clues city=", index, " stem=", engine.get_city_stem(), " n=", engine.clues.size(), " suspect_city=", engine.suspect_city_index, " current=", engine.city_index)
			all_three = false
			break
		if engine.get_clue_display_text(0).contains("@"):
			all_resolved = false
			break
	_check(all_three, "1990 case data yields 1..3 clues for every pack city")
	_check(all_resolved, "1990 clue tokens resolve against the 1986 engine")

	# Unico par do pack sem categoria comum: Bamako (102) e Montreal (114)
	# no grupo 5-7. Como a falta cai no slot do meio, o original entrega so a
	# primeira pista; nao existe par real de 2 pistas neste pack. O fluxo e a
	# UI sao exercitados com 1 e com uma lista sintetica de 2 abaixo.
	var bamako_index: int = -1
	var montreal_index: int = -1
	for index: int in range(engine_cities.size()):
		var stem: String = str((engine_cities[index] as Dictionary).get("stem", ""))
		if stem == "102":
			bamako_index = index
		elif stem == "114":
			montreal_index = index
	var one_clue: EngineScript = EngineScript.new()
	var one_ok: bool = (
		bamako_index >= 0
		and montreal_index >= 0
		and one_clue.start(
			2, "102", 1, engine_cities, case_map, program, "TESTER", 0, 1
		)
	)
	if one_ok:
		one_clue.city_index = bamako_index
		one_clue.suspect_city_index = montreal_index
		one_clue.previous_suspect_city_index = -1
		one_clue._generate_clues()
	_check(
		one_ok
			and one_clue.clues.size() == 1
			and int((one_clue.clues[0] as Dictionary).get("category", 0)) in [1, 2, 3],
		"1990 category intersection can stop at one clue"
	)


## Fala 1990: a composição é prefixo + sujeito + frase do país + ponto, e o
## atributo completo (sujeito próprio) com ponto. Golden da captura: San
## Marino, testemunha de Airport, destino Reykjavik, papel Baggage clerk.
func _test_ui_1990_witness_text(pack: ResourcePack1990Script) -> void:
	var classic_pack: ResourcePackScript = _load_f5_pack()
	if classic_pack == null or not classic_pack.has_program_data():
		_check(false, "1986 program data is available for the 1990 witness")
		return
	var program: Dictionary = GameScreen1990Script.extend_program_1990(
		classic_pack.load_program_data(), pack.get_locations(),
		pack.get_clue_strings()
	)
	_check(str(program.get("clue_style", "")) == "1990", "1990 witness uses the 1990 clue style")
	var clue_tables: Dictionary = program.get("clue_tables", {}) as Dictionary
	var roles: Array = clue_tables.get("roles", []) as Array
	_check(
		roles.size() > 5 and str((roles[5] as Array)[2]) == "Baggage clerk",
		"1990 Airport role 3 is Baggage clerk"
	)
	var speech: String = EngineScript.compose_speech_1990(
		"A reliable source told me",
		"left in a plane with a red and blue flag on its wing",
		"@0 had @2 driver along"
	)
	var probe: EngineScript = EngineScript.new()
	probe.clue_tables = clue_tables
	probe.suspects = program.get("suspects", []) as Array
	probe.suspect_index = 1
	var female_text: String = probe.substitute_pronouns(speech, 2)
	var male_text: String = probe.substitute_pronouns(speech, 1)
	_check(
		female_text == (
			"A reliable source told me she left in a plane with a red and blue "
			+ "flag on its wing. She had her driver along."
		),
		"1990 witness composition matches the capture (female, Airport)"
	)
	_check(
		male_text == (
			"A reliable source told me he left in a plane with a red and blue "
			+ "flag on its wing. He had his driver along."
		),
		"1990 witness composition swaps the pronouns and keeps the period"
	)
	_check(not female_text.contains("  "), "1990 witness composition has no double spaces")
	_check(
		GameScreen1990Script.witness_portrait_id_for(6, 2) == 1118,
		"1990 Airport role 3 uses portrait 1118"
	)
	_check(
		EngineScript.compose_speech_1990("A reliable source told me", "left in a plane", "")
			== "A reliable source told me @1 left in a plane.",
		"1990 witness composition omits an empty attribute"
	)
	_check(
		EngineScript.compose_speech_1990("All I know is that", "left.", "")
			== "All I know is that @1 left.",
		"1990 witness composition does not duplicate the city period"
	)

	# O motor com o programa 1990 usa as tabelas 1990 mesmo sem a captura
	# forçada: prefixo, papel e atributo saem do pack e os tokens resolvem.
	var case_map: Dictionary = GameScreen1990Script.build_city_case_data(pack)
	var cities: Array = []
	for city_value: Variant in pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		cities.append({
			"stem": str(int(city.get("id", -1))),
			"name": str(city.get("name", "")),
		})
	var engine: EngineScript = EngineScript.new()
	var started: bool = engine.start(
		2024, "126", 1, cities, case_map, program, "TESTER", 0, 1
	)
	_check(started, "1990 witness engine starts in San Marino")
	if not started:
		return
	_check(engine.clue_style == EngineScript.CLUE_STYLE_1990, "1990 engine records the 1990 style")
	var display: String = engine.get_clue_display_text(0)
	_check(not display.contains("@"), "1990 engine text resolves every token")
	_check(not display.contains("  "), "1990 engine text has no double spaces")
	var prefix_found: bool = false
	for prefix_value: Variant in clue_tables.get("at_previous_city", []) as Array:
		if display.contains(str(prefix_value)):
			prefix_found = true
			break
	_check(prefix_found, "1990 engine text uses a 1990 witness prefix")
	var role_index: int = engine.get_clue_role_index(0)
	var category: int = engine.get_clue_category(0)
	_check(role_index >= 0 and role_index <= 2, "1990 engine records the role index")
	_check(
		category >= 1 and category <= 12
			and str((roles[category - 1] as Array)[role_index])
				== display.get_slice(":", 0),
		"1990 engine role text comes from the 1990 role table"
	)


## Balão de fala e corpo do suspeito provados na origem (item 18).
##
## Balão: o decompilado `FUN_1000_27da` (0x127da) mantém a base em `y=146` e
## calcula o topo por `146 - (6 + 10*n)`, desenhando todas as linhas sem cortar
## nem rolar. O caso de 6 linhas é a captura CARMEN09 e dá `(202,80,108,66)`.
## Corpo: as duas capturas (CARMEN12 e a viva de Singapore) casam pixel a pixel
## com o 1407; o grupo 1400 é um personagem só, em poses de animação, então não
## existe mapa suspeito->corpo.
func _test_ui_1990_body_and_balloon(pack: ResourcePack1990Script) -> void:
	var six: Rect2 = GameScreen1990Script.witness_balloon_rect(6)
	_check(
		six == Rect2(202, 80, 108, 66),
		"1990 six-line balloon matches the CARMEN09 capture"
	)
	_check(
		GameScreen1990Script.witness_balloon_height(6) == 66,
		"1990 balloon height is 6 + 10*lines"
	)
	var seven: Rect2 = GameScreen1990Script.witness_balloon_rect(7)
	_check(
		seven.size.y == 76 and seven.position.y == 70,
		"1990 seven-line balloon grows upward by one line step"
	)
	_check(
		int(seven.position.y + seven.size.y) == 146
			and int(six.position.y + six.size.y) == 146,
		"1990 balloon keeps the y=146 base for every line count"
	)
	var nine: Rect2 = GameScreen1990Script.witness_balloon_rect(9)
	_check(
		nine.size.y == 96 and nine.position.y == 50,
		"1990 nine-line balloon follows the decompiled 6 + 10*n rule"
	)
	# Sem limite de 12 linhas: o original não tem corte nem rolagem.
	_check(
		GameScreen1990Script.witness_balloon_height(12) == 126
			and GameScreen1990Script.witness_balloon_rect(12).position.y == 20,
		"1990 balloon does not clamp long text at twelve lines"
	)
	var long_text: String = (
		"The person you're looking for was here and she left in a plane "
		+ "with a red and blue flag on its wing. She was carrying a tennis "
		+ "raquet."
	)
	var narrow: Font1990Script = Font1990Script.new()
	narrow.load_font(pack.find_font("narrow"))
	narrow.build_atlas()
	var wrapped: PackedStringArray = narrow.wrap_text(
		long_text, GameScreen1990Script.WITNESS_TEXT_WIDTH
	)
	_check(
		wrapped.size() >= 8,
		"1990 real long-template speech wraps to eight lines at 100 px"
	)
	var long_rect: Rect2 = GameScreen1990Script.witness_balloon_rect(wrapped.size())
	_check(
		long_rect.position.y < 80
			and int(long_rect.position.y + long_rect.size.y) == 146,
		"1990 long speech raises the balloon top and keeps the base"
	)
	var body_constant: bool = true
	for suspect_index: int in range(10):
		if GameScreen1990Script.suspect_body_id_for(suspect_index) != 1407:
			body_constant = false
			break
	_check(
		body_constant,
		"1990 suspect panel uses body 1407 for every suspect"
	)
	var body: Dictionary = pack.find_resource(1407)
	_check(
		int(body.get("width", 0)) == 46 and int(body.get("height", 0)) == 42,
		"1990 body 1407 is the 46x42 pose from the captures"
	)
	_check(
		pack.load_resource_texture(1407) != null,
		"1990 body 1407 exists in the pack"
	)


func _load_f5_pack() -> ResourcePackScript:
	if not ResourcePackScript.pack_exists():
		return null
	var pack: ResourcePackScript = ResourcePackScript.new()
	if not pack.load_pack():
		return null
	return pack


## Um pacote gerado sem `CARMEN.EXE` nao tem `data/program.json`; nesse caso
## os testes F5 podem pular. Se o arquivo existe, a ausencia de fluxo jogavel
## e falha, nao SKIP.
func _f5_program_data_present() -> bool:
	var path: String = ResourcePackScript.DEFAULT_PACK_PATH.path_join("data/program.json")
	return FileAccess.file_exists(path)


func _test_f5_program_and_font() -> void:
	_section("f5_program")

	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		if _f5_program_data_present():
			_check(false, "generated pack with data/program.json loads")
		else:
			print("  SKIP  generated pack without data/program.json")
		return

	var program: Dictionary = pack.load_program_data()
	_check(
		int(program.get("unpacked_size", 0)) == 80431,
		"program image size matches the 1986 unpacked EXE"
	)
	_check(
		str(program.get("unpacked_sha256", ""))
		== "ce7a94ab45de0285c365efc99708e45a773c035433ee2d7a11da6995afa4cb2d",
		"program image SHA-256 matches the verified unpack (F27: decodificação de cópia corrigida, 64 bytes mudam; ver reference/screens-1986.md §9.7)"
	)

	var font: FontScript = FontScript.new()
	font.load_program_font(pack.get_program_font())
	_check(font.first_code == 0x20 and font.last_code == 0x7E, "font covers printable ASCII")
	_check(font.line_height == 10, "font line height is 10 px")
	_check(font.advance_of_char("A") > 0, "glyph A has a positive advance")
	_check(font.advance_of_char(" ") == 4, "space advance matches the reference")

	var prompt: String = str(pack.get_program_strings().get("sign_on_prompt", ""))
	_check(prompt.contains("Detective at keyboard"), "sign-on prompt text is extracted")
	var cleaned: String = FontScript.clean_text(prompt)
	_check(
		not cleaned.contains(String.chr(0xB8)) and not cleaned.contains(String.chr(0xDC)),
		"pause bytes >= 0x80 are stripped for rendering"
	)
	var lines: PackedStringArray = font.wrap_text(prompt, 95)
	var fits: bool = true
	for line: String in lines:
		if font.measure_line(line) > 95:
			fits = false
	_check(lines.size() >= 3 and fits, "prompt wraps into the 95 px terminal box")

	var baghdad: Dictionary = pack.load_city_data("baghdad")
	var descriptions: Array = baghdad.get("descriptions", [])
	if descriptions.size() >= 3:
		var baghdad_lines: PackedStringArray = font.wrap_text(str(descriptions[2]), 128)
		_check(baghdad_lines.size() == 5, "Baghdad description wraps into five lines at 128 px")
		var expected_widths: Array[int] = [123, 114, 126, 119, 116]
		var widths_match: bool = baghdad_lines.size() == expected_widths.size()
		if widths_match:
			for index: int in range(expected_widths.size()):
				if font.measure_line(baghdad_lines[index]) != expected_widths[index]:
					widths_match = false
		_check(widths_match, "Baghdad description line widths match the 1986 capture")


func _test_f5_flow_determinism() -> void:
	_section("f5_flow")

	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		if _f5_program_data_present():
			_check(false, "generated pack with data/program.json loads")
		else:
			print("  SKIP  generated pack without data/program.json")
		return

	var program: Dictionary = pack.load_program_data()
	var cities: Array = pack.get_cities()
	var city_map: Dictionary = {}
	for city_value: Variant in cities:
		var city: Dictionary = city_value as Dictionary
		var stem: String = str(city.get("stem", ""))
		city_map[stem] = pack.load_city_data(stem)
	var flow_a: FlowScript = FlowScript.new()
	flow_a.configure(program)
	flow_a.set_case_data(city_map)
	_check(flow_a.start(1986, cities), "flow starts with seed 1986")
	var city_data_a: Dictionary = pack.load_city_data(flow_a.city_stem)
	_check(flow_a.attach_city(city_data_a), "chosen city data attaches")

	var flow_b: FlowScript = FlowScript.new()
	flow_b.configure(program)
	flow_b.set_case_data(city_map)
	_check(flow_b.start(1986, cities), "second flow starts with the same seed")
	var city_data_b: Dictionary = pack.load_city_data(flow_b.city_stem)
	_check(flow_b.attach_city(city_data_b), "second flow attaches city data")

	_check(flow_a.city_stem == flow_b.city_stem, "same seed picks the same city")
	_check(flow_a.suspect_index == flow_b.suspect_index, "same seed picks the same suspect")
	_check(flow_a.suspect_index != 0, "Carmen is never the selected suspect")
	_check(flow_a.item_name == flow_b.item_name, "same seed picks the same treasure")
	_check(flow_a.item_name != "", "the case draws the stolen item at start")
	_check(
		flow_a.city_description == flow_b.city_description,
		"same seed picks the same city description"
	)
	_check(flow_a.get_header_time_text() == "Monday, 9 a.m.", "clock starts Monday, 9 a.m.")

	var flow_c: FlowScript = FlowScript.new()
	flow_c.configure(program)
	flow_c.set_case_data(city_map)
	_check(flow_c.start(1987, cities), "flow starts with the next seed")
	var city_data_c: Dictionary = pack.load_city_data(flow_c.city_stem)
	_check(flow_c.attach_city(city_data_c), "next seed attaches city data")
	var differs: bool = (
		flow_c.city_stem != flow_a.city_stem
		or flow_c.suspect_index != flow_a.suspect_index
		or flow_c.item_name != flow_a.item_name
		or flow_c.city_description != flow_a.city_description
	)
	_check(differs, "a different seed changes the case")

	_check(flow_a.advance_to_sign_on(), "title advances to sign-on")
	for index: int in range("DETECTIVE".length()):
		flow_a.type_character("DETECTIVE".substr(index, 1))
	_check(flow_a.detective_name == "DETECTIVE", "keyboard characters build the name")
	flow_b.advance_to_sign_on()
	flow_b.type_character("t")
	_check(flow_b.detective_name == "t", "sign-on echoes the name in lowercase")
	_check(flow_a.backspace_name(), "backspace edits the name")
	flow_a.type_character("E")
	_check(flow_a.submit_name(), "enter submits a non-empty name")
	_check(flow_a.pages.size() == 4, "sign-on builds the four assignment pages")
	_check(
		FontScript.clean_text(flow_a.pages[0]).contains("DETECTIVE"),
		"first assignment page names the detective"
	)
	_check(
		FontScript.clean_text(flow_a.pages[1]).contains(flow_a.city_name),
		"flash page names the city"
	)
	_check(
		FontScript.clean_text(flow_a.pages[1]).contains(flow_a.item_name),
		"flash page also names the stolen item"
	)
	_check(
		FontScript.clean_text(flow_a.pages[2]).contains("Your assignment"),
		"assignment page is present"
	)
	_check(
		FontScript.clean_text(flow_a.pages[3]).contains("Sunday, 5 p.m."),
		"deadline page matches the 1986 text"
	)

	for _page: int in range(4):
		flow_a.advance()
	_check(flow_a.state == FlowScript.State.CITY, "four page advances reach the city")
	_check(flow_a.get_state_name() == "city", "city state name is reported")
	_check(flow_a.city_description != "", "the first city entry draws a description")


func _test_f5_scene_keyboard_and_touch() -> void:
	_section("f5_input")

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		_check(false, "main scene instantiates for the F5 flow")
		return
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	_check(game_screen != null, "game screen exists inside the SubViewport")
	if game_screen == null:
		root.remove_child(main)
		main.free()
		return
	if not bool(main.call("start_game", 1986)):
		if _f5_program_data_present():
			_check(false, "game screen setup starts from generated program data")
		else:
			print("  SKIP  generated pack without playable program data")
		root.remove_child(main)
		main.free()
		return

	var flow: FlowScript = game_screen.get("flow") as FlowScript
	_check(flow != null, "game screen owns a flow")
	if flow == null:
		root.remove_child(main)
		main.free()
		return
	_check(flow.state == FlowScript.State.TITLE, "game starts on the title screen")

	_send_key(main, KEY_ENTER)
	_check(flow.state == FlowScript.State.SIGN_ON, "keyboard advances title to sign-on")

	var sound_board: SoundBoardScript = game_screen.get("sound") as SoundBoardScript
	_check(sound_board != null, "game screen owns a sound board")
	if sound_board != null:
		_check(sound_board.has_cue("title_theme"), "sound board loads the original cue table")
		_check(
			sound_board.has_random_group("group_1")
			and sound_board.get_random_group_size("group_1") == 3
			and sound_board.has_random_group("group_2")
			and sound_board.get_random_group_size("group_2") == 3,
			"sound board loads the extracted random groups"
		)
		_check(sound_board.unlocked and sound_board.enabled, "first key unlocks and enables audio")
		_check(
			sound_board.get_current_music() == "title_theme" and sound_board.is_music_playing(),
			"title theme starts after the first interaction"
		)
		_send_ctrl_key(main, KEY_S)
		_check(not sound_board.enabled, "Ctrl+S mutes the sound")
		_check(not sound_board.is_playing(), "muting stops the title theme")
		_send_ctrl_key(main, KEY_S)
		_check(sound_board.enabled, "Ctrl+S turns the sound back on")

	_send_key(main, KEY_A)
	_send_key(main, KEY_B)
	_send_key(main, KEY_C)
	_check(flow.detective_name == "ABC", "keyboard types the detective name")
	_send_key(main, KEY_BACKSPACE)
	_check(flow.detective_name == "AB", "keyboard backspace edits the name")
	_send_key(main, KEY_ENTER)
	_check(flow.state == FlowScript.State.ASSIGNMENT, "keyboard enter submits the name")
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(flow.state == FlowScript.State.CITY, "keyboard advances through every page to the city")

	_check(bool(main.call("start_game", 1986)), "flow restarts with the fixed seed")
	flow = game_screen.get("flow") as FlowScript
	var screen_texture: TextureRect = main.get_node("ScreenTexture") as TextureRect
	var screen_rect: Rect2 = screen_texture.get_global_rect()

	_send_touch(main, screen_rect, Vector2(160.0, 100.0))
	_check(flow.state == FlowScript.State.SIGN_ON, "touch advances title to sign-on")
	_send_touch(main, screen_rect, Vector2(160.0, 100.0))
	_check(bool(game_screen.get("_touch_mode")), "first touch enables the on-screen keyboard")
	_send_touch(main, screen_rect, Vector2(20.0, 155.0))
	_check(flow.detective_name == "A", "touch keyboard types a letter")
	_send_touch(main, screen_rect, Vector2(310.0, 187.0))
	_check(flow.state == FlowScript.State.ASSIGNMENT, "touch keyboard enter submits the name")
	for _page: int in range(4):
		_send_touch(main, screen_rect, Vector2(160.0, 100.0))
	_check(flow.state == FlowScript.State.CITY, "touch advances through every page to the city")

	root.remove_child(main)
	main.free()


## F15: mouse não emula toque (não abre o teclado gráfico nem digita no
## sign-on), mas continua navegando título/menus; toque real mantém a F10b.
func _test_f15_mouse_and_touch_pointer() -> void:
	_section("f15_pointer")

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		_check(false, "main scene instantiates for the F15 pointer flow")
		return
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		if _f5_program_data_present():
			_check(false, "game screen setup starts for the F15 pointer flow")
		else:
			print("  SKIP  generated pack without playable program data")
		root.remove_child(main)
		main.free()
		return
	var flow: FlowScript = game_screen.get("flow") as FlowScript
	if flow == null:
		_check(false, "game screen owns a flow for the F15 pointer flow")
		root.remove_child(main)
		main.free()
		return
	var screen_texture: TextureRect = main.get_node("ScreenTexture") as TextureRect
	var screen_rect: Rect2 = screen_texture.get_global_rect()

	# F23: a tela de opções não abre pelo título; a chamada interna de teste a abre.
	game_screen.call("_open_options")
	_send_mouse(main, screen_rect, Vector2(160.0, 84.0))
	_check(bool(game_screen.get("_options_open")), "mouse click on an options row keeps it open")
	_send_key(main, KEY_ESCAPE)
	_check(not bool(game_screen.get("_options_open")), "escape closes the options screen")

	# Mouse avança o título normalmente, sem ligar o modo toque.
	_send_mouse(main, screen_rect, Vector2(160.0, 100.0))
	_check(flow.state == FlowScript.State.SIGN_ON, "mouse click advances title to sign-on")
	_check(
		not bool(game_screen.get("_touch_mode")),
		"mouse click does not enable the on-screen keyboard"
	)

	# Clique de mouse no sign-on é consumido sem digitar nada.
	_send_mouse(main, screen_rect, Vector2(160.0, 100.0))
	_check(
		not bool(game_screen.get("_touch_mode")),
		"second mouse click keeps the on-screen keyboard off"
	)
	_check(flow.detective_name == "", "mouse click on sign-on types nothing")

	# Nas coordenadas do teclado invisível também não pode haver tecla fantasma.
	_send_mouse(main, screen_rect, Vector2(20.0, 155.0))
	_check(
		not bool(game_screen.get("_touch_mode")),
		"mouse click over the hidden keyboard keeps touch mode off"
	)
	_check(
		flow.detective_name == "",
		"mouse click over the hidden keyboard types no phantom key"
	)

	# Toque real liga o teclado gráfico e digita (comportamento da F10b).
	_send_touch(main, screen_rect, Vector2(160.0, 100.0))
	_check(bool(game_screen.get("_touch_mode")), "real touch enables the on-screen keyboard")
	_send_touch(main, screen_rect, Vector2(20.0, 155.0))
	_check(flow.detective_name == "A", "real touch keyboard types a letter")

	# Mouse continua acionando os menus da cidade.
	_check(bool(main.call("start_game", 1986)), "flow restarts for the mouse menu check")
	flow = game_screen.get("flow") as FlowScript
	_send_key(main, KEY_ENTER)
	for letter: String in ["T", "E", "S", "T"]:
		_send_key(main, letter.unicode_at(0))
	_send_key(main, KEY_ENTER)
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(flow.state == FlowScript.State.CITY, "keyboard reaches the city for the mouse menu check")
	_send_mouse(main, screen_rect, Vector2(221.0, 183.0))
	_check(
		flow.screen == FlowScript.Screen.WARRANT,
		"mouse click opens the warrant menu in the city"
	)

	root.remove_child(main)
	main.free()


func _test_f16_opaque_panels() -> void:
	_section("f16_panels")

	# Geometria fixa do painel de conexões (F16) para 2, 3 e 4 destinos.
	for count: int in [2, 3, 4]:
		var layout: Dictionary = GameScreenScript.connections_panel_layout(count)
		_check(
			layout.get("frame", Rect2()) == Rect2(32.0, 33.0, 112.0, 54.0),
			"F16: painel de conexoes com %d destinos usa a moldura medida" % count
		)
		_check(
			layout.get("inner", Rect2()) == Rect2(36.0, 37.0, 104.0, 46.0),
			"F16: interior preto medido para %d destinos" % count
		)
		_check(int(layout.get("border", 0)) == 4, "F16: moldura de 4 px para %d destinos" % count)
		_check(
			is_equal_approx(float(layout.get("center_x", 0.0)), 87.5),
			"F16: destinos centralizados em x=87.5 para %d destinos" % count
		)
		var expected_y: Array = []
		for index: int in range(count):
			expected_y.append(39.0 + float(index) * 11.0)
		var layout_y: Array = layout.get("line_y", []) as Array
		_check(
			layout_y == expected_y,
			"F16: linhas alinhadas pelo topo em 39+11*i para %d destinos" % count
		)

	var four: Dictionary = GameScreenScript.connections_panel_layout(4)
	_check(
		(four.get("line_y", []) as Array) == [39.0, 50.0, 61.0, 72.0],
		"F16: quatro linhas medidas em 39/50/61/72"
	)
	# Origens das tintas medidas na captura: Reykjavik (avanço 57) em x=60,
	# Rio de Janeiro (84) em x=46, Bangkok/Baghdad (49) em x=64.
	_check(GameScreenScript.connections_line_origin(57) == 60, "F16: origem x=60 para Reykjavik")
	_check(GameScreenScript.connections_line_origin(84) == 46, "F16: origem x=46 para Rio de Janeiro")
	_check(GameScreenScript.connections_line_origin(49) == 64, "F16: origem x=64 para Bangkok/Baghdad")

	# A ordem pura do helper opaco é preencher (preto) e só depois a moldura
	# (branca); os chamadores desenham o texto depois do par.
	var ops: Array = GameScreenScript.opaque_panel_ops(Rect2(6.0, 128.0, 308.0, 62.0), 1)
	_check(ops.size() == 2, "F16: painel opaco tem duas operacoes")
	if ops.size() == 2:
		var fill: Dictionary = ops[0] as Dictionary
		var frame: Dictionary = ops[1] as Dictionary
		var fill_rect: Rect2 = fill.get("rect", Rect2())
		var fill_color: Color = fill.get("color", Color())
		var frame_rect: Rect2 = frame.get("rect", Rect2())
		var frame_color: Color = frame.get("color", Color())
		_check(
			str(fill.get("op", "")) == "fill"
				and fill_rect == Rect2(6.0, 128.0, 308.0, 62.0)
				and fill_color == GameScreenScript.CGA_BLACK,
			"F16: preenchimento preto cobre a caixa antes da moldura"
		)
		_check(
			str(frame.get("op", "")) == "frame"
				and frame_rect == Rect2(6.0, 128.0, 308.0, 62.0)
				and frame_color == GameScreenScript.CGA_WHITE
				and int(frame.get("thickness", 0)) == 1,
			"F16: moldura branca desenhada depois do preenchimento"
		)

	var warrant_ops: Array = GameScreenScript.opaque_panel_ops(Rect2(6.0, 126.0, 308.0, 64.0), 1)
	_check(
		warrant_ops.size() == 2 and str((warrant_ops[0] as Dictionary).get("op", "")) == "fill",
		"F16: mensagem do Interpol usa a mesma ordem opaca"
	)


func _f6_ensure_pack() -> bool:
	if _f6_pack_checked:
		return _f6_pack != null
	_f6_pack_checked = true
	_f6_pack = _load_f5_pack()
	if _f6_pack == null or not _f6_pack.has_program_data():
		if _f5_program_data_present():
			_check(false, "generated pack with data/program.json loads")
		else:
			print("  SKIP  generated pack without playable program data")
		_f6_pack = null
		return false
	_f6_city_map = {}
	for city_value: Variant in _f6_pack.get_cities():
		if typeof(city_value) != TYPE_DICTIONARY:
			continue
		var city: Dictionary = city_value as Dictionary
		var stem: String = str(city.get("stem", ""))
		var data: Dictionary = _f6_pack.load_city_data(stem)
		if not data.is_empty():
			_f6_city_map[stem] = data
	return true


func _f6_engine(seed_value: int, actual_suspect: int, solved: int, city_stem: String = "athens") -> EngineScript:
	if _f6_pack == null:
		return null
	var engine: EngineScript = EngineScript.new()
	var ok: bool = engine.start(
		seed_value,
		city_stem,
		actual_suspect,
		_f6_pack.get_cities(),
		_f6_city_map,
		_f6_pack.load_program_data(),
		"TESTER",
		solved,
		1
	)
	if not ok:
		return null
	return engine


func _f6_set_warrant(engine: EngineScript, suspect_index: int) -> void:
	var suspect: Dictionary = engine.suspects[suspect_index] as Dictionary
	var attributes: Array = suspect.get("attributes", []) as Array
	engine.warrant_fields[0] = int(suspect.get("sex", 1))
	for index: int in range(4):
		engine.warrant_fields[index + 1] = int(attributes[index])


func _f6_flow_set_warrant(flow: FlowScript, suspect_index: int) -> void:
	var suspect: Dictionary = flow.engine.suspects[suspect_index] as Dictionary
	var attributes: Array = suspect.get("attributes", []) as Array
	var desired: Array[int] = [int(suspect.get("sex", 1))]
	for index: int in range(4):
		desired.append(int(attributes[index]))
	for field: int in range(5):
		flow.warrant_field_index = field
		var guard: int = 0
		while flow.engine.warrant_fields[field] != desired[field] and guard < 12:
			flow.warrant_change(1)
			guard += 1


func _f6_bfs(adjacency: Array, start: int, goal: int) -> Array[int]:
	var previous: Dictionary = {start: -1}
	var queue: Array[int] = [start]
	var head: int = 0
	while head < queue.size():
		var node: int = queue[head]
		head += 1
		if node == goal:
			break
		for neighbor_value: Variant in adjacency[node] as Array:
			var neighbor: int = int(neighbor_value)
			if previous.has(neighbor):
				continue
			previous[neighbor] = node
			queue.append(neighbor)
	if not previous.has(goal):
		return []
	var path: Array[int] = []
	var cursor: int = goal
	while cursor != -1:
		path.push_front(cursor)
		cursor = int(previous[cursor])
	return path


func _f6_follow(engine: EngineScript) -> bool:
	var guard: int = 0
	while guard < 30 and not engine.finished:
		guard += 1
		if engine.city_index == engine.suspect_city_index and engine.hideout_location > 0:
			return true
		var path: Array[int] = _f6_bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
		if path.size() < 2:
			return false
		if not engine.travel_to(path[1]):
			return false
	return engine.city_index == engine.suspect_city_index and engine.hideout_location > 0


func _f6_run_success(seed_value: int, actual_suspect: int, solved: int, city_stem: String = "athens") -> EngineScript:
	var engine: EngineScript = _f6_engine(seed_value, actual_suspect, solved, city_stem)
	if engine == null:
		return null
	_f6_set_warrant(engine, actual_suspect)
	var warrant: Dictionary = engine.compute_warrant()
	if int(warrant.get("result", 0)) != EngineScript.WarrantResult.ONE:
		return null
	if int(warrant.get("suspect_index", -1)) != actual_suspect:
		return null
	if not _f6_follow(engine):
		return null
	engine.investigate(engine.hideout_location)
	return engine


func _f6_flow_to_city(
	seed_value: int,
	solved: int = 0,
	actual_suspect: int = -1,
	case_state: int = -1,
	rng_mode: String = RngFactoryScript.MODE_CLASSIC
) -> FlowScript:
	if _f6_pack == null:
		return null
	var flow: FlowScript = FlowScript.new()
	flow.configure(_f6_pack.load_program_data())
	flow.set_case_data(_f6_city_map)
	if not flow.start(seed_value, _f6_pack.get_cities(), rng_mode):
		return null
	if case_state >= 0:
		# Checkpoint do inicio de caso (decisao F11): o original consome bipes
		# variaveis no titulo/sign-on; o vetor fixa o estado do LCG.
		if not flow._rng.set_state(case_state) or not flow._draw_case():
			return null
	if not flow.attach_city(_f6_pack.load_city_data(flow.city_stem)):
		return null
	flow.advance_to_sign_on()
	var name_text: String = "TESTER"
	for index: int in range(name_text.length()):
		flow.type_character(name_text.substr(index, 1))
	if not flow.submit_name():
		return null
	flow._detective_solved = solved
	if actual_suspect >= 0:
		flow.suspect_index = actual_suspect
	while flow.state == FlowScript.State.ASSIGNMENT:
		flow.advance()
	return flow


func _f6_flow_chase(flow: FlowScript) -> bool:
	var engine: EngineScript = flow.engine
	var guard: int = 0
	while guard < 40 and not engine.finished:
		guard += 1
		if engine.city_index == engine.suspect_city_index and engine.hideout_location > 0:
			return true
		if flow.screen != FlowScript.Screen.CITY_MENU:
			flow.close_screen()
		if flow.city_menu_activate(1) != "travel":
			return false
		var path: Array[int] = _f6_bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
		if path.size() < 2:
			return false
		var target_stem: String = engine.get_city_stem(path[1])
		var entries: Array = flow.get_travel_entries()
		var found: int = -1
		for index: int in range(entries.size()):
			if str((entries[index] as Dictionary).get("stem", "")) == target_stem:
				found = index
		if found < 0:
			return false
		flow.travel_index = found
		if not flow.travel_confirm():
			return false
	return engine.city_index == engine.suspect_city_index and engine.hideout_location > 0


## Variante 1990: nao ha prova de um `hideout_location` separado; o teste
## para na cidade do suspeito e marca o local 1 para exercitar o desfecho.
func _f6_flow_chase_1990(flow: FlowScript) -> bool:
	var engine: EngineScript = flow.engine
	var guard: int = 0
	while guard < 40 and not engine.finished:
		guard += 1
		if engine.city_index == engine.suspect_city_index:
			return true
		if flow.screen != FlowScript.Screen.CITY_MENU:
			flow.close_screen()
		if flow.city_menu_activate(1) != "travel":
			return false
		var path: Array[int] = _f6_bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
		if path.size() < 2:
			return false
		var target_stem: String = engine.get_city_stem(path[1])
		var entries: Array = flow.get_travel_entries()
		var found: int = -1
		for index: int in range(entries.size()):
			if str((entries[index] as Dictionary).get("stem", "")) == target_stem:
				found = index
		if found < 0:
			return false
		flow.travel_index = found
		if not flow.travel_confirm():
			return false
	return engine.city_index == engine.suspect_city_index


func _test_f6_case_engine() -> void:
	_section("f6_case_engine")
	if not _f6_ensure_pack():
		return

	var initial: EngineScript = _f6_engine(1986, 1, 0, "athens")
	_check(initial != null, "engine starts from a fixed seed")
	if initial == null:
		return
	var snapshot: Dictionary = initial.snapshot()
	# Valores dourados do seed 1986 (cidade Atenas, suspeito 1, 0 casos).
	_check(str(snapshot.get("city", "")) == "athens", "golden 1986: initial city is athens")
	_check(str(snapshot.get("suspect_city", "")) == "moroni", "golden 1986: suspect moved to moroni")
	_check(str(snapshot.get("previous_city", "")) == "athens", "golden 1986: previous city is athens")
	_check(int(snapshot.get("moves_used", -1)) == 1, "golden 1986: first move consumed")
	_check(int(snapshot.get("move_budget", -1)) == 4, "golden 1986: rookie budget is four moves")
	_check(int(snapshot.get("clock_minutes", -1)) == 540, "golden 1986: clock starts Monday 9 a.m.")
	var clue_state: Array = snapshot.get("clues", []) as Array
	_check(clue_state.size() == 3, "golden 1986: three local clues are generated")
	if clue_state.size() == 3:
		_check(int((clue_state[0] as Dictionary).get("category", 0)) == 4, "golden 1986: clue 1 category")
		_check(int((clue_state[1] as Dictionary).get("category", 0)) == 6, "golden 1986: clue 2 category")
		_check(int((clue_state[2] as Dictionary).get("category", 0)) == 1, "golden 1986: clue 3 category")
		_check(
			str((clue_state[0] as Dictionary).get("location", "")) == "Sport Club",
			"golden 1986: clue location follows the category"
		)

	var replay: EngineScript = _f6_engine(1986, 1, 0, "athens")
	_check(replay != null and replay.snapshot() == snapshot, "same seed replays the same initial state")
	var other: EngineScript = _f6_engine(1987, 1, 0, "athens")
	_check(other != null and other.snapshot() != snapshot, "a different seed diverges")

	# A fórmula 1986 continua intacta: |dx|+|dy| sobre 50, mais 3 horas (0x106ef).
	var classic_origin: Dictionary = _f6_city_map.get("athens", {}) as Dictionary
	var classic_geo: Dictionary = classic_origin.get("city", {}) as Dictionary
	var classic_hours_ok: bool = true
	for neighbor_value: Variant in initial.get_neighbors():
		var neighbor_index: int = int(neighbor_value)
		var neighbor_city: Dictionary = _f6_city_map.get(
			initial.get_city_stem(neighbor_index), {}
		) as Dictionary
		var neighbor_geo: Dictionary = neighbor_city.get("city", {}) as Dictionary
		var classic_delta: int = absi(
			int(neighbor_geo.get("map_a", 0)) - int(classic_geo.get("map_a", 0))
		)
		classic_delta += absi(
			int(neighbor_geo.get("map_b", 0)) - int(classic_geo.get("map_b", 0))
		)
		if initial.get_travel_hours(neighbor_index) != classic_delta / 50 + 3:
			classic_hours_ok = false
	_check(classic_hours_ok, "1986 travel hours keep |dx|+|dy| over 50 plus 3")

	_f6_set_warrant(initial, 1)
	var warrant: Dictionary = initial.compute_warrant()
	_check(
		int(warrant.get("result", 0)) == EngineScript.WarrantResult.ONE
		and int(warrant.get("suspect_index", -1)) == 1,
		"warrant computer narrows the five fields to one suspect"
	)
	_check(initial.clock.elapsed_minutes == 540 + 180, "computing a warrant costs three hours")

	var success: EngineScript = _f6_run_success(1986, 1, 0)
	_check(success != null, "full case can be played to a success")
	if success != null:
		_check(success.outcome == EngineScript.Outcome.SUCCESS, "success outcome is reported")
		_check(success.get_solved_cases() == 1, "success increments the solved cases")
		_check(success.rank_level_after == 2 and success.promoted, "first success promotes to level 2")
		_check(success.get_rank_name() == "Sleuth", "new rank name comes from rank levels")
		_check(success.clock.elapsed_minutes == 2400, "golden success ends at the expected clock")
		_check(success.get_city_stem() == "bangkok", "golden success arrest happens in bangkok")
		var success_snapshot: Dictionary = success.snapshot()
		_check(int(success_snapshot.get("outcome", 0)) == EngineScript.Outcome.SUCCESS, "success snapshot")
		_check(int(success_snapshot.get("solved_after", 0)) == 1, "success snapshot solved count")

		var replay_success: EngineScript = _f6_run_success(1986, 1, 0)
		_check(
			replay_success != null and replay_success.snapshot() == success_snapshot,
			"full case replays to the same final state"
		)

	var no_promotion: EngineScript = _f6_run_success(1986, 1, 5)
	if no_promotion == null:
		_check(false, "success at five solved cases is playable")
	else:
		_check(no_promotion.outcome == EngineScript.Outcome.SUCCESS, "later success outcome is reported")
		_check(no_promotion.get_solved_cases() == 6, "later success increments to six solved cases")
		_check(no_promotion.rank_level_after == 3, "rank stays on level 3")
		_check(not no_promotion.promoted, "same rank level is not a promotion")
		_check(no_promotion.get_rank_name() == "Private Eye", "rank name is Private Eye")

	var no_warrant: EngineScript = _f6_engine(1986, 1, 0, "athens")
	var empty_warrant: Dictionary = no_warrant.compute_warrant()
	_check(
		int(empty_warrant.get("result", 0)) == EngineScript.WarrantResult.MANY
		and no_warrant.warrant_suspect_index == -1,
		"blank fields match several suspects and issue no warrant"
	)
	_check(_f6_follow(no_warrant), "player can still reach the hideout without a warrant")
	no_warrant.investigate(no_warrant.hideout_location)
	_check(no_warrant.outcome == EngineScript.Outcome.NO_WARRANT, "arrest without warrant loses the case")
	_check(no_warrant.get_solved_cases() == 0, "no-warrant outcome keeps the solved count")

	var wrong: EngineScript = _f6_engine(1986, 1, 0, "athens")
	var wrong_index: int = -1
	for candidate: int in range(2, 10):
		_f6_set_warrant(wrong, candidate)
		var candidate_warrant: Dictionary = wrong.compute_warrant()
		if (
			int(candidate_warrant.get("result", 0)) == EngineScript.WarrantResult.ONE
			and int(candidate_warrant.get("suspect_index", -1)) == candidate
		):
			wrong_index = candidate
			break
	_check(wrong_index > 0, "a unique warrant can be issued for another suspect")
	if wrong_index > 0:
		_check(_f6_follow(wrong), "player reaches the real hideout with a wrong warrant")
		if wrong.hideout_location > 0:
			wrong.investigate(wrong.hideout_location)
		_check(wrong.outcome == EngineScript.Outcome.WRONG_SUSPECT, "wrong suspect loses the case")
		_check(wrong.get_solved_cases() == 0, "wrong-suspect outcome keeps the solved count")

	var carmen: EngineScript = _f6_run_success(11, 0, 13)
	_check(carmen != null, "Carmen case can be played to the end")
	if carmen != null:
		_check(carmen.suspect_index == 0, "at thirteen solved cases the suspect is Carmen")
		_check(carmen.outcome == EngineScript.Outcome.CARMEN, "Carmen outcome is reported")
		_check(carmen.get_solved_cases() == 13, "Carmen outcome does not add a solved case")
		_check(carmen.rank_level_after == 5, "Carmen case keeps the top rank level")

	var timed: EngineScript = _f6_engine(7, 1, 0, "athens")
	var hops: int = 0
	while not timed.finished and hops < 400:
		hops += 1
		var neighbors: Array = timed.get_neighbors()
		if neighbors.is_empty():
			break
		timed.travel_to(int(neighbors[0]))
	_check(timed.finished and timed.outcome == EngineScript.Outcome.TIMEOUT, "timeout ends the case")
	_check(timed.clock.elapsed_minutes == 9720, "timeout happens Sunday 5 p.m.")
	_check(timed.get_solved_cases() == 0, "timeout keeps the solved count")


func _test_f6_flow_case_loop() -> void:
	_section("f6_flow_case")
	if not _f6_ensure_pack():
		return

	var flow: FlowScript = _f6_flow_to_city(1986, 0, 1)
	_check(flow != null, "flow reaches the city with an active case engine")
	if flow == null:
		return
	_check(flow.engine != null, "case engine initialised from the flow")
	_check(flow.get_state_name() == "city", "flow still reports the city state")
	_check(flow.get_screen_name() == "city_menu", "city menu is the first sub-screen")
	_check(flow.engine.get_city_stem() == flow.city_stem, "engine starts in the assigned city")
	_check(flow.city_menu_activate(0) == "connections", "connections option toggles the panel")
	_check(flow.connections_visible, "connections are visible after the toggle")
	flow.city_menu_activate(0)
	_check(not flow.connections_visible, "connections toggle back off")

	_check(flow.city_menu_activate(3) == "warrant", "Interpol opens the warrant computer")
	_check(flow.screen == FlowScript.Screen.WARRANT, "warrant screen is active")
	_f6_flow_set_warrant(flow, 1)
	var warrant: Dictionary = flow.warrant_compute()
	_check(int(warrant.get("result", 0)) == EngineScript.WarrantResult.ONE, "warrant issued in the flow")
	_check(flow.get_warrant_summary() == flow.engine.get_suspect_name_for(1), "warrant names the suspects")
	_check(not flow.warrant_message.is_empty(), "warrant screen has result text")
	flow.close_screen()

	var before_city: String = flow.engine.get_city_stem()
	var before_clock: int = flow.engine.clock.elapsed_minutes
	_check(flow.city_menu_activate(1) == "travel", "depart opens the travel menu")
	_check(flow.get_travel_count() > 0, "travel menu lists a neighbor")
	flow.travel_index = 0
	_check(flow.travel_confirm(), "travel confirms a neighbor")
	_check(flow.engine.get_city_stem() != before_city, "travel changes the city")
	_check(flow.engine.clock.elapsed_minutes > before_clock, "travel advances the clock")
	_check(
		flow.city_stem == flow.engine.get_city_stem(),
		"F20: flow city stem follows travel"
	)
	_check(
		flow.city_name == flow.engine.get_city_name(),
		"F20: flow city name follows travel"
	)
	_check(
		flow.city_description == flow.engine.city_description,
		"F20: flow city description follows travel"
	)

	_check(_f6_flow_chase(flow), "flow can chase the suspect to the hideout")
	_check(flow.city_menu_activate(2) == "map", "investigate opens the city map")
	_check(flow.get_clue_count() >= 1, "city map lists generated clue locations")
	flow.map_index = flow.engine.hideout_location - 1
	flow.map_confirm()
	_check(flow.screen == FlowScript.Screen.OUTCOME, "arrest opens the outcome screen")
	_check(flow.engine.outcome == EngineScript.Outcome.SUCCESS, "flow case ends in success")
	_check(flow.roster.size() == 1, "roster holds the signed detective")
	if flow.roster.size() == 1:
		_check(int((flow.roster[0] as Dictionary).get("solved", -1)) == 1, "roster records the solved case")
	_check(flow.get_rank_name() == "Sleuth", "header rank follows the roster")
	_check(flow.get_outcome_page_text() != "", "outcome epilogue has text")
	_check(flow.get_outcome_page_count() == 5, "success epilogue has the original five pages")
	var item_cited: bool = false
	for page: String in flow.outcome_pages:
		if FontScript.clean_text(page).contains(flow.item_name):
			item_cited = true
	_check(item_cited, "success epilogue cites the stolen item from the assignment")

	var page_guard: int = 0
	while flow.screen == FlowScript.Screen.OUTCOME and page_guard < 10:
		page_guard += 1
		flow.outcome_advance()
	_check(flow.screen == FlowScript.Screen.NEXT_CASE, "epilogue reaches the next-case prompt")
	_check(flow.next_case_prompt_text().contains("TESTER"), "next-case prompt names the detective")

	var old_seed: int = flow.seed
	_check(flow.next_case_answer(true), "answering yes starts the next case")
	_check(flow.state == FlowScript.State.ASSIGNMENT, "next case returns to assignment")
	_check(flow.get_case_number() == 2, "case number increments")
	_check(flow.detective_name == "TESTER", "detective name survives the next case")
	_check(flow.seed != old_seed, "next case checkpoints the advanced session state")
	flow.attach_city(_f6_pack.load_city_data(flow.city_stem))
	flow.refresh_assignment_pages()
	_check(flow.pages.size() == 4, "next case rebuilds four assignment pages")
	for _page: int in range(4):
		flow.advance()
	_check(flow.state == FlowScript.State.CITY and flow.engine != null, "next case reaches the city")
	_check(flow.roster.size() == 1, "roster survives the next case")
	flow.screen = FlowScript.Screen.NEXT_CASE
	_check(flow.next_case_answer(false), "answering no returns to the title")
	_check(flow.state == FlowScript.State.TITLE, "title state after declining a new case")
	_check(flow.detective_name == "", "name is cleared on return to title")

	var carmen_flow: FlowScript = _f6_flow_to_city(11, 13, -1)
	_check(carmen_flow != null, "Carmen case flow starts")
	if carmen_flow == null:
		return
	_check(carmen_flow.engine.suspect_index == 0, "flow selects Carmen at thirteen solved cases")
	_check(carmen_flow.city_menu_activate(3) == "warrant", "Carmen warrant screen opens")
	_f6_flow_set_warrant(carmen_flow, 0)
	var carmen_warrant: Dictionary = carmen_flow.warrant_compute()
	_check(
		int(carmen_warrant.get("result", 0)) == EngineScript.WarrantResult.ONE,
		"Carmen warrant is unique"
	)
	carmen_flow.close_screen()
	_check(_f6_flow_chase(carmen_flow), "flow chases Carmen to the hideout")
	carmen_flow.city_menu_activate(2)
	carmen_flow.map_index = carmen_flow.engine.hideout_location - 1
	carmen_flow.map_confirm()
	_check(carmen_flow.engine.outcome == EngineScript.Outcome.CARMEN, "flow catches Carmen")
	_check(carmen_flow.roster.is_empty(), "retired detective leaves the roster")
	_check(carmen_flow.hall_of_fame.size() == 1, "retired detective enters the hall of fame")
	if carmen_flow.hall_of_fame.size() == 1:
		_check(
			str((carmen_flow.hall_of_fame[0] as Dictionary).get("name", "")) == "TESTER",
			"hall of fame records the detective name"
		)


func _f11_outcome_value(name: String) -> int:
	match name:
		"timeout":
			return EngineScript.Outcome.TIMEOUT
		"no_warrant":
			return EngineScript.Outcome.NO_WARRANT
		"wrong_suspect":
			return EngineScript.Outcome.WRONG_SUSPECT
		"success":
			return EngineScript.Outcome.SUCCESS
		"carmen":
			return EngineScript.Outcome.CARMEN
		_:
			return EngineScript.Outcome.NONE


## Confere os campos do snapshot do motor contra um vetor do modelo Python
## (`tools/case_loop_model.py`). A descricao entra por hash para nao embutir
## texto do jogo no teste.
func _f11_snapshot_matches(
	snapshot: Dictionary,
	expected: Dictionary,
	description_sha: String
) -> bool:
	if str(snapshot.get("city", "")) != str(expected.get("city", "")):
		return false
	if int(snapshot.get("seed", -1)) != int(expected.get("seed", -2)):
		return false
	if str(snapshot.get("suspect_city", "")) != str(expected.get("suspect_city", "")):
		return false
	if str(snapshot.get("previous_city", "")) != str(expected.get("previous_city", "")):
		return false
	if int(snapshot.get("moves_used", -1)) != int(expected.get("moves_used", -2)):
		return false
	if int(snapshot.get("move_budget", -1)) != int(expected.get("move_budget", -2)):
		return false
	if int(snapshot.get("clock_minutes", -1)) != int(expected.get("clock_minutes", -2)):
		return false
	if int(snapshot.get("hideout", -1)) != int(expected.get("hideout", -2)):
		return false
	if int(snapshot.get("solved_after", -1)) != int(expected.get("solved_after", -2)):
		return false
	if int(snapshot.get("rank_level", -1)) != int(expected.get("rank_level", -2)):
		return false
	if int(snapshot.get("outcome", -1)) != _f11_outcome_value(str(expected.get("outcome", ""))):
		return false
	if int(snapshot.get("suspect_index", -1)) != int(expected.get("suspect", -2)):
		return false
	if str(snapshot.get("city_description", "")).sha256_text() != description_sha:
		return false
	var clues: Array = snapshot.get("clues", []) as Array
	var expected_clues: Array = expected.get("clues", []) as Array
	if clues.size() != expected_clues.size():
		return false
	for index: int in range(clues.size()):
		var clue: Dictionary = clues[index] as Dictionary
		var expected_clue: Dictionary = expected_clues[index] as Dictionary
		if int(clue.get("category", -1)) != int(expected_clue.get("category", -2)):
			return false
		if str(clue.get("location", "")) != str(expected_clue.get("location", "")):
			return false
	return true


func _f11_arrest(flow: FlowScript, warrant_target: int) -> bool:
	if flow.city_menu_activate(3) != "warrant":
		return false
	if warrant_target >= 0:
		_f6_flow_set_warrant(flow, warrant_target)
	var warrant: Dictionary = flow.warrant_compute()
	if warrant_target >= 0:
		if (
			int(warrant.get("result", 0)) != EngineScript.WarrantResult.ONE
			or int(warrant.get("suspect_index", -1)) != warrant_target
		):
			return false
	flow.close_screen()
	if not _f6_flow_chase(flow):
		return false
	if flow.city_menu_activate(2) != "map":
		return false
	flow.map_index = flow.engine.hideout_location - 1
	flow.map_confirm()
	return flow.screen == FlowScript.Screen.OUTCOME


func _test_f11_golden_vectors() -> void:
	_section("f11_golden")
	if not _f6_ensure_pack():
		return

	# Grafo da sessao (0x10a7c) para o estado LCG de 1986.
	var expected_graph: Array = [
		[14, 15, 20], [29, 14, 24, 13], [28, 11, 18, 6], [10, 4, 5, 24],
		[16, 3, 8], [12, 6, 3], [7, 5, 15, 2], [6, 8, 25], [21, 7, 4],
		[11, 10, 14, 26], [3, 9, 19], [9, 2, 16], [5, 13, 26],
		[18, 12, 21, 1], [0, 1, 9], [23, 0, 6], [4, 17, 11],
		[19, 16, 22, 23], [13, 19, 2], [17, 18, 10], [22, 21, 0],
		[8, 20, 13], [20, 27, 17], [15, 24, 17], [25, 23, 1, 3],
		[24, 26, 7], [27, 25, 12, 9], [26, 22, 28], [2, 29, 27], [1, 28],
	]
	var initial_flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	_check(initial_flow != null, "F11: session flow reaches the first city")
	if initial_flow == null:
		return
	_check(initial_flow.city_stem == "buenosai", "F11: initial session city is buenosai")
	_check(initial_flow.suspect_index == 5, "F11: initial session suspect draw is 5")
	_check(initial_flow.item_name == "the Sword of San Martin", "F11: item drawn from the initial city")
	_check(initial_flow.seed == 39735, "F11: case checkpoint is LCG state 39735")
	_check(initial_flow._adjacency == expected_graph, "F11: session travel graph matches the model")
	_check(initial_flow.engine != null, "F11: initial case engine started")
	if initial_flow.engine == null:
		return
	var initial_expected: Dictionary = {
		"city": "buenosai",
		"seed": 39735,
		"suspect": 5,
		"suspect_city": "london",
		"previous_city": "buenosai",
		"moves_used": 1,
		"move_budget": 4,
		"clock_minutes": 540,
		"clues": [
			{"category": 9, "location": "Palace"},
			{"category": 12, "location": "Foreign Ministry"},
			{"category": 4, "location": "Sport Club"},
		],
		"hideout": 0,
		"outcome": "none",
		"solved_after": 0,
		"rank_level": 1,
	}
	_check(
		_f11_snapshot_matches(
			initial_flow.engine.snapshot(),
			initial_expected,
			"031f71063fcc8e3a1d764d8cc2568ad1eacbf2d989147f3f8b73ddb48d65e634"
		),
		"F11: initial case snapshot matches the model vector"
	)
	_check(initial_flow.city_description != "", "F11: city description drawn on entry")

	# Replay da mesma semente: mesmo grafo e mesmo estado inicial.
	var replay_flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	_check(replay_flow != null, "F11: replay flow reaches the first city")
	if replay_flow != null:
		_check(replay_flow._adjacency == expected_graph, "F11: replay rebuilds the same graph")
		_check(
			replay_flow.engine.snapshot() == initial_flow.engine.snapshot(),
			"F11: replay reproduces the same initial snapshot"
		)

	# Segundo caso na mesma sessao: novo checkpoint, mesmo grafo.
	var second: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if second == null:
		_check(false, "F11: second-case flow starts")
	else:
		var graph_before: Array = (second._adjacency as Array).duplicate(true)
		second.screen = FlowScript.Screen.NEXT_CASE
		_check(second.next_case_answer(true), "F11: session advances to the second case")
		_check(second.get_case_number() == 2, "F11: second case number is 2")
		_check(second.city_stem == "bangkok", "F11: second case city is bangkok")
		_check(second.suspect_index == 3, "F11: second case suspect draw is 3")
		_check(second.item_name == "the Queen's Siamese cat", "F11: second case item is drawn")
		_check(second.seed == 13466, "F11: second case checkpoint is LCG state 13466")
		_check(second._adjacency == graph_before, "F11: session graph is built only once")

	# Desfecho 1/4: sucesso.
	var success: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if success == null:
		_check(false, "F11: success flow starts")
	else:
		var target: int = success.engine.suspect_index
		_check(_f11_arrest(success, target), "F11: success case reaches the hideout")
		var success_expected: Dictionary = {
			"city": "portmore",
			"seed": 39735,
			"suspect": 5,
			"suspect_city": "portmore",
			"previous_city": "singapor",
			"moves_used": 4,
			"move_budget": 4,
			"clock_minutes": 2340,
			"clues": [
				{"category": 5, "location": "Library"},
				{"category": 2, "location": "Hotel"},
				{"category": 1, "location": "Bank"},
			],
			"hideout": 1,
			"outcome": "success",
			"solved_after": 1,
			"rank_level": 2,
		}
		_check(
			_f11_snapshot_matches(
				success.engine.snapshot(),
				success_expected,
				"34902329451075fc6c82fbec082e1e31cb08c8e3c46ca5516bf3eee7dd0f9049"
			),
			"F11: success snapshot matches the model vector"
		)
		_check(success.engine.outcome == EngineScript.Outcome.SUCCESS, "F11: success outcome")
		_check(success.engine.promoted and success.engine.rank_level_after == 2, "F11: first success promotes")
		_check(success.get_outcome_page_count() == 5, "F11: success has five epilogue pages")
		_check(success.get_rank_name() == "Sleuth", "F11: promotion reaches Sleuth")

	# Desfecho 2/4: sem mandado.
	var no_warrant: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if no_warrant == null:
		_check(false, "F11: no-warrant flow starts")
	else:
		_check(_f11_arrest(no_warrant, -1), "F11: no-warrant case reaches the hideout")
		var no_warrant_expected: Dictionary = {
			"city": "portmore",
			"seed": 39735,
			"suspect": 5,
			"suspect_city": "portmore",
			"previous_city": "singapor",
			"moves_used": 4,
			"move_budget": 4,
			"clock_minutes": 2340,
			"clues": [
				{"category": 5, "location": "Library"},
				{"category": 2, "location": "Hotel"},
				{"category": 1, "location": "Bank"},
			],
			"hideout": 1,
			"outcome": "no_warrant",
			"solved_after": 0,
			"rank_level": 1,
		}
		_check(
			_f11_snapshot_matches(
				no_warrant.engine.snapshot(),
				no_warrant_expected,
				"34902329451075fc6c82fbec082e1e31cb08c8e3c46ca5516bf3eee7dd0f9049"
			),
			"F11: no-warrant snapshot matches the model vector"
		)
		_check(
			no_warrant.engine.outcome == EngineScript.Outcome.NO_WARRANT,
			"F11: no-warrant outcome"
		)
		_check(no_warrant.get_outcome_page_count() == 2, "F11: no-warrant has two epilogue pages")

	# Desfecho 3/4: suspeito errado.
	var wrong: FlowScript = null
	for candidate: int in range(2, 10):
		var probe: FlowScript = _f6_flow_to_city(1986, 0, -1)
		if probe == null:
			continue
		if _f11_arrest(probe, candidate):
			wrong = probe
			break
	_check(wrong != null, "F11: a wrong-suspect case can be played")
	if wrong != null:
		var wrong_expected: Dictionary = {
			"city": "portmore",
			"seed": 39735,
			"suspect": 5,
			"suspect_city": "portmore",
			"previous_city": "singapor",
			"moves_used": 4,
			"move_budget": 4,
			"clock_minutes": 2340,
			"clues": [
				{"category": 5, "location": "Library"},
				{"category": 2, "location": "Hotel"},
				{"category": 1, "location": "Bank"},
			],
			"hideout": 1,
			"outcome": "wrong_suspect",
			"solved_after": 0,
			"rank_level": 1,
		}
		_check(
			_f11_snapshot_matches(
				wrong.engine.snapshot(),
				wrong_expected,
				"34902329451075fc6c82fbec082e1e31cb08c8e3c46ca5516bf3eee7dd0f9049"
			),
			"F11: wrong-suspect snapshot matches the model vector"
		)
		_check(
			wrong.engine.outcome == EngineScript.Outcome.WRONG_SUSPECT,
			"F11: wrong-suspect outcome"
		)
		_check(wrong.get_outcome_page_count() == 2, "F11: wrong-suspect has two epilogue pages")

	# Desfecho 4/4: Carmen.
	var carmen: FlowScript = _f6_flow_to_city(11, 13, -1)
	if carmen == null:
		_check(false, "F11: Carmen flow starts")
	else:
		_check(carmen.engine.suspect_index == 0, "F11: Carmen is the actual suspect")
		_check(_f11_arrest(carmen, 0), "F11: Carmen case reaches the hideout")
		var carmen_expected: Dictionary = {
			"city": "reykjavi",
			"seed": 9374,
			"suspect": 0,
			"suspect_city": "reykjavi",
			"previous_city": "baghdad",
			"moves_used": 6,
			"move_budget": 6,
			"clock_minutes": 3480,
			"clues": [
				{"category": 4, "location": "Sport Club"},
				{"category": 6, "location": "Airport"},
				{"category": 7, "location": "Harbor"},
			],
			"hideout": 2,
			"outcome": "carmen",
			"solved_after": 13,
			"rank_level": 5,
		}
		_check(
			_f11_snapshot_matches(
				carmen.engine.snapshot(),
				carmen_expected,
				"2005a54329e3a64ab5bfdb2428838455cb046594a4755cf793772a21834b186c"
			),
			"F11: Carmen snapshot matches the model vector"
		)
		_check(carmen.engine.outcome == EngineScript.Outcome.CARMEN, "F11: Carmen outcome")
		_check(carmen.get_outcome_page_count() == 2, "F11: Carmen has two epilogue pages")
		_check(carmen.roster.is_empty(), "F11: Carmen retires the detective")
		_check(carmen.hall_of_fame.size() == 1, "F11: Carmen writes the HALLFAME")

	# Timeout: mesmo laco de viagens do modelo.
	var timed: FlowScript = _f6_flow_to_city(7, 0, -1)
	if timed == null:
		_check(false, "F11: timeout flow starts")
	else:
		var hops: int = 0
		while not timed.engine.finished and hops < 400:
			hops += 1
			var neighbors: Array = timed.engine.get_neighbors()
			if neighbors.is_empty():
				break
			timed.engine.travel_to(int(neighbors[0]))
		var timeout_expected: Dictionary = {
			"city": "buenosai",
			"seed": 1168,
			"suspect": 2,
			"suspect_city": "mexicoci",
			"previous_city": "cairo",
			"moves_used": 2,
			"move_budget": 4,
			"clock_minutes": 9780,
			"clues": [
				{"category": 9, "location": "Palace"},
				{"category": 3, "location": "Museum"},
				{"category": 10, "location": "Stock Exchange"},
			],
			"hideout": 0,
			"outcome": "timeout",
			"solved_after": 0,
			"rank_level": 1,
		}
		_check(
			_f11_snapshot_matches(
				timed.engine.snapshot(),
				timeout_expected,
				"8b97f594d80d76a6031d64eb3fa765158a220d02c8f2095a3ed6e7745ca3784f"
			),
			"F11: timeout snapshot matches the model vector"
		)
		_check(timed.engine.outcome == EngineScript.Outcome.TIMEOUT, "F11: timeout outcome")
		_check(timed.engine.clock.elapsed_minutes == 9780, "F11: timeout clock is Sunday 7 p.m.")
		_check(
			timed.engine.get_outcome_intro_pages(timed._strings).size() == 1,
			"F11: timeout has one epilogue page"
		)

	# Amostra DOSBox 0.74-3 com [0x7a] fixado (PIT patcheado para 27759): o
	# grafo da sessao e os draws do caso reproduzem a captura (CAIRO, Katherine
	# Drib, mascara de Tut, Piramides, pistas 11/10/6). O titulo/sign-on consome
	# 3566 bipes cuja contagem depende do tempo, entao o checkpoint do caso e o
	# estado LCG 10802; os bipes nao fazem parte do laco logico do caso.
	var dosbox: FlowScript = _f6_flow_to_city(27759, 0, -1, 10802)
	_check(dosbox != null, "F11: DOSBox checkpoint flow reaches the first city")
	if dosbox != null:
		_check(dosbox._adjacency.size() == 30, "F11: DOSBox session graph has 30 cities")
		_check(
			dosbox._adjacency[6] == [17, 9, 11],
			"F11: DOSBox Cairo neighbors match the capture"
		)
		_check(dosbox.city_stem == "cairo", "F11: DOSBox case starts in Cairo")
		_check(dosbox.suspect_index == 9, "F11: DOSBox suspect draw is 9")
		_check(dosbox.item_name == "King Tut's mask", "F11: DOSBox item is King Tut's mask")
		_check(dosbox.seed == 20976, "F11: DOSBox case checkpoint is LCG state 20976")
		_check(dosbox.engine != null, "F11: DOSBox case engine started")
		if dosbox.engine != null:
			var dosbox_expected: Dictionary = {
				"city": "cairo",
				"seed": 20976,
				"suspect": 9,
				"suspect_city": "newdelhi",
				"previous_city": "cairo",
				"moves_used": 1,
				"move_budget": 4,
				"clock_minutes": 540,
				"clues": [
					{"category": 11, "location": "Marketplace"},
					{"category": 10, "location": "Stock Exchange"},
					{"category": 6, "location": "Airport"},
				],
				"hideout": 0,
				"outcome": "none",
				"solved_after": 0,
				"rank_level": 1,
			}
			_check(
				_f11_snapshot_matches(
					dosbox.engine.snapshot(),
					dosbox_expected,
					"7a65d6a0da2f69aebf0793374ca77d13cf3e6bba593da9f5f787b74e70a49c1d"
				),
				"F11: DOSBox snapshot matches the capture"
			)
			_check(
				dosbox.engine.get_clue_display_text(0).sha256_text()
				== "643c01fab710447a80001881e823de7741cd1e7828a6c7e986dd1e7e5d5ef455",
				"F11: DOSBox clue text matches the capture"
			)

			# Rodada DOSBox com mandado e desfecho: preenche SEX=female,
			# HOBBY=mt. climbing, HAIR=brown, FEATURE=tattoo, AUTO=motorcycle,
			# computa (Katherine Drib, meio-dia) e segue a rota ate o desfecho.
			_check(
				dosbox.city_menu_activate(3) == "warrant",
				"F11: DOSBox warrant computer opens"
			)
			_f6_flow_set_warrant(dosbox, 9)
			var dosbox_warrant: Dictionary = dosbox.warrant_compute()
			_check(
				int(dosbox_warrant.get("result", 0)) == EngineScript.WarrantResult.ONE
				and int(dosbox_warrant.get("suspect_index", -1)) == 9,
				"F11: DOSBox warrant names Katherine Drib"
			)
			_check(
				dosbox.engine.clock.elapsed_minutes == 720,
				"F11: DOSBox warrant advances to Monday noon"
			)
			dosbox.close_screen()
			_check(_f6_flow_chase(dosbox), "F11: DOSBox warrant case reaches the hideout")
			_check(dosbox.city_menu_activate(2) == "map", "F11: DOSBox hideout map opens")
			dosbox.map_index = dosbox.engine.hideout_location - 1
			dosbox.map_confirm()
			_check(dosbox.screen == FlowScript.Screen.OUTCOME, "F11: DOSBox case reaches an outcome")
			var dosbox_success_expected: Dictionary = {
				"city": "london",
				"seed": 20976,
				"suspect": 9,
				"suspect_city": "london",
				"previous_city": "sydney",
				"moves_used": 4,
				"move_budget": 4,
				"clock_minutes": 2520,
				"clues": [
					{"category": 3, "location": "Museum"},
					{"category": 9, "location": "Palace"},
					{"category": 6, "location": "Airport"},
				],
				"hideout": 3,
				"outcome": "success",
				"solved_after": 1,
				"rank_level": 2,
			}
			_check(
				_f11_snapshot_matches(
					dosbox.engine.snapshot(),
					dosbox_success_expected,
					"1add1643558c17bacc67102cecb1cbe1628fefc1c4a3c0ddb691de2a615c75f7"
				),
				"F11: DOSBox success vector matches the capture"
			)
			_check(
				dosbox.engine.outcome == EngineScript.Outcome.SUCCESS,
				"F11: DOSBox success outcome"
			)
			_check(dosbox.get_rank_name() == "Sleuth", "F11: DOSBox promotion reaches Sleuth")
			_check(dosbox.get_outcome_page_count() == 5, "F11: DOSBox success has five epilogue pages")


func _test_f6_scene_city_input() -> void:
	_section("f6_input")

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		_check(false, "main scene instantiates for the F6 city")
		return
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		if _f5_program_data_present():
			_check(false, "game screen setup starts for the F6 city")
		else:
			print("  SKIP  generated pack without playable program data")
		root.remove_child(main)
		main.free()
		return
	var flow: FlowScript = game_screen.get("flow") as FlowScript
	_send_key(main, KEY_ENTER)
	for letter: String in ["T", "E", "S", "T"]:
		_send_key(main, letter.unicode_at(0))
	_send_key(main, KEY_ENTER)
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(flow.state == FlowScript.State.CITY, "keyboard reaches the city")
	_check(flow.engine != null, "scene city has an active case engine")
	if flow.engine == null:
		root.remove_child(main)
		main.free()
		return

	_send_key(main, KEY_2)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "key 2 opens the travel menu")
	_send_key(main, KEY_ESCAPE)
	_check(flow.screen == FlowScript.Screen.CITY_MENU, "escape closes the travel menu")
	var travel_before: String = flow.engine.get_city_stem()
	var texture_before: Texture2D = game_screen.get("_city_texture") as Texture2D
	_send_key(main, KEY_2)
	_send_key(main, KEY_ENTER)
	_check(
		flow.engine.get_city_stem() != travel_before,
		"F20: keyboard travel reaches the destination city"
	)
	_check(
		flow.city_stem == flow.engine.get_city_stem(),
		"F20: keyboard travel updates the flow city"
	)
	var texture_after: Texture2D = game_screen.get("_city_texture") as Texture2D
	_check(
		texture_after != null and texture_after != texture_before,
		"F20: travel reloads the city illustration"
	)
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU,
		"F20: travel returns to the city menu"
	)
	_send_key(main, KEY_3)
	_check(flow.screen == FlowScript.Screen.MAP, "key 3 opens the city map")
	_send_key(main, KEY_ESCAPE)
	_send_key(main, KEY_4)
	_check(flow.screen == FlowScript.Screen.WARRANT, "key 4 opens the warrant computer")
	_send_key(main, KEY_RIGHT)
	_check(flow.engine.warrant_fields[0] == 1, "right arrow cycles the first warrant field")
	_send_key(main, KEY_ESCAPE)
	_send_key(main, KEY_1)
	_check(flow.connections_visible, "key 1 toggles the connections panel")

	# Toque: linha do menu da cidade e depois uma linha do mandado.
	var screen_texture: TextureRect = main.get_node("ScreenTexture") as TextureRect
	var screen_rect: Rect2 = screen_texture.get_global_rect()
	_send_touch(main, screen_rect, Vector2(221.0, 183.0))
	_check(flow.screen == FlowScript.Screen.WARRANT, "touch on Interpol opens the warrant screen")
	_send_touch(main, screen_rect, Vector2(100.0, 45.0))
	_check(flow.engine.warrant_fields[0] == 2, "touch on a warrant field cycles its value")
	_send_touch(main, screen_rect, Vector2(100.0, 100.0))
	_check(not flow.warrant_message.is_empty(), "touch on compute shows the warrant result")
	_send_touch(main, screen_rect, Vector2(160.0, 190.0))
	_check(flow.screen == FlowScript.Screen.CITY_MENU, "touch on the footer returns to the city")

	root.remove_child(main)
	main.free()


## F21: o Investigate do original nao abre um popup. Ao chegar ao local, a
## testemunha e desenhada no painel direito e o jogo volta ao menu da cidade
## (captura `build/f11/inv_shots/02_inv_result.png`); o Enter seguinte volta a
## agir no menu. Viajar redesenha a cidade e apaga a mensagem.
func _test_f21_investigate_message() -> void:
	_section("f21_investigate")
	if not _f6_ensure_pack():
		return
	var flow: FlowScript = _f6_flow_to_city(1986)
	if flow == null or flow.engine == null:
		_check(false, "F21: caso inicial disponivel")
		return
	var safe_index: int = -1
	for index: int in range(flow.engine.clues.size()):
		if int(flow.engine.hideout_location) != index + 1:
			safe_index = index
			break
	_check(safe_index >= 0, "F21: existe local que nao e o esconderijo")
	if safe_index < 0:
		return
	_check(
		GameScreenScript.city_right_panel_text("descricao", "")
			== "descricao",
		"F21: sem mensagem, o painel direito mantem a descricao"
	)
	_check(
		GameScreenScript.city_right_panel_text("descricao", "Urchin:")
			== "Urchin:",
		"F21: a mensagem da testemunha substitui a descricao"
	)
	_check(str(flow.city_menu_activate(2)) == "map", "F21: Investigate abre o mapa")
	flow.map_index = safe_index
	var result: Dictionary = flow.map_confirm()
	_check(not result.is_empty(), "F21: investigar produz resultado")
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU,
		"F21: investigar volta ao menu da cidade"
	)
	_check(
		not flow.map_message.is_empty(),
		"F21: mensagem da testemunha vai para o painel direito"
	)
	_check(flow.menu_index == 2, "F21: o menu continua no item Investigate")
	# A sobreposicao do original nao apaga o painel direito ao reabrir o mapa.
	_check(str(flow.city_menu_activate(2)) == "map", "F21: Investigate reabre o mapa")
	_check(not flow.map_message.is_empty(), "F21: reabrir o mapa preserva a mensagem")
	_check(flow.close_screen(), "F21: Escape fecha o mapa")
	_check(not flow.map_message.is_empty(), "F21: voltar do mapa preserva a mensagem")
	_check(str(flow.city_menu_activate(1)) == "travel", "F21: Depart abre a viagem")
	_check(flow.travel_confirm(), "F21: viagem confirmada")
	_check(flow.map_message.is_empty(), "F21: viajar limpa a mensagem da testemunha")


func _test_f25c_investigate_testimony() -> void:
	_section("f25c_investigate_testimony")
	_check(
		GameScreenScript.right_panel_wrap_width("") == 128,
		"F25c: sem mensagem, o painel direito quebra a descricao em 128 px"
	)
	_check(
		GameScreenScript.right_panel_wrap_width("Urchin:") == 132,
		"F25c: com mensagem da testemunha, o painel direito quebra em 132 px"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var map_start: int = source.find("func _draw_map(")
	var map_end: int = source.find("func _draw_warrant()")
	var map_source: String = source.substr(map_start, map_end - map_start)
	_check(
		map_start >= 0 and map_end > map_start
			and map_source.contains("_draw_right_panel()")
			and not map_source.contains("flow.city_description"),
		"F25c: _draw_map desenha o painel P3 por _draw_right_panel (mensagem ou descricao)"
	)
	if not _f6_ensure_pack():
		return
	var flow: FlowScript = _f6_flow_to_city(1986)
	if flow == null or flow.engine == null:
		_check(false, "F25c: caso inicial disponivel")
		return
	var safe_index: int = -1
	for index: int in range(flow.engine.clues.size()):
		if int(flow.engine.hideout_location) != index + 1:
			safe_index = index
			break
	if safe_index < 0:
		_check(false, "F25c: existe local que nao e o esconderijo")
		return
	_check(
		GameScreenScript.city_right_panel_text(flow.city_description, flow.map_message)
			== flow.city_description,
		"F25c: antes de investigar, o P3 mostra a descricao da cidade"
	)
	_check(str(flow.city_menu_activate(2)) == "map", "F25c: Investigate abre o mapa")
	flow.map_index = safe_index
	_check(not flow.map_confirm().is_empty(), "F25c: investigar produz resultado")
	var testimony: String = flow.map_message
	_check(not testimony.is_empty(), "F25c: testemunha guardada em map_message")
	_check(str(flow.city_menu_activate(2)) == "map", "F25c: reabrir o Investigate")
	_check(flow.screen == FlowScript.Screen.MAP, "F25c: a tela e o Investigate")
	_check(
		GameScreenScript.city_right_panel_text(flow.city_description, flow.map_message)
			== testimony and testimony != flow.city_description,
		"F25c: ao reabrir o Investigate, o P3 continua com a testemunha"
	)
	_check(
		GameScreenScript.right_panel_wrap_width(flow.map_message) == 132,
		"F25c: a testemunha no P3 usa a quebra de 132 px"
	)
	_check(flow.close_screen(), "F25c: Escape fecha o Investigate")
	_check(
		GameScreenScript.city_right_panel_text(flow.city_description, flow.map_message)
			== testimony,
		"F25c: voltar a cidade mantem a testemunha no P3"
	)
	_check(str(flow.city_menu_activate(1)) == "travel", "F25c: Depart abre a viagem")
	_check(flow.travel_confirm(), "F25c: viagem confirmada")
	_check(
		GameScreenScript.city_right_panel_text(flow.city_description, flow.map_message)
			== flow.city_description,
		"F25c: viajar devolve a descricao da cidade ao P3"
	)


func _test_f7_pc_speaker() -> void:
	_section("f7_pc_speaker")

	_check(PcSpeakerScript.PIT_HZ == 0x1234DE, "PIT frequency is 1193182 Hz")
	_check(PcSpeakerScript.TIMER_DIVISOR == 0x4000, "timer divisor matches 0x10d01")
	_check(
		is_equal_approx(PcSpeakerScript.tick_hz(), 72.8260498046875),
		"timer tick rate is 72.82605 Hz"
	)
	_check(
		is_equal_approx(PcSpeakerScript.tick_seconds(), 16384.0 / 1193182.0),
		"tick duration is divisor/PIT"
	)
	_check(
		is_equal_approx(PcSpeakerScript.duration_seconds(18), 18.0 * 16384.0 / 1193182.0),
		"note duration converts ticks to seconds"
	)
	_check(PcSpeakerScript.samples_for_ticks(1, 22050) == 303, "one tick at 22050 Hz is 303 samples")
	_check(PcSpeakerScript.samples_for_ticks(18, 22050) == 5450, "18 ticks at 22050 Hz is 5450 samples")
	_check(PcSpeakerScript.samples_for_ticks(1, 8000) == 110, "one tick at 8000 Hz is 110 samples")
	_check(PcSpeakerScript.samples_for_ticks(2, 8000) == 220, "two ticks at 8000 Hz is 220 samples")
	_check(PcSpeakerScript.samples_for_ticks(18, 8000) == 1977, "18 ticks at 8000 Hz is 1977 samples")
	_check(PcSpeakerScript.samples_for_ticks(0, 8000) == 0, "zero ticks produce no samples")

	var note: PackedByteArray = PcSpeakerScript.note_to_pcm(440, 18, 22050)
	_check(note.size() == 10900, "440 Hz / 18 ticks at 22050 Hz is 5450 samples")
	if note.size() == 10900:
		_check(
			_pcm_signed(note, 0) == 0x4000
			and _pcm_signed(note, 25) == 0x4000
			and _pcm_signed(note, 26) == -0x4000,
			"440 Hz square wave flips after 26 samples"
		)
		_check(
			_pcm_signed(note, 50) == -0x4000 and _pcm_signed(note, 51) == 0x4000,
			"440 Hz square wave repeats at the expected half period"
		)

	var fast: PackedByteArray = PcSpeakerScript.note_to_pcm(1000, 1, 8000)
	_check(fast.size() == 220, "1000 Hz / 1 tick at 8000 Hz is 110 samples")
	var expected: Array[int] = [1, 1, 1, 1, -1, -1, -1, -1]
	var matches: bool = fast.size() == 220
	for index: int in range(expected.size()):
		if not matches:
			break
		matches = _pcm_signed(fast, index) == expected[index] * 0x4000
	_check(matches, "1000 Hz square wave has the expected first samples")

	var silence: PackedByteArray = PcSpeakerScript.note_to_pcm(0, 2, 8000)
	var zeroed: PackedByteArray = PackedByteArray()
	zeroed.resize(440)
	_check(
		silence.size() == 440 and silence == zeroed,
		"frequency 0 produces a rest with the same duration"
	)

	var notes: Array = [[440, 18], [0, 2], [1000, 1]]
	var pcm: PackedByteArray = PcSpeakerScript.sequence_to_pcm(notes, 8000)
	_check(pcm.size() == 4614, "sequence concatenates 2307 samples")
	_check(
		PcSpeakerScript.sequence_samples(notes, 8000) == 2307,
		"sequence sample count sums the notes"
	)
	_check(
		is_equal_approx(
			PcSpeakerScript.sequence_duration_seconds(notes),
			21.0 * 16384.0 / 1193182.0
		),
		"sequence duration uses the original tick rate"
	)
	_check(
		pcm == PcSpeakerScript.sequence_to_pcm(notes, 8000),
		"decoder is deterministic for the same sequence"
	)
	_check(
		PcSpeakerScript.sequence_to_pcm([[440, 18], [0, 0], [1000, 1]], 8000)
		== PcSpeakerScript.note_to_pcm(440, 18, 8000),
		"duration 0 terminates the sequence"
	)

	_check(PcSpeakerScript.is_valid_sequence(notes), "valid note sequence is accepted")
	_check(not PcSpeakerScript.is_valid_sequence([]), "empty sequence is rejected")
	_check(
		not PcSpeakerScript.is_valid_sequence([[440, 0]]),
		"sequence without a playable note is rejected"
	)
	_check(
		not PcSpeakerScript.is_valid_sequence([[25000, 1]]),
		"frequency above the table limit is rejected"
	)
	_check(not PcSpeakerScript.is_valid_sequence(["x"]), "non-note entry is rejected")


func _test_f7_sound_board() -> void:
	_section("f7_sound_board")

	var board: SoundBoardScript = SoundBoardScript.new()
	root.add_child(board)
	_check(not board.enabled and not board.unlocked, "audio starts muted before any gesture")
	_check(not board.is_playing(), "muted board does not play")

	var program: Dictionary = {
		"sounds": {
			"cues": {
				"beep": {"notes": [[440, 1], [0, 1]]},
				"tune": {"notes": [[880, 2]]},
			},
		},
	}
	_check(board.setup(program), "board loads the cue table")
	_check(
		board.has_cue("beep") and board.has_cue("tune"),
		"board exposes the loaded cues"
	)
	_check(not board.play("beep"), "muted board refuses playback")

	board.notify_interaction()
	_check(board.unlocked and board.enabled, "first interaction unlocks and enables audio")
	_check(board.play("beep"), "unlocked board plays an effect")
	_check(
		board.is_fx_playing() and board.get_current_fx() == "beep",
		"effect playback state is tracked"
	)
	_check(board.play("tune", true), "unlocked board plays music")
	_check(
		board.is_music_playing() and board.get_current_music() == "tune",
		"music playback state is tracked"
	)
	_check(board.is_playing(), "board reports playback")
	_check(not board.play("missing"), "unknown cue is rejected")

	_check(not board.toggle() and not board.enabled, "toggle mutes the board")
	_check(not board.is_playing(), "muting stops playback")
	_check(not board.play("beep"), "muted board stays silent after toggle")
	_check(board.toggle() and board.enabled, "toggle turns the board back on")
	_check(board.play("beep"), "board plays again after unmute")

	board.stop_all()
	_check(
		not board.is_playing()
		and board.get_current_fx().is_empty()
		and board.get_current_music().is_empty(),
		"stop_all clears playback and current cues"
	)
	board.set_enabled(false)
	_check(not board.enabled, "set_enabled(false) mutes")

	var empty_board: SoundBoardScript = SoundBoardScript.new()
	root.add_child(empty_board)
	_check(not empty_board.setup({}), "board without sound data reports failure")
	_check(
		not empty_board.has_cues() and empty_board.get_cue_names().is_empty(),
		"board without sound data has no cues"
	)
	empty_board.notify_interaction()
	_check(not empty_board.play("beep"), "empty board cannot play")
	_check(empty_board.get_sample_rate() == 22050, "board uses 22050 Hz samples")

	root.remove_child(empty_board)
	empty_board.free()
	root.remove_child(board)
	board.free()


func _test_f12_sound_groups() -> void:
	_section("f12_sound_groups")

	var board: SoundBoardScript = SoundBoardScript.new()
	root.add_child(board)
	var program: Dictionary = {
		"sounds": {
			"cues": {
				"beep": {"notes": [[440, 1]]},
			},
			"random_groups": {
				"group_1": {
					"entries": [
						{"notes": [[100, 1]]},
						{"notes": [[200, 1]]},
						{"notes": [[300, 1]]},
					],
				},
				"broken": {
					"entries": [
						{"notes": []},
						{"notes": [[440, 1]]},
					],
				},
			},
		},
	}
	_check(board.setup(program), "board loads cue and random group tables")
	_check(board.has_random_group("group_1"), "group_1 is exposed")
	_check(board.get_random_group_size("group_1") == 3, "group_1 has three variants")
	_check(board.get_random_group_size("broken") == 1, "invalid variants are ignored")
	_check(not board.play_random_group("group_1"), "muted board refuses group playback")

	board.notify_interaction()
	_check(board.play_random_group("group_1"), "unlocked board plays group_1")
	_check(board.get_current_fx() == "group_1[0]", "first group variant is used")
	_check(board.play_random_group("group_1"), "second group playback is accepted")
	_check(board.get_current_fx() == "group_1[1]", "second group variant is used")
	_check(board.play_random_group("group_1"), "third group playback is accepted")
	_check(board.get_current_fx() == "group_1[2]", "third group variant is used")
	_check(board.play_random_group("group_1"), "fourth group playback is accepted")
	_check(board.get_current_fx() == "group_1[0]", "group rotation wraps around")
	_check(not board.play_random_group("missing"), "unknown group is rejected")

	root.remove_child(board)
	board.free()


## Call sites confirmados na F12: group_2 toca em 0x11D80 quando o suspeito
## saiu da cidade e o latch 0xEC04 esta armado, mesmo quando a mensagem do
## capanga e omitida (DS:0x12 >= 3).
func _test_f12_investigation_sound() -> void:
	_section("f12_investigation_sound")
	if not _f6_ensure_pack():
		return
	var engine: EngineScript = _f6_engine(1986, 1, 0, "athens")
	if engine == null:
		_check(false, "engine starts for the F12 trigger test")
		return
	_check(
		engine.city_index == engine.previous_suspect_city_index,
		"golden: the first city is the one the suspect left"
	)
	var first: Dictionary = engine.investigate(1)
	_check(str(first.get("kind", "")) == "suspicious", "first move: no henchman message")
	_check(not bool(first.get("henchman_sound", false)), "first move: no group_2 sound")

	var path: Array[int] = _f6_bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
	_check(path.size() >= 2, "a path to the suspect city exists")
	if path.size() < 2:
		return
	engine.travel_to(path[1])
	_check(engine.henchman_flag, "second suspect move arms the latch")
	var second: Dictionary = engine.investigate(1)
	_check(str(second.get("kind", "")) == "henchman", "second move: henchman message")
	_check(bool(second.get("henchman_sound", false)), "second move: group_2 sound")

	path = _f6_bfs(engine.adjacency, engine.city_index, engine.suspect_city_index)
	if path.size() < 2:
		_check(false, "a second path to the suspect city exists")
		return
	engine.travel_to(path[1])
	var third: Dictionary = engine.investigate(1)
	_check(
		str(third.get("kind", "")) == "suspicious",
		"third move: henchman message is suppressed"
	)
	_check(
		bool(third.get("henchman_sound", false)),
		"third move: group_2 still plays without the message"
	)


# ---- F8 saves ------------------------------------------------------------

## Isola saves de teste da pasta real do app e limpa apenas o diretorio de
## teste. Nada e gravado no repositorio.
func _prepare_save_environment() -> void:
	ProjectSettings.set_setting("carmen/saves/root", "user://f8_tests")
	_remove_directory("user://f8_tests")


func _f8_dir(name: String) -> String:
	var path: String = "user://f8_tests".path_join(name)
	_remove_directory(path)
	DirAccess.make_dir_recursive_absolute(path)
	return path


func _remove_directory(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child: String = path.path_join(entry)
			if dir.current_is_dir():
				_remove_directory(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _write_file_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()


func _read_file_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


func _read_json_file(path: String) -> Dictionary:
	var parser: JSON = JSON.new()
	if parser.parse(_read_file_text(path)) != OK:
		return {}
	var value: Variant = parser.data
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	return value as Dictionary


func _test_f13a_audio_1990() -> void:
	_section("f13a_audio_1990")

	var pcm: PackedByteArray = PackedByteArray([0, 0, 1, 0, 2, 0])
	var wav: PackedByteArray = _make_wav_1990(pcm, 11000)
	var parsed: Dictionary = AudioPack1990Script.parse_wav(wav)
	_check(bool(parsed.get("ok", false)), "WAV PCM 16 bits sintetico e aceito")
	_check(int(parsed.get("sample_rate", 0)) == 11000, "WAV preserva a taxa")
	_check(int(parsed.get("channels", 0)) == 1, "WAV preserva os canais")
	_check(
		(parsed.get("pcm", PackedByteArray()) as PackedByteArray) == pcm,
		"WAV entrega o PCM sem o cabecalho"
	)
	var broken: PackedByteArray = wav.duplicate()
	broken[0] = 0
	_check(
		not bool(AudioPack1990Script.parse_wav(broken).get("ok", false)),
		"WAV com assinatura errada e rejeitado"
	)

	var pack_path: String = "res://assets/generated/audio-1990"
	if not FileAccess.file_exists(pack_path.path_join("manifest.json")):
		print("  SKIP  generated 1990 audio pack not present (%s)" % pack_path)
		return
	var loader: AudioPack1990Script = AudioPack1990Script.new()
	var loaded: bool = loader.load_pack(pack_path)
	_check(loaded, "manifest 1990 valida formato, caminhos e SHA-256")
	if not loaded:
		for message: String in loader.errors:
			print("      error: %s" % message)
		return
	_check(loader.cues.size() == 29, "pack 1990 tem 29 cues (12 MIDI + 17 digitais)")
	_check(loader.resolve("key_beep") == "id_211", "alias key_beep aponta para id_211")
	_check(loader.resolve("suspect_fled") == "id_226", "alias suspect_fled aponta para id_226")
	_check(loader.resolve("failure") == "id_225", "alias failure aponta para id_225")
	_check(loader.has_group("henchman"), "grupo henchman existe no pack 1990")
	_check(loader.get_group("henchman").size() == 4, "grupo henchman tem 4 variantes")
	var digital: Dictionary = loader.get_cue("id_211")
	_check(int(digital.get("sample_rate", 0)) == 11000, "cue digital 211 mantem 11000 Hz")
	_check(
		(digital.get("pcm", PackedByteArray()) as PackedByteArray).size() == 1976 * 2,
		"cue digital 211 tem 1976 amostras 16 bits"
	)
	var midi: Dictionary = loader.get_cue("id_218")
	_check(int(midi.get("sample_rate", 0)) == 22050, "cue MIDI 218 renderizada a 22050 Hz")

	var board: SoundBoardScript = SoundBoardScript.new()
	root.add_child(board)
	_check(board.setup_1990(pack_path), "SoundBoard carrega o pack 1990")
	_check(board.pack_kind == "1990", "SoundBoard registra o pack 1990")
	_check(board.has_cue("key_beep"), "SoundBoard resolve o alias key_beep")
	_check(board.has_random_group("henchman"), "SoundBoard carrega o grupo henchman")
	_check(not board.play("key_beep"), "pack 1990 fica mudo antes da interacao")
	board.notify_interaction()
	_check(board.play("key_beep"), "cue 1990 toca depois da primeira interacao")
	_check(board.get_current_fx() == "key_beep", "cue 1990 publica o nome do alias")
	_check(
		board.get_current_sound().ends_with("audio/digi_211.wav.bin"),
		"cue 1990 toca o WAV digital 211"
	)
	board.stop_all()
	root.remove_child(board)
	board.free()


func _test_f13b_audio_1992() -> void:
	_section("f13b_audio_1992")

	var pcm: PackedByteArray = PackedByteArray([0, 0, 1, 0, 2, 0])
	var wav: PackedByteArray = _make_wav_1990(pcm, 22050)
	_check(
		bool(AudioPack1992Script.parse_wav(wav).get("ok", false)),
		"loader 1992 reusa o parser WAV"
	)

	var pack_path: String = "res://assets/generated/audio-1992"
	if not FileAccess.file_exists(pack_path.path_join("manifest.json")):
		print("  SKIP  generated 1992 audio pack not present (%s)" % pack_path)
		return

	var wrong_kind: AudioPack1992Script = AudioPack1992Script.new()
	_check(
		not wrong_kind.load_pack("res://assets/generated/audio-1990"),
		"loader 1992 rejeita manifest do pack 1990"
	)
	_check(wrong_kind.errors.size() > 0, "loader 1992 explica o formato inesperado")

	var loader: AudioPack1992Script = AudioPack1992Script.new()
	var loaded: bool = loader.load_pack(pack_path)
	_check(loaded, "manifest 1992 valida formato, caminhos e SHA-256")
	if not loaded:
		for message: String in loader.errors:
			print("      error: %s" % message)
		return
	_check(loader.cues.size() == 376, "pack 1992 tem 376 cues")
	_check(loader.scenes.size() == 69, "pack 1992 tem 69 cenas LSP")
	_check(loader.resolve("key_beep") == "digi_0", "pack 1992 resolve key_beep -> digi_0")
	_check(loader.has_cue("digi_0"), "pack 1992 expoe a cue digi_0")
	_check(loader.has_cue("ibm_0"), "pack 1992 expoe a cue ibm_0")
	_check(loader.has_scene("scene_20000"), "pack 1992 expoe a cena LSP 20000")
	_check(not loader.get_scene("scene_20000").is_empty(), "cena LSP 20000 resolve cues")
	_check(
		int(loader.get_cue("digi_0").get("sample_rate", 0)) == 11000,
		"cue digi_0 mantem 11000 Hz"
	)
	_check(
		int(loader.get_cue("ibm_0").get("sample_rate", 0)) == 22050,
		"cue ibm_0 renderizada a 22050 Hz"
	)

	var board: SoundBoardScript = SoundBoardScript.new()
	root.add_child(board)
	_check(board.setup_1992(pack_path), "SoundBoard carrega o pack 1992")
	_check(board.pack_kind == "1992", "SoundBoard registra o pack 1992")
	_check(board.has_pack_1992(), "SoundBoard reporta o pack 1992")
	_check(not board.has_pack_1990(), "SoundBoard nao reporta pack 1990")
	_check(board.has_audio_scene("scene_20000"), "SoundBoard expoe as cenas LSP")
	_check(not board.play("key_beep"), "pack 1992 fica mudo antes da interacao")
	board.notify_interaction()
	_check(board.play("key_beep"), "pack 1992 toca o alias key_beep")
	_check(board.get_current_fx() == "key_beep", "alias key_beep publica o nome do port")
	_check(
		board.get_current_sound().ends_with("audio/digi_00000.wav.bin"),
		"alias key_beep toca o WAV digi_00000"
	)
	_check(board.play("digi_0"), "cue 1992 toca depois da primeira interacao")
	_check(board.get_current_fx() == "digi_0", "cue 1992 publica o nome da origem")
	_check(
		board.get_current_sound().ends_with("audio/digi_00000.wav.bin"),
		"cue 1992 toca o WAV digi_00000"
	)
	board.stop_all()
	root.remove_child(board)
	board.free()


func _make_wav_1990(pcm: PackedByteArray, rate: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	out.append_array("RIFF".to_ascii_buffer())
	_append_u32_le(out, 36 + pcm.size())
	out.append_array("WAVE".to_ascii_buffer())
	out.append_array("fmt ".to_ascii_buffer())
	_append_u32_le(out, 16)
	_append_u16_le(out, 1)
	_append_u16_le(out, 1)
	_append_u32_le(out, rate)
	_append_u32_le(out, rate * 2)
	_append_u16_le(out, 2)
	_append_u16_le(out, 16)
	out.append_array("data".to_ascii_buffer())
	_append_u32_le(out, pcm.size())
	out.append_array(pcm)
	return out


func _append_u16_le(out: PackedByteArray, value: int) -> void:
	out.append(value & 0xFF)
	out.append((value >> 8) & 0xFF)


func _append_u32_le(out: PackedByteArray, value: int) -> void:
	out.append(value & 0xFF)
	out.append((value >> 8) & 0xFF)
	out.append((value >> 16) & 0xFF)
	out.append((value >> 24) & 0xFF)


func _test_f8_save_store() -> void:
	_section("f8_save_store")

	var rng: RngScript = RngScript.new(1986)
	var _discarded: int = rng.next_u16()
	var rng_state: int = rng.get_state()
	var expected_next: int = rng.next_u16()
	var resumed: RngScript = RngScript.new(1)
	_check(resumed.set_state(rng_state), "RNG aceita um estado salvo")
	_check(resumed.next_u16() == expected_next, "RNG continua a sequencia apos restaurar")
	_check(RngScript.new(1).set_state(0), "RNG aceita estado zero")
	var zero_resumed: RngScript = RngScript.new(1)
	zero_resumed.set_state(0)
	_check(zero_resumed.next_u16() == 4681, "RNG continua a partir do estado zero")

	var dir: String = _f8_dir("store_roundtrip")
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	var roster: Array = [
		{"name": "ALPHA", "solved": 2},
		{"name": "BETA", "solved": 0},
	]
	var case_doc: Dictionary = {"state": 3, "marker": "case"}
	_check(store.save_profile(roster, [], case_doc), "grava perfil (roster + hall + caso)")
	var doc: Dictionary = _read_json_file(store.detective_path())
	_check(str(doc.get("format", "")) == SaveStoreScript.FORMAT_DETECTIVE, "documento tem format")
	_check(int(doc.get("version", 0)) == SaveStoreScript.SCHEMA_VERSION, "documento tem version 3")
	_check(str(doc.get("variant", "")) == "1986", "documento tem variant 1986")
	_check(str(doc.get("port_version", "")) == SaveStoreScript.PORT_VERSION, "documento tem port_version")
	_check(store.detective_path().contains("1986"), "nome do arquivo separa a variante")

	var loaded: Dictionary = store.load_detective()
	_check(bool(loaded.get("ok", false)), "carrega detective valido")
	_check(not bool(loaded.get("missing", true)), "detective nao reporta ausente")
	var loaded_roster: Array = loaded.get("roster", []) as Array
	_check(loaded_roster == roster, "roster faz round-trip")
	var loaded_case: Dictionary = loaded.get("current_case", {}) as Dictionary
	_check(str(loaded_case.get("marker", "")) == "case", "caso atual faz round-trip")

	var full_hall: Array = []
	for index: int in range(30):
		full_hall.append({"name": "D%02d" % index, "solved": index})
	_check(store.save_hall_of_fame(full_hall), "grava 30 entradas do hall")
	var hall: Dictionary = store.load_hall_of_fame()
	var entries: Array = hall.get("entries", []) as Array
	_check(entries.size() == SaveStoreScript.HALL_OF_FAME_LIMIT, "HALLFAME fica limitado a 28")
	if entries.size() == 28:
		_check(
			str((entries[0] as Dictionary).get("name", "")) == "D02"
			and str((entries[27] as Dictionary).get("name", "")) == "D29",
			"HALLFAME descarta as entradas mais antigas"
		)

	var store_1990: SaveStoreScript = SaveStoreScript.new(dir, "1990")
	_check(store_1990.detective_path() != store.detective_path(), "1986 e 1990 usam arquivos distintos")
	var other_variant: Dictionary = store_1990.load_detective()
	_check(
		bool(other_variant.get("missing", false))
		and (other_variant.get("roster", []) as Array).is_empty(),
		"save de 1986 nao vaza para 1990"
	)
	var mismatched: Dictionary = SaveStoreScript.make_detective_doc([], null, "1990")
	var mismatched_parse: Dictionary = SaveStoreScript.parse_document(
		JSON.stringify(mismatched), SaveStoreScript.FORMAT_DETECTIVE, "1986"
	)
	_check(not bool(mismatched_parse.get("ok", true)), "variante divergente e rejeitada")

	var corrupt_dir: String = _f8_dir("corrupt")
	var corrupt_store: SaveStoreScript = SaveStoreScript.new(corrupt_dir, "1986")
	_check(
		corrupt_store.save_profile([{"name": "OK", "solved": 1}], [], null),
		"prepara save para os testes de corrupcao"
	)
	_write_file_text(corrupt_store.detective_path(), "{not json")
	var broken: Dictionary = corrupt_store.load_detective()
	_check(not bool(broken.get("ok", true)), "JSON invalido e detectado")
	_check(not (broken.get("errors", []) as Array).is_empty(), "JSON invalido tem erro explicito")
	_check((broken.get("roster", []) as Array).is_empty(), "JSON invalido cai no save novo")
	_write_file_text(corrupt_store.detective_path(), "{\"format\": \"carmen")
	var truncated: Dictionary = corrupt_store.load_detective()
	_check(not bool(truncated.get("ok", true)), "JSON truncado e detectado")
	var unknown: Dictionary = {
		"format": SaveStoreScript.FORMAT_DETECTIVE,
		"version": 99,
		"variant": "1986",
		"roster": [],
	}
	_write_file_text(corrupt_store.detective_path(), JSON.stringify(unknown))
	var unknown_result: Dictionary = corrupt_store.load_detective()
	_check(not bool(unknown_result.get("ok", true)), "versao de schema desconhecida e detectada")
	var unknown_errors: Array = unknown_result.get("errors", []) as Array
	_check(
		not unknown_errors.is_empty() and str(unknown_errors[0]).contains("versao"),
		"erro de versao e explicito"
	)
	var wrong_format: Dictionary = {
		"format": "outro/formato",
		"version": SaveStoreScript.SCHEMA_VERSION,
		"variant": "1986",
		"roster": [],
	}
	_write_file_text(corrupt_store.detective_path(), JSON.stringify(wrong_format))
	_check(
		not bool(corrupt_store.load_detective().get("ok", true)),
		"format desconhecido e detectado"
	)
	_check(
		corrupt_store.save_profile([{"name": "NEW", "solved": 0}], [], null),
		"grava save novo apos corrupcao"
	)
	var recovered: Dictionary = corrupt_store.load_detective()
	_check(
		bool(recovered.get("ok", false))
		and (recovered.get("roster", []) as Array).size() == 1,
		"jogo continua com um save novo"
	)

	var migration_dir: String = _f8_dir("migration")
	var migration_store: SaveStoreScript = SaveStoreScript.new(migration_dir, "1986")
	var legacy_detective: Dictionary = {
		"format": SaveStoreScript.FORMAT_DETECTIVE,
		"version": SaveStoreScript.LEGACY_SCHEMA_VERSION,
		"roster": [{"name": "OLD", "solved": 3}],
		"case": {"state": 3, "marker": "legacy"},
	}
	_write_file_text(migration_store.detective_path(), JSON.stringify(legacy_detective))
	var migrated: Dictionary = migration_store.load_detective()
	_check(bool(migrated.get("ok", false)), "schema 1 do detective e aceito")
	_check(bool(migrated.get("migrated", false)), "schema 1 do detective e migrado")
	var migrated_case: Dictionary = migrated.get("current_case", {}) as Dictionary
	_check(str(migrated_case.get("marker", "")) == "legacy", "campo case vira current_case")
	var rewritten: Dictionary = _read_json_file(migration_store.detective_path())
	_check(
		int(rewritten.get("version", 0)) == SaveStoreScript.SCHEMA_VERSION,
		"detective migrado e regravado no schema 3"
	)
	var legacy_hall: Dictionary = {
		"format": SaveStoreScript.FORMAT_HALL_OF_FAME,
		"version": SaveStoreScript.LEGACY_SCHEMA_VERSION,
		"names": ["A", "B"],
	}
	_write_file_text(migration_store.hall_of_fame_path(), JSON.stringify(legacy_hall))
	var migrated_hall: Dictionary = migration_store.load_hall_of_fame()
	_check(bool(migrated_hall.get("ok", false)), "schema 1 do hall e aceito")
	var migrated_entries: Array = migrated_hall.get("entries", []) as Array
	_check(
		migrated_entries.size() == 2
		and int((migrated_entries[0] as Dictionary).get("solved", -1)) == 0,
		"nomes legados viram entradas do hall"
	)
	var rewritten_hall: Dictionary = _read_json_file(migration_store.hall_of_fame_path())
	_check(
		int(rewritten_hall.get("version", 0)) == SaveStoreScript.SCHEMA_VERSION,
		"hall migrado e regravado no schema 3"
	)

	var v2_dir: String = _f8_dir("migration_v2")
	var v2_store: SaveStoreScript = SaveStoreScript.new(v2_dir, "1986")
	var v2_detective: Dictionary = {
		"format": SaveStoreScript.FORMAT_DETECTIVE,
		"version": SaveStoreScript.XORSHIFT_SCHEMA_VERSION,
		"variant": "1986",
		"port_version": "f8",
		"roster": [{"name": "XOR", "solved": 4}],
		"current_case": {
			"seed": 0x12345678,
			"flow_rng_state": 0xABCD1234,
			"engine": {"seed": 0xDEADBEEF, "rng_state": 0x12345678},
		},
	}
	_write_file_text(v2_store.detective_path(), JSON.stringify(v2_detective))
	var v2_loaded: Dictionary = v2_store.load_detective()
	_check(bool(v2_loaded.get("ok", false)), "schema 2 do detective e aceito")
	_check(bool(v2_loaded.get("migrated", false)), "schema 2 do detective e migrado")
	var v2_case: Dictionary = v2_loaded.get("current_case", {}) as Dictionary
	_check(int(v2_case.get("seed", -1)) == 0x444C, "seed xorshift vira estado LCG16")
	_check(int(v2_case.get("flow_rng_state", -1)) == 0xB9F9, "fluxo v2 vira estado LCG16")
	var v2_engine: Dictionary = v2_case.get("engine", {}) as Dictionary
	_check(
		int(v2_engine.get("seed", -1)) == 0x6042
		and int(v2_engine.get("rng_state", -1)) == 0x444C,
		"motor v2 converte os dois estados para LCG16"
	)
	var v2_rewritten: Dictionary = _read_json_file(v2_store.detective_path())
	_check(
		int(v2_rewritten.get("version", 0)) == SaveStoreScript.SCHEMA_VERSION,
		"detective v2 e regravado no schema 3"
	)
	var v2_hall: Dictionary = {
		"format": SaveStoreScript.FORMAT_HALL_OF_FAME,
		"version": SaveStoreScript.XORSHIFT_SCHEMA_VERSION,
		"variant": "1986",
		"port_version": "f8",
		"entries": [{"name": "HOF2", "solved": 9}],
	}
	_write_file_text(v2_store.hall_of_fame_path(), JSON.stringify(v2_hall))
	var v2_loaded_hall: Dictionary = v2_store.load_hall_of_fame()
	_check(
		bool(v2_loaded_hall.get("ok", false))
		and bool(v2_loaded_hall.get("migrated", false)),
		"schema 2 do hall e migrado"
	)
	var v2_hall_entries: Array = v2_loaded_hall.get("entries", []) as Array
	_check(
		v2_hall_entries.size() == 1
		and str((v2_hall_entries[0] as Dictionary).get("name", "")) == "HOF2",
		"hall v2 preserva as entradas"
	)

	var export_dir: String = _f8_dir("export")
	var export_store: SaveStoreScript = SaveStoreScript.new(export_dir, "1986")
	var export_roster: Array = [{"name": "EXPORT", "solved": 4}]
	var export_hall: Array = [{"name": "HOF", "solved": 12}]
	var export_case: Dictionary = {"state": 3, "note": "exported"}
	_check(
		export_store.save_profile(export_roster, export_hall, export_case),
		"prepara perfil para exportar"
	)
	var export_path: String = export_dir.path_join("bundle.json")
	_check(export_store.export_profile(export_path), "exporta bundle JSON")
	var bundle: Dictionary = _read_json_file(export_path)
	_check(str(bundle.get("format", "")) == SaveStoreScript.FORMAT_BUNDLE, "bundle tem format")
	_check(int(bundle.get("version", 0)) == SaveStoreScript.SCHEMA_VERSION, "bundle tem version")
	var import_dir: String = _f8_dir("import")
	var import_store: SaveStoreScript = SaveStoreScript.new(import_dir, "1986")
	var imported: Dictionary = import_store.import_profile(export_path)
	_check(bool(imported.get("ok", false)), "importa bundle JSON")
	var imported_profile: Dictionary = import_store.load_profile()
	_check((imported_profile.get("roster", []) as Array) == export_roster, "import preserva roster")
	_check(
		(imported_profile.get("hall_of_fame", []) as Array) == export_hall,
		"import preserva HALLFAME"
	)
	var imported_case: Dictionary = imported_profile.get("current_case", {}) as Dictionary
	_check(str(imported_case.get("note", "")) == "exported", "import preserva caso atual")


func _test_f8_case_resume() -> void:
	_section("f8_case_resume")
	if not _f6_ensure_pack():
		return
	var dir: String = _f8_dir("case_resume")
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	var flow: FlowScript = _f6_flow_to_city(1986, 0, 1)
	if flow == null:
		_check(false, "fluxo chega a cidade para testar o save")
		return
	flow.attach_save_store(store)
	_check(flow.save_current_case(), "salva o caso em andamento")
	var saved_file: Dictionary = store.load_detective()
	_check(
		typeof(saved_file.get("current_case", null)) == TYPE_DICTIONARY,
		"caso em andamento fica no arquivo"
	)

	_check(flow.city_menu_activate(3) == "warrant", "abre o mandado antes de salvar de novo")
	_f6_flow_set_warrant(flow, 1)
	flow.warrant_compute()
	flow.close_screen()
	_check(flow.city_menu_activate(1) == "travel", "abre a viagem")
	flow.travel_index = 0
	_check(flow.travel_confirm(), "viaja uma vez")
	_check(
		flow.city_stem == flow.engine.get_city_stem(),
		"F20: viagem sincroniza a cidade do fluxo antes do save"
	)
	_check(
		flow.city_name == flow.engine.get_city_name(),
		"F20: viagem sincroniza o nome da cidade antes do save"
	)
	_check(flow.city_menu_activate(2) == "map", "abre o mapa")
	if flow.get_clue_count() > 0:
		var probe: int = 0
		while probe < flow.get_clue_count() and probe + 1 == flow.engine.hideout_location:
			probe += 1
		if probe < flow.get_clue_count():
			flow.map_index = probe
			flow.map_confirm()
	flow.close_screen()
	_check(flow.save_current_case(), "regrava o caso depois de mandado/viagem/investigacao")
	var expected_snapshot: Dictionary = flow.engine.snapshot()
	var expected_doc: Dictionary = flow.to_save_dict()

	var restored: FlowScript = FlowScript.new()
	restored.configure(_f6_pack.load_program_data())
	restored.set_case_data(_f6_city_map)
	restored.attach_save_store(store)
	_check(restored.restore_saved_case(_f6_pack.get_cities()), "retoma o caso do arquivo")
	_check(restored.engine != null, "motor restaurado")
	if restored.engine == null:
		return
	_check(restored.engine.snapshot() == expected_snapshot, "snapshot restaurado e identico")
	_check(restored.to_save_dict() == expected_doc, "estado do fluxo restaurado e identico")
	_check(
		restored.city_stem == restored.engine.get_city_stem(),
		"F20: cidade restaurada vem do motor, nao do save antigo"
	)
	_check(
		restored.city_name == restored.engine.get_city_name(),
		"F20: nome restaurado vem do motor"
	)

	_check(flow.city_menu_activate(1) == "travel", "original abre viagem apos o save")
	_check(restored.city_menu_activate(1) == "travel", "restaurado abre viagem apos o save")
	flow.travel_index = 0
	restored.travel_index = 0
	_check(flow.travel_confirm() and restored.travel_confirm(), "os dois continuam a viagem")
	_check(
		flow.engine.snapshot() == restored.engine.snapshot(),
		"continuacao depois da retomada e deterministica"
	)


func _test_f8_flow_persistence() -> void:
	_section("f8_flow_persistence")
	if not _f6_ensure_pack():
		return
	var dir: String = _f8_dir("flow_persistence")
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	var flow: FlowScript = _f6_flow_to_city(1986, 0, 1)
	if flow == null:
		_check(false, "fluxo chega a cidade para testar a persistencia")
		return
	flow.attach_save_store(store)
	_check(flow.city_menu_activate(3) == "warrant", "persistencia: abre mandado")
	_f6_flow_set_warrant(flow, 1)
	flow.warrant_compute()
	flow.close_screen()
	_check(_f6_flow_chase(flow), "persistencia: persegue o suspeito")
	_check(flow.city_menu_activate(2) == "map", "persistencia: abre mapa")
	flow.map_index = flow.engine.hideout_location - 1
	flow.map_confirm()
	_check(flow.engine.outcome == EngineScript.Outcome.SUCCESS, "persistencia: caso resolvido")
	var loaded: Dictionary = store.load_detective()
	_check(bool(loaded.get("ok", false)), "desfecho grava o detective")
	var roster: Array = loaded.get("roster", []) as Array
	_check(roster.size() == 1, "roster persistido tem um detetive")
	if roster.size() == 1:
		_check(
			str((roster[0] as Dictionary).get("name", "")) == "TESTER"
			and int((roster[0] as Dictionary).get("solved", -1)) == 1,
			"roster persistido registra o caso resolvido"
		)
	_check(
		typeof(loaded.get("current_case", null)) != TYPE_DICTIONARY,
		"desfecho limpa o caso atual salvo"
	)

	var page_guard: int = 0
	while flow.screen == FlowScript.Screen.OUTCOME and page_guard < 10:
		page_guard += 1
		flow.outcome_advance()
	_check(flow.screen == FlowScript.Screen.NEXT_CASE, "epilogo chega ao proximo caso")
	_check(flow.next_case_answer(true), "aceita o proximo caso")
	var after_next: Dictionary = store.load_detective()
	var after_roster: Array = after_next.get("roster", []) as Array
	_check(
		after_roster.size() == 1
		and int((after_roster[0] as Dictionary).get("solved", -1)) == 1,
		"novo caso grava o roster atualizado"
	)
	_check(
		typeof(after_next.get("current_case", null)) != TYPE_DICTIONARY,
		"novo caso ainda nao tem caso ativo salvo"
	)
	flow.attach_city(_f6_pack.load_city_data(flow.city_stem))
	flow.refresh_assignment_pages()
	for _page: int in range(4):
		flow.advance()
	var after_case: Dictionary = store.load_detective()
	_check(
		typeof(after_case.get("current_case", null)) == TYPE_DICTIONARY,
		"inicio do proximo caso grava o caso atual"
	)

	var carmen_dir: String = _f8_dir("flow_carmen")
	var carmen_store: SaveStoreScript = SaveStoreScript.new(carmen_dir, "1986")
	var carmen_flow: FlowScript = _f6_flow_to_city(11, 13, -1)
	if carmen_flow == null:
		_check(false, "fluxo Carmen chega a cidade")
		return
	carmen_flow.attach_save_store(carmen_store)
	_check(carmen_flow.city_menu_activate(3) == "warrant", "Carmen: abre mandado")
	_f6_flow_set_warrant(carmen_flow, 0)
	carmen_flow.warrant_compute()
	carmen_flow.close_screen()
	_check(_f6_flow_chase(carmen_flow), "Carmen: persegue")
	_check(carmen_flow.city_menu_activate(2) == "map", "Carmen: abre mapa")
	carmen_flow.map_index = carmen_flow.engine.hideout_location - 1
	carmen_flow.map_confirm()
	_check(
		carmen_flow.engine.outcome == EngineScript.Outcome.CARMEN,
		"Carmen: caso encerra com Carmen presa"
	)
	var hall: Dictionary = carmen_store.load_hall_of_fame()
	var hall_entries: Array = hall.get("entries", []) as Array
	_check(hall_entries.size() == 1, "HALLFAME persiste a detetive apos Carmen")
	if hall_entries.size() == 1:
		_check(
			str((hall_entries[0] as Dictionary).get("name", "")) == "TESTER",
			"HALLFAME guarda o nome da detetive"
		)
	var carmen_detective: Dictionary = carmen_store.load_detective()
	_check(
		(carmen_detective.get("roster", []) as Array).is_empty(),
		"Carmen remove a detetive do roster persistido"
	)


func _test_f14_randomization() -> void:
	_section("f14_randomization")

	# xorshift32: vetor dourado do algoritmo que o port usava antes da F11.
	var expected_alt: Array[int] = [28900, 26481, 14847, 45561, 28382, 36136, 1876, 49286]
	var alt_a: AltRngScript = AltRngScript.new(123456)
	var alt_b: AltRngScript = AltRngScript.new(123456)
	var alt_seq_a: Array[int] = []
	var alt_seq_b: Array[int] = []
	for _index: int in range(8):
		alt_seq_a.append(alt_a.next_u16())
		alt_seq_b.append(alt_b.next_u16())
	_check(alt_seq_a == alt_seq_b, "F14: xorshift32 repete com a mesma seed")
	_check(alt_seq_a == expected_alt, "F14: xorshift32 bate o vetor dourado da seed 123456")
	_check(alt_a.get_state() == 0x5ABDC086, "F14: xorshift32 mantem estado de 32 bits")
	_check(alt_a.set_state(0xFFFFFFFF) and alt_a.get_state() == 0xFFFFFFFF, "F14: estado de 32 bits e aceito")
	_check(not alt_a.set_state(-1), "F14: xorshift32 recusa estado negativo")
	_check(not alt_a.set_state(0x100000000), "F14: xorshift32 recusa estado acima de 32 bits")
	var alt_seed: AltRngScript = AltRngScript.new(0x123456789)
	_check(alt_seed.get_initial_seed() == 0x23456789, "F14: seed do xorshift32 fica nos 32 bits baixos")
	alt_a.set_seed(123456)
	_check(alt_a.next_u16() == expected_alt[0], "F14: set_seed reinicia o xorshift32")

	var classic_factory: RngBaseScript = RngFactoryScript.create("classic", 123)
	var alternate_factory: RngBaseScript = RngFactoryScript.create("alternate", 123)
	_check(
		RngFactoryScript.mode_of(classic_factory) == RngFactoryScript.MODE_CLASSIC,
		"F14: fabrica cria o LCG16 no modo classico"
	)
	_check(
		RngFactoryScript.mode_of(alternate_factory) == RngFactoryScript.MODE_ALTERNATE,
		"F14: fabrica cria o xorshift32 no modo alternativo"
	)
	_check(
		RngFactoryScript.normalize_mode("desconhecido") == RngFactoryScript.MODE_CLASSIC,
		"F14: modo desconhecido cai no classico"
	)

	# Fonte de entropia do alternativo: Crypto, 4 bytes, sem randi/ticks.
	var screen: Control = GameScreenScript.new()
	var entropy_seeds: Array[int] = []
	for _index: int in range(4):
		entropy_seeds.append(int(screen.call("_alternate_entropy_seed")))
	screen.free()
	var unique_entropy: Dictionary = {}
	for value: int in entropy_seeds:
		unique_entropy[value] = true
	_check(unique_entropy.size() > 1, "F14: entropia via Crypto gera seeds de sessao distintas")
	var entropy_in_range: bool = true
	for value: int in entropy_seeds:
		if value <= 0 or value > 0xFFFFFFFF:
			entropy_in_range = false
	_check(entropy_in_range, "F14: seed alternativa fica no intervalo nao nulo de 32 bits")

	if not _f6_ensure_pack():
		return
	var cities: Array = _f6_pack.get_cities()
	var flow_a: FlowScript = FlowScript.new()
	var flow_b: FlowScript = FlowScript.new()
	flow_a.configure(_f6_pack.load_program_data())
	flow_a.set_case_data(_f6_city_map)
	flow_b.configure(_f6_pack.load_program_data())
	flow_b.set_case_data(_f6_city_map)
	_check(
		flow_a.start(entropy_seeds[0], cities, RngFactoryScript.MODE_ALTERNATE),
		"F14: sessao alternativa sem seed explicita inicia"
	)
	_check(
		flow_b.start(entropy_seeds[1], cities, RngFactoryScript.MODE_ALTERNATE),
		"F14: segunda sessao alternativa sem seed explicita inicia"
	)
	_check(
		flow_a.get_randomization_mode() == RngFactoryScript.MODE_ALTERNATE,
		"F14: fluxo alternativo registra o modo"
	)
	_check(
		RngFactoryScript.mode_of(flow_a._rng) == RngFactoryScript.MODE_ALTERNATE,
		"F14: fluxo alternativo usa o xorshift32"
	)
	_check(flow_a.seed != flow_b.seed, "F14: duas sessoes sem seed explicita divergem")

	# Seed explicita: replay reproduzivel no alternativo.
	var replay_a: FlowScript = _f6_flow_to_city(424242, 0, -1, -1, RngFactoryScript.MODE_ALTERNATE)
	var replay_b: FlowScript = _f6_flow_to_city(424242, 0, -1, -1, RngFactoryScript.MODE_ALTERNATE)
	_check(replay_a != null and replay_b != null, "F14: replay alternativo chega a cidade")
	if replay_a == null or replay_b == null:
		return
	_check(
		replay_a.city_stem == replay_b.city_stem
		and replay_a.suspect_index == replay_b.suspect_index
		and replay_a.item_name == replay_b.item_name
		and replay_a.seed == replay_b.seed,
		"F14: seed explicita reproduz cidade/suspeito/item/checkpoint alternativos"
	)
	_check(replay_a._adjacency == replay_b._adjacency, "F14: seed explicita reproduz o grafo alternativo")
	_check(
		replay_a.engine.snapshot() == replay_b.engine.snapshot(),
		"F14: seed explicita reproduz o caso alternativo"
	)
	var classic_same_seed: FlowScript = _f6_flow_to_city(424242, 0, -1, -1)
	_check(
		classic_same_seed != null
		and (classic_same_seed.seed != replay_a.seed
			or classic_same_seed.city_stem != replay_a.city_stem),
		"F14: alternativo nao reusa a sequencia do LCG16"
	)

	# Persistencia v4: configuracao no perfil e modo no caso salvo.
	var dir: String = _f8_dir("f14_store")
	var store: SaveStoreScript = SaveStoreScript.new(dir, "1986")
	_check(
		store.save_profile([{"name": "F14", "solved": 1}], [], {"state": 3, "seed": 1}),
		"F14: grava perfil v4"
	)
	var doc: Dictionary = _read_json_file(store.detective_path())
	_check(int(doc.get("version", 0)) == 4, "F14: schema persistido e v4")
	var settings_doc: Dictionary = doc.get("settings", {}) as Dictionary
	_check(
		str(settings_doc.get("randomization", "")) == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: perfil novo usa o classico por padrao"
	)
	var saved_case_doc: Dictionary = doc.get("current_case", {}) as Dictionary
	_check(
		str(saved_case_doc.get("rng_mode", "")) == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: caso salvo registra o modo classico"
	)
	_check(store.save_randomization(SaveStoreScript.RANDOMIZATION_ALTERNATE), "F14: grava a configuracao alternativa")
	var alt_loaded: Dictionary = store.load_detective()
	var alt_settings: Dictionary = alt_loaded.get("settings", {}) as Dictionary
	_check(
		str(alt_settings.get("randomization", "")) == SaveStoreScript.RANDOMIZATION_ALTERNATE,
		"F14: configuracao alternativa persiste no perfil"
	)
	var fresh_store: SaveStoreScript = SaveStoreScript.new(_f8_dir("f14_fresh"), "1986")
	_check(
		fresh_store.get_randomization() == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: perfil ausente equivale ao classico"
	)

	# Migracao v3 -> v4: settings e modo do caso ganham os defaults classicos.
	var v3_dir: String = _f8_dir("f14_migration_v3")
	var v3_store: SaveStoreScript = SaveStoreScript.new(v3_dir, "1986")
	var v3_doc: Dictionary = {
		"format": SaveStoreScript.FORMAT_DETECTIVE,
		"version": SaveStoreScript.LCG_SCHEMA_VERSION,
		"variant": "1986",
		"port_version": "0.8.0",
		"roster": [{"name": "V3", "solved": 2}],
		"current_case": {
			"state": 3,
			"seed": 123,
			"flow_rng_state": 456,
			"engine": {"seed": 123, "rng_state": 456},
		},
	}
	_write_file_text(v3_store.detective_path(), JSON.stringify(v3_doc))
	var v3_loaded: Dictionary = v3_store.load_detective()
	_check(
		bool(v3_loaded.get("ok", false)) and bool(v3_loaded.get("migrated", false)),
		"F14: schema 3 do detective e migrado"
	)
	var v3_settings: Dictionary = v3_loaded.get("settings", {}) as Dictionary
	_check(
		str(v3_settings.get("randomization", "")) == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: migracao v3 usa o classico"
	)
	var v3_case: Dictionary = v3_loaded.get("current_case", {}) as Dictionary
	_check(
		str(v3_case.get("rng_mode", "")) == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: caso v3 migra para o modo classico"
	)
	var v3_engine: Dictionary = v3_case.get("engine", {}) as Dictionary
	_check(
		str(v3_engine.get("rng_mode", "")) == SaveStoreScript.RANDOMIZATION_CLASSIC,
		"F14: motor v3 migra para o modo classico"
	)
	var v3_rewritten: Dictionary = _read_json_file(v3_store.detective_path())
	_check(int(v3_rewritten.get("version", 0)) == 4, "F14: detective v3 e regravado no schema 4")
	var v3_hall_doc: Dictionary = {
		"format": SaveStoreScript.FORMAT_HALL_OF_FAME,
		"version": SaveStoreScript.LCG_SCHEMA_VERSION,
		"variant": "1986",
		"port_version": "0.8.0",
		"entries": [{"name": "HOF3", "solved": 5}],
	}
	_write_file_text(v3_store.hall_of_fame_path(), JSON.stringify(v3_hall_doc))
	var v3_hall: Dictionary = v3_store.load_hall_of_fame()
	_check(
		bool(v3_hall.get("ok", false)) and bool(v3_hall.get("migrated", false)),
		"F14: schema 3 do hall e migrado"
	)
	var v3_hall_rewritten: Dictionary = _read_json_file(v3_store.hall_of_fame_path())
	_check(int(v3_hall_rewritten.get("version", 0)) == 4, "F14: hall v3 e regravado no schema 4")

	# Retomada de um caso alternativo usa o modo gravado, nao a configuracao.
	var alt_dir: String = _f8_dir("f14_alt_case")
	var alt_store: SaveStoreScript = SaveStoreScript.new(alt_dir, "1986")
	var alt_flow: FlowScript = _f6_flow_to_city(
		424242, 0, -1, -1, RngFactoryScript.MODE_ALTERNATE
	)
	if alt_flow == null:
		_check(false, "F14: fluxo alternativo chega a cidade para o save")
		return
	alt_flow.attach_save_store(alt_store)
	_check(alt_flow.save_current_case(), "F14: salva caso alternativo")
	var alt_saved: Dictionary = alt_store.load_detective()
	var alt_saved_case: Dictionary = alt_saved.get("current_case", {}) as Dictionary
	_check(
		str(alt_saved_case.get("rng_mode", "")) == SaveStoreScript.RANDOMIZATION_ALTERNATE,
		"F14: arquivo guarda o modo alternativo do caso"
	)
	var alt_snapshot: Dictionary = alt_flow.engine.snapshot()
	var alt_state: Dictionary = alt_flow.to_save_dict()
	var alt_restored: FlowScript = FlowScript.new()
	alt_restored.configure(_f6_pack.load_program_data())
	alt_restored.set_case_data(_f6_city_map)
	alt_restored.attach_save_store(alt_store)
	_check(alt_restored.restore_saved_case(cities), "F14: retoma caso alternativo do arquivo")
	_check(
		alt_restored.get_randomization_mode() == RngFactoryScript.MODE_ALTERNATE,
		"F14: retomada usa o modo alternativo salvo"
	)
	_check(
		RngFactoryScript.mode_of(alt_restored._rng) == RngFactoryScript.MODE_ALTERNATE,
		"F14: retomada recria o xorshift32"
	)
	_check(alt_restored.engine.snapshot() == alt_snapshot, "F14: snapshot alternativo restaurado e identico")
	_check(alt_restored.to_save_dict() == alt_state, "F14: estado alternativo restaurado e identico")

	# Tela de opcoes: F2, toque, Enter, Esc e persistencia; o classico e padrao.
	var root_store: SaveStoreScript = SaveStoreScript.new(SaveStoreScript.default_root(), "1986")
	root_store.save_randomization(SaveStoreScript.RANDOMIZATION_CLASSIC)
	var main: Node = MAIN_SCENE.instantiate()
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	_check(game_screen != null, "F14: tela do jogo existe para as opcoes")
	if game_screen == null:
		root.remove_child(main)
		main.free()
		return
	if not bool(main.call("start_game", 1986)):
		_check(false, "F14: cena inicia com seed fixa para as opcoes")
		root.remove_child(main)
		main.free()
		return
	var option_flow: FlowScript = game_screen.get("flow") as FlowScript
	_check(not bool(game_screen.get("_options_open")), "F14: opcoes comecam fechadas")
	_check(
		option_flow.get_randomization_mode() == RngFactoryScript.MODE_CLASSIC,
		"F14: sessao padrao e classica"
	)
	# F23: F2 e o canto do título saíram do caminho clássico (ver _test_f23_*);
	# aqui a tela é aberta pela chamada interna de teste.
	var texture: TextureRect = main.get_node("ScreenTexture") as TextureRect
	var screen_rect: Rect2 = texture.get_global_rect()
	game_screen.call("_open_options")
	_check(bool(game_screen.get("_options_open")), "F14: chamada interna abre as opcoes")
	_check(option_flow.state == FlowScript.State.TITLE, "F14: abrir as opcoes nao avanca o titulo")
	_send_key(main, KEY_F2)
	_check(not bool(game_screen.get("_options_open")), "F14: F2 fecha as opcoes")
	game_screen.call("_open_options")
	_send_key(main, KEY_ESCAPE)
	_check(not bool(game_screen.get("_options_open")), "F14: Esc fecha as opcoes")
	game_screen.call("_open_options")
	_send_key(main, KEY_ENTER)
	var option_saves: SaveStoreScript = game_screen.get("saves") as SaveStoreScript
	_check(
		option_saves != null
		and option_saves.get_randomization() == SaveStoreScript.RANDOMIZATION_ALTERNATE,
		"F14: Enter alterna para o modo alternativo"
	)
	_check(
		option_flow.get_randomization_mode() == RngFactoryScript.MODE_ALTERNATE,
		"F14: proximo caso nasce no modo escolhido"
	)
	var option_persisted: Dictionary = option_saves.load_detective()
	var option_settings: Dictionary = option_persisted.get("settings", {}) as Dictionary
	_check(
		str(option_settings.get("randomization", "")) == SaveStoreScript.RANDOMIZATION_ALTERNATE,
		"F14: escolha da tela persiste no perfil"
	)
	_check(option_flow.state == FlowScript.State.TITLE, "F14: trocar de modo nao inicia o caso")
	_send_touch(main, screen_rect, Vector2(160.0, 100.0))
	_check(option_flow.state == FlowScript.State.TITLE, "F14: toque fora das linhas nao fecha as opcoes")
	_send_key(main, KEY_ESCAPE)
	_send_key(main, KEY_ENTER)
	_check(option_flow.state == FlowScript.State.SIGN_ON, "F14: titulo avanca apos fechar as opcoes")
	option_saves.save_randomization(SaveStoreScript.RANDOMIZATION_CLASSIC)
	root.remove_child(main)
	main.free()


func _pcm_signed(pcm: PackedByteArray, index: int) -> int:
	var value: int = pcm.decode_u16(index * 2)
	if value >= 0x8000:
		value -= 0x10000
	return value


func _send_key(main: Node, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	main.call("_input", event)


func _press_screen(screen: Control, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	screen.call("handle_key", event)


func _send_ctrl_key(main: Node, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.ctrl_pressed = true
	event.keycode = keycode
	main.call("_input", event)


func _send_touch(main: Node, screen_rect: Rect2, local: Vector2) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.pressed = true
	event.position = screen_rect.position + local * Vector2(
		screen_rect.size.x / 320.0,
		screen_rect.size.y / 200.0
	)
	main.call("_input", event)


func _send_mouse(main: Node, screen_rect: Rect2, local: Vector2) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = screen_rect.position + local * Vector2(
		screen_rect.size.x / 320.0,
		screen_rect.size.y / 200.0
	)
	main.call("_input", event)


## F23: no título, F2 e um toque no canto 20x20 não abrem mais a tela de
## opções (sem equivalente no original). Ambos avançam como qualquer tecla.
## Prova: `reference/screens-1986.md` §2.1 (captura DOSBox F2 == space, 0 px
## contra signon.png) e ausência de INT 33h na imagem descompactada.
func _test_f23_title_original_keys() -> void:
	_section("f23_title_keys")

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		_check(false, "main scene instantiates for the F23 title keys")
		return
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		if _f5_program_data_present():
			_check(false, "game screen setup starts for the F23 title keys")
		else:
			print("  SKIP  generated pack without playable program data")
		root.remove_child(main)
		main.free()
		return
	var flow: FlowScript = game_screen.get("flow") as FlowScript
	_check(flow != null and flow.state == FlowScript.State.TITLE, "F23: jogo inicia no titulo")
	_check(
		not game_screen.has_method("_options_touch_target"),
		"F23: alvo de toque do canto removido do caminho clássico"
	)

	# F2 no título avança para o sign-on, como qualquer tecla (original).
	_send_key(main, KEY_F2)
	_check(flow.state == FlowScript.State.SIGN_ON, "F23: F2 avança o titulo para o sign-on")
	_check(not bool(game_screen.get("_options_open")), "F23: F2 não abre as opções")
	root.remove_child(main)
	main.free()

	# Canto 20x20 (x=300..319, y=179..199): toque avança como no resto do título.
	main = MAIN_SCENE.instantiate()
	root.add_child(main)
	game_screen = main.get_node("GameViewport/GameScreen") as Control
	_check(bool(main.call("start_game", 1986)), "F23: segunda sessão inicia no titulo")
	flow = game_screen.get("flow") as FlowScript
	var screen_rect: Rect2 = (main.get_node("ScreenTexture") as TextureRect).get_global_rect()
	_send_touch(main, screen_rect, Vector2(310.0, 190.0))
	_check(flow.state == FlowScript.State.SIGN_ON, "F23: toque no canto avança o titulo")
	_check(not bool(game_screen.get("_options_open")), "F23: toque no canto não abre as opções")
	root.remove_child(main)
	main.free()


## F24: tela de viagem com a geometria medida em `reference/screens-1986.md`
## §9.4. A moldura tem 11·n + 10 px (n=3 → y33..75; n=4 → y33..86 nas capturas
## `22_dest_*`; n=2 pela fórmula da decompilação de `init_travel_menu`). A
## barra de seleção e as linhas de texto usam o passo de 11 px a partir de
## y=38 (barra) e y=39 (texto). A tela não tem "(N hours)" (sem prova na
## origem, decisão de 02/11).
func _test_f24_travel_layout() -> void:
	_section("F24 viagem: chrome, lista e mapa medidos")
	var three: Dictionary = GameScreenScript.travel_list_layout(3)
	_check(
		three.get("frame", Rect2()) == Rect2(32.0, 33.0, 112.0, 43.0),
		"F24: moldura com 3 destinos ocupa y33..75 (captura London/Cairo)"
	)
	var four: Dictionary = GameScreenScript.travel_list_layout(4)
	_check(
		four.get("frame", Rect2()) == Rect2(32.0, 33.0, 112.0, 54.0),
		"F24: moldura com 4 destinos ocupa y33..86 (captura Athens/Sydney)"
	)
	var two: Dictionary = GameScreenScript.travel_list_layout(2)
	_check(
		two.get("frame", Rect2()) == Rect2(32.0, 33.0, 112.0, 32.0),
		"F24: moldura com 2 destinos pela formula 11n+10 da decompilacao"
	)
	_check(
		(four.get("text_y", []) as Array) == [39.0, 50.0, 61.0, 72.0],
		"F24: texto dos destinos em y=39/50/61/72 (passo 11)"
	)
	var bars: Array = three.get("bars", []) as Array
	_check(
		bars.size() == 3 and bars[0] == Rect2(40.0, 38.0, 96.0, 11.0)
			and bars[2] == Rect2(40.0, 60.0, 96.0, 11.0),
		"F24: barra de selecao em x40..135, y38 + 11*i, altura 11"
	)
	_check(
		is_equal_approx(float(three.get("center_x", 0.0)), 87.5),
		"F24: centro horizontal dos destinos em x=87.5"
	)
	_check(
		GameScreenScript.TRAVEL_MAP_PLATE == Rect2(24.0, 90.0, 272.0, 103.0)
			and GameScreenScript.TRAVEL_MAP_ORIGIN == Vector2(28.0, 94.0),
		"F24: placa branca x24..295 y90..192 e mapa 1002 em (28,94)"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	_check(
		not source.contains("hours") and not source.contains("Depart by plane"),
		"F24: tela de viagem sem \"(N hours)\" e sem cabecalho de acao"
	)


func _test_f25_investigate_layout() -> void:
	_section("F25 investigate: chrome, caixa de locais e icones medidos")
	var three: Dictionary = GameScreenScript.investigate_list_layout(3)
	_check(
		three.get("panel", Rect2()) == Rect2(20.0, 94.0, 136.0, 102.0),
		"F25: caixa da lista no P2 inferior, x20..155 y94..195"
	)
	var icons: Array = three.get("icons", []) as Array
	_check(
		icons.size() == 3 and icons[0] == Rect2(24.0, 102.0, 40.0, 22.0)
			and icons[1] == Rect2(68.0, 102.0, 40.0, 22.0)
			and icons[2] == Rect2(112.0, 102.0, 40.0, 22.0),
		"F25: icones 40x22 em x=24/68/112, y=102 (medidos em Cairo e London)"
	)
	var bars: Array = three.get("bars", []) as Array
	_check(
		bars.size() == 3 and bars[0] == Rect2(28.0, 162.0, 120.0, 11.0)
			and bars[2] == Rect2(28.0, 184.0, 120.0, 11.0),
		"F25: barra em x28..147, y162 + 11*i, altura 11"
	)
	_check(
		(three.get("text_y", []) as Array) == [163.0, 174.0, 185.0],
		"F25: texto dos locais em y=163/174/185 (passo 11)"
	)
	_check(
		is_equal_approx(float(three.get("center_x", 0.0)), 87.5),
		"F25: centro horizontal dos locais em x=87.5"
	)
	var landmarks: Dictionary = GameScreenScript.INVESTIGATE_LANDMARK_BY_LOCATION
	_check(
		landmarks.get("Museum", 0) == 103 and landmarks.get("Palace", 0) == 109
			and landmarks.get("Airport", 0) == 106
			and landmarks.get("Stock Exchange", 0) == 110
			and landmarks.get("Marketplace", 0) == 111,
		"F25: icones provados por captura (Museum 103, Palace 109, Airport 106, Stock Exchange 110, Marketplace 111)"
	)
	_check(
		landmarks.get("Bank", 0) == 101 and landmarks.get("Hotel", 0) == 102
			and landmarks.get("Sport Club", 0) == 104 and landmarks.get("Library", 0) == 105
			and landmarks.get("Foreign Ministry", 0) == 112,
		"F25b: icones provados por captura DOSBox (Bank 101, Hotel 102, Sport Club 104, Library 105, Foreign Ministry 112)"
	)
	_check(
		not landmarks.has("Harbor") and not landmarks.has("Riverfront"),
		"F25b: Harbor e Riverfront nao provados (sem captura), sem icone; [unk] em screens-1986 §9.5b"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var map_start: int = source.find("func _draw_map(")
	var map_end: int = source.find("func _draw_warrant()")
	var map_source: String = source.substr(map_start, map_end - map_start)
	_check(
		map_start >= 0 and map_end > map_start
			and not map_source.contains("%d. %s") and not map_source.contains("\">\"")
			and not map_source.contains("_frame_rect"),
		"F25: lista Investigate sem numeracao, sem marcador > e sem moldura"
	)


func _test_f27_warrant_message() -> void:
	_section("F27 mandado sem correspondência: Wait..., Suspects: e 11 linhas")
	var eleven: Dictionary = GameScreenScript.warrant_paper_layout(11)
	var eleven_y: Array = eleven.get("line_y", []) as Array
	_check(
		(eleven.get("paper", Rect2()) as Rect2) == Rect2(28.0, 33.0, 120.0, 121.0)
			and eleven_y.size() == 11 and eleven_y[0] == 34.0 and eleven_y[10] == 134.0
			and int(eleven.get("dropped", -1)) == 0,
		"F27: onze linhas cabem (cap-top 34..134, papel de y=33 a 153, nada sai)"
	)
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F27 textos do pacote (pacote gerado sem data/program.json)")
	else:
		var strings: Dictionary = pack.get_program_strings()
		_check(
			str(strings.get("warrant_wait", "")).begins_with("Wait...\r")
				and str(strings.get("warrant_suspects", "")) == "Suspects:\r"
				and not strings.has("warrant_none"),
			"F27: \"Wait...\" (0x04D1) e \"Suspects:\" vêm do pacote; sem a frase \"No warrant\""
		)
		var suspects: Array = pack.get_program_suspects()
		_check(
			suspects.size() == 10
				and str((suspects[5] as Dictionary).get("name", "")) == "Scar Graynolt",
			"F27: sexto suspeito é \"Scar Graynolt\" (13 caracteres, captura 02 e bytes brutos do EXE)"
		)
		var text: String = str(strings.get("warrant_wait", "")) + str(strings.get("warrant_suspects", ""))
		_check(
			not text.contains("No warrant") and not text.contains("issued"),
			"F27: nenhum texto de mensagem sem mandado contém a frase não original"
		)

func _test_f28_outcome_layout() -> void:
	_section("F28 desfecho: etapas da prisão, posições medidas e textos do pacote")
	_check(
		FlowScript.OUTCOME_STAGE_ARREST == 0
			and FlowScript.OUTCOME_STAGE_CHASE == 1
			and FlowScript.OUTCOME_STAGE_JAIL == 2
			and FlowScript.OUTCOME_STAGE_COUNT == 3,
		"F28: etapas na ordem de city_map_investigate (frase, perseguição, JAIL)"
	)
	_check(
		GameScreenScript.OUTCOME_CHASE_ORIGIN == Vector2(160.0, 78.0)
			and GameScreenScript.OUTCOME_CHASE_RESOURCE_ID == 2008
			and GameScreenScript.OUTCOME_JAIL_ORIGIN == Vector2(180.0, 12.0)
			and GameScreenScript.OUTCOME_JAIL_RESOURCE_ID == 2026
			and GameScreenScript.OUTCOME_JAIL_FIGURES_ORIGIN == Vector2(204.0, 82.0)
			and GameScreenScript.OUTCOME_JAIL_FIGURES_RESOURCE_ID == 2027
			and GameScreenScript.OUTCOME_JAIL_TEXT_OVERLAY_ORIGIN == Vector2(204.0, 103.0)
			and GameScreenScript.OUTCOME_JAIL_TEXT_OVERLAY_RESOURCE_ID == 2028,
		"F28: sprites de perseguição (2008 em 160,78), JAIL (2026 em 180,12), figuras (2027 em 204,82 e 2028 em 204,103)"
	)
	_check(
		GameScreenScript.OUTCOME_STAGE_TEXT_ORIGIN == Vector2(168.0, 99.0)
			and GameScreenScript.OUTCOME_STAGE_TEXT_WRAP == 128
			and GameScreenScript.OUTCOME_PANEL_RECT == Rect2(160.0, 4.0, 140.0, 142.0)
			and GameScreenScript.OUTCOME_WAIT_FIRST_Y == 163.0
			and GameScreenScript.OUTCOME_WAIT_STEP_Y == 10.0,
		"F28: frase em (168,99) com quebra 128; P3 de y=4 a 145; caixa de espera em cap-top 163 e 173"
	)
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F28 textos do pacote (pacote gerado sem data/program.json)")
		return
	var strings: Dictionary = pack.get_program_strings()
	_check(
		str(strings.get("suspect_fled", "")) == "There goes the suspect!",
		"F28: \"There goes the suspect!\" vem do pacote (captura 25_outcome_0)"
	)
	_check(
		str(strings.get("wait_continue", "")) == "Press any key\rto continue.",
		"F28: \"Press any key / to continue.\" vem do pacote (captura 26_epilogue_6)"
	)

## F29 (§9.9): próximo caso no papel do terminal, sem caixa modal nem Y/N
## desenhados. F29b: com a largura 108 do papel, "Your new rank is:" fica em
## uma linha (ver `WARRANT_WRAP_WIDTH`).
func _test_f29_next_case_layout() -> void:
	_section("F29 próximo caso: pergunta no papel, sem caixa modal")
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var start: int = source.find("func _draw_next_case()")
	var end: int = source.find("func _handle_city_key(")
	var next_source: String = source.substr(start, end - start)
	_check(
		start >= 0 and end > start
			and not next_source.contains("_frame_rect")
			and not next_source.contains("_draw_centered_line(\"Y\"")
			and not next_source.contains("_draw_centered_line(\"N\"")
			and not next_source.contains("Rect2(26.0, 48.0")
			and next_source.contains("_draw_outcome_transcript(true)"),
		"F29: _draw_next_case sem caixa x26..293 y48..151 nem botões Y/N; reutiliza o papel do epílogo"
	)
	var transcript_start: int = source.find("func _draw_outcome_transcript(")
	var transcript_end: int = source.find("func outcome_transcript_lines(")
	var transcript_source: String = source.substr(transcript_start, transcript_end - transcript_start)
	_check(
		transcript_source.contains("if next_case:")
			and transcript_source.contains("_draw_city_menu_items(-1)")
			and transcript_source.contains("_draw_outcome_wait_box()")
			and transcript_source.contains("if flow.outcome_arrest_shown():"),
		"F29: no próximo caso P4 é o menu sem destaque (sem caixa de espera); JAIL em P3 como no epílogo"
	)
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F29 papel do próximo caso (pacote gerado sem data/program.json)")
		return
	var flow: FlowScript = FlowScript.new()
	flow.configure({"strings": pack.get_program_strings()})
	flow.detective_name = "test"
	var pages: Array[String] = ["¸\rGood job, test, you have earned a promotion! \r¸\rYour new rank is:\rSleuth.\r"]
	flow.set("outcome_pages", pages)
	flow.set("outcome_page_index", 0)
	flow.set("screen", FlowScript.Screen.NEXT_CASE)
	var prompt_pages: Array[String] = flow.get_next_case_transcript_pages()
	_check(
		prompt_pages.size() == 2 and prompt_pages[1] == "\rReady for your next case, test?\r\r(Y/N)\r",
		"F29: papel do próximo caso = última página do epílogo + pergunta do pacote (prefixo, nome, sufixo)"
	)
	var screen: GameScreenScript = GameScreenScript.new()
	var test_font: FontScript = FontScript.new()
	test_font.load_program_font(pack.get_program_font())
	screen.font = test_font
	screen.flow = flow
	var lines: Array = screen.outcome_transcript_lines(true)
	screen.free()
	_check(
		lines.size() >= 3
			and str(lines[lines.size() - 1]) == "(Y/N)"
			and str(lines[lines.size() - 3]).begins_with("next case")
			and str(lines[lines.size() - 4]) == "Ready for your"
			and str(lines[lines.size() - 2]) == "",
		"F29: pergunta nas últimas linhas: 'Ready for your' / 'next case, test?' / em branco / '(Y/N)'"
	)
	var rank_index: int = lines.find("Your new rank is:")
	_check(
		rank_index >= 0
			and rank_index + 1 < lines.size()
			and str(lines[rank_index + 1]) == "Sleuth.",
		"F29b: papel do próximo caso tem 'Your new rank is:' numa linha só, seguida de 'Sleuth.' (largura 108)"
	)
	_check(
		GameScreenScript.warrant_paper_layout(11).get("line_y", []) as Array == [34.0, 44.0, 54.0, 64.0, 74.0, 84.0, 94.0, 104.0, 114.0, 124.0, 134.0],
		"F29: papel do próximo caso tem até 11 linhas, cap-top 34 a 134 (§9.9)"
	)
	_check(
		test_font.wrap_text("Your new rank is:", GameScreenScript.WARRANT_WRAP_WIDTH) == PackedStringArray(["Your new rank is:"]),
		"F29b: 'Your new rank is:' cabe em uma linha com WARRANT_WRAP_WIDTH (108)"
	)
	_check(
		test_font.wrap_text("Three cases  until your next promotion.", GameScreenScript.WARRANT_WRAP_WIDTH)
			== PackedStringArray(["Three cases", "until your next", "promotion."]),
		"F29b: 'Three cases / until your next / promotion.' com WARRANT_WRAP_WIDTH (108)"
	)
	_check(
		flow.screen == FlowScript.Screen.NEXT_CASE
			and flow.get_outcome_page_count() == 1
			and flow.detective_name == "test",
		"F29: montar o papel não muda a tela, o nome nem as páginas do epílogo"
	)

## F32 (§9.8): página de promoção com o nome "test" (captura 26_epilogue_10).
## O papel tem 10 linhas: 3 da frase, em branco, rank, em branco, 3 do
## "Three cases ...". Cap-tops 44..134 (sem o 34 extra de "DETECTIVE").
func _test_f32_promotion_transcript() -> void:
	_section("F32 papel de promoção com nome 'test' (10 linhas, §9.8)")
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F32 papel de promoção (pacote gerado sem data/program.json)")
		return
	var flow: FlowScript = FlowScript.new()
	flow.configure({"strings": pack.get_program_strings()})
	flow.detective_name = "test"
	var pages: Array[String] = ["¸\rGood job, test, you have earned a promotion! \r¸\rYour new rank is:\rSleuth.\r¸\rThree cases  until your next promotion.\r"]
	flow.set("outcome_pages", pages)
	flow.set("outcome_page_index", 0)
	flow.set("screen", FlowScript.Screen.OUTCOME)
	var test_font: FontScript = FontScript.new()
	test_font.load_program_font(pack.get_program_font())
	var screen: GameScreenScript = GameScreenScript.new()
	screen.font = test_font
	screen.flow = flow
	var lines: Array = screen.outcome_transcript_lines(false)
	screen.free()
	var expected: Array = [
		"Good job, test,", "you have earned", "a promotion!", "",
		"Your new rank is:", "Sleuth.", "",
		"Three cases", "until your next", "promotion.",
	]
	_check(
		lines == expected,
		"F32: papel de promoção com 'test' = 10 linhas esperadas (got %d linhas)" % lines.size()
	)

## F30 (§9.10): página do roster do epílogo. É um marcador de página, desenhado
## como tela cheia; não há o texto inventado "INTERPOL ROSTER" e o roster
## desenha no máximo 13 registros.
func _test_f30_roster_page() -> void:
	_section("F30 roster: marcador de página, tela cheia e textos do pacote")
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var flow_source: String = FileAccess.get_file_as_string("res://src/core/game_flow.gd")
	var draw_start: int = source.find("func _draw_outcome()")
	var draw_end: int = source.find("func _draw_outcome_stage(")
	var draw_source: String = source.substr(draw_start, draw_end - draw_start)
	_check(
		draw_start >= 0 and draw_end > draw_start
			and draw_source.contains("FlowScript.OUTCOME_PAGE_ROSTER")
			and draw_source.contains("_draw_roster_screen()")
			and not draw_source.contains("INTERPOL")
			and not draw_source.contains("_frame_rect(Rect2(6.0"),
		"F30: _draw_outcome desenha o roster como tela cheia, sem o quadro antigo nem texto INTERPOL"
	)
	_check(
		not source.contains("INTERPOL ROSTER") and not flow_source.contains("INTERPOL ROSTER"),
		"F30: 'INTERPOL ROSTER' não existe em game_screen.gd nem em game_flow.gd (invenção do port)"
	)
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F30 textos do roster (pacote gerado sem data/program.json)")
	else:
		var strings: Dictionary = pack.get_program_strings()
		_check(
			str(strings.get("roster_title", "")) == "Acme Detective Roster"
				and str(strings.get("roster_name", "")) == "Name:"
				and str(strings.get("roster_rank", "")) == "Rank:"
				and str(strings.get("roster_cases", "")) == "Cases:"
				and str(strings.get("roster_continue", "")) == "Press any key to continue.",
			"F30: textos do roster vêm do pacote (offsets 0xE2AC, 0xE287, 0xE2A6, 0xE21E, 0xE203)"
		)
	var runs_ok: bool = true
	var expected_runs: Array = [25, 22, 21, 20, 20, 20, 19, 19, 19]
	for index: int in range(expected_runs.size()):
		if GameScreenScript.roster_frame_run_end(index + 4) != int(expected_runs[index]):
			runs_ok = false
	_check(
		runs_ok,
		"F30: moldura do roster: borda de 4 px e cantos x25/x22/x21/x20/x19 (captura 26_9)"
	)

	if not _f6_ensure_pack():
		print("  SKIP  F30 fluxo do roster (pacote gerado ausente)")
		return
	var flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if flow == null:
		_check(false, "F30: fluxo de sucesso inicia")
		return
	for index: int in range(13):
		flow.roster.append({"name": "R%02d" % index, "solved": index % 3})
	_check(flow.roster.size() == 14, "F30: fixture com 14 registros (detetive + 13)")
	_check(
		_f11_arrest(flow, flow.engine.suspect_index)
			and flow.engine.outcome == EngineScript.Outcome.SUCCESS,
		"F30: caso de sucesso chega ao esconderijo"
	)
	var pages: Array[String] = flow.outcome_pages
	var count: int = pages.size()
	_check(count == 5, "F30: sucesso tem as cinco páginas do epílogo")
	_check(
		count >= 3 and pages[count - 2] == FlowScript.OUTCOME_PAGE_ROSTER,
		"F30: roster fica entre o rank e a promoção (penúltima página)"
	)
	var invented: bool = false
	for page: String in pages:
		if FontScript.clean_text(page).contains("INTERPOL ROSTER"):
			invented = true
	_check(not invented, "F30: nenhuma página do epílogo traz 'INTERPOL ROSTER'")
	var records: Array = flow.get_roster_lines()
	_check(
		records.size() == FlowScript.ROSTER_MAX_LINES,
		"F30: página do roster tem no máximo 13 registros (o 14.º fica de fora)"
	)
	if records.size() >= 2:
		var first: Dictionary = records[0] as Dictionary
		_check(
			str(first.get("name", "")) == "TESTER"
				and int(first.get("cases", -1)) == 1
				and str(first.get("rank", "")) == "Sleuth",
			"F30: primeiro registro é o detetive, com o caso recém-resolvido e rank Sleuth"
		)
		var second: Dictionary = records[1] as Dictionary
		_check(
			str(second.get("name", "")) == "R00"
				and int(second.get("cases", -1)) == 0
				and str(second.get("rank", "")) == "Rookie",
			"F30: demais registros seguem a ordem do arquivo, com rank e casos próprios"
		)
	flow.set("outcome_page_index", count - 1)
	var transcript: Array[String] = flow.get_outcome_transcript_pages()
	_check(
		transcript.size() == 1 and transcript[0] == pages[count - 1],
		"F30: o papel limpa no roster: a promoção é a única página depois dele"
	)


## F7 (§9.11): Hall da Fama por Ctrl-F no menu principal da cidade. Layout pelas
## posições medidas nas capturas hall_empty/hall_names (0 px no compare_f18).
func _test_f7_hall_of_fame() -> void:
	_section("F7 Hall da Fama: Ctrl-F, qualquer tecla e layout")
	_check(
		GameScreenScript.hall_entry_origin(0) == Vector2(28.0, 22.0)
			and GameScreenScript.hall_entry_origin(1) == Vector2(160.0, 22.0)
			and GameScreenScript.hall_entry_origin(2) == Vector2(28.0, 33.0)
			and GameScreenScript.hall_entry_origin(27) == Vector2(160.0, 165.0),
		"F7: entradas em duas colunas (x28 e x160), linhas de 11 px a partir de y=22 (captura hall_names)"
	)
	if not _f6_ensure_pack():
		print("  SKIP  F7 fluxo do Hall (pacote gerado ausente)")
		return
	var flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if flow == null:
		_check(false, "F7: fluxo de cidade inicia")
		return
	_check(flow.screen == FlowScript.Screen.CITY_MENU, "F7: fixture começa no menu principal")
	flow.hall_of_fame = [{"name": "gregory", "solved": 0}, {"name": "nicholas", "solved": 0}]
	_check(
		flow.get_hall_of_fame_lines() == PackedStringArray(["gregory", "nicholas"]),
		"F7: nomes do Hall na ordem do arquivo"
	)
	_check(flow.open_hall_of_fame() and flow.hall_of_fame_open, "F7: Hall abre no menu principal")
	_check(flow.close_hall_of_fame() and not flow.hall_of_fame_open, "F7: qualquer tecla fecha o Hall")
	_check(not flow.close_hall_of_fame(), "F7: fechar com o Hall fechado não faz nada")
	flow.city_menu_activate(1)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "F7: fixture entra no menu de viagem")
	_check(not flow.open_hall_of_fame(), "F7: fora do menu principal o Hall não abre (não provado)")
	flow.close_screen()

	var main: Node = MAIN_SCENE.instantiate()
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		print("  SKIP  F7 cena do Hall (pacote sem dados de programa)")
		root.remove_child(main)
		main.free()
		return
	var scene_flow: FlowScript = game_screen.get("flow") as FlowScript
	_send_key(main, KEY_ENTER)
	for letter: String in ["T", "E", "S", "T"]:
		_send_key(main, letter.unicode_at(0))
	_send_key(main, KEY_ENTER)
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(scene_flow.state == FlowScript.State.CITY, "F7: teclado chega à cidade")
	_send_ctrl_key(main, KEY_L)
	_send_ctrl_key(main, KEY_D)
	_check(not scene_flow.hall_of_fame_open, "F7: Ctrl-L e Ctrl-D não abrem o Hall")
	_send_ctrl_key(main, KEY_F)
	_check(scene_flow.hall_of_fame_open, "F7: Ctrl-F abre o Hall no menu da cidade")
	_send_key(main, KEY_A)
	_check(
		not scene_flow.hall_of_fame_open and scene_flow.screen == FlowScript.Screen.CITY_MENU,
		"F7: qualquer tecla fecha o Hall e volta ao menu da cidade"
	)
	root.remove_child(main)
	main.free()


## F30b (§9.11): Ctrl-L no menu principal da cidade abre a página do roster
## (0x219c5), reusando o desenho F30 (`_draw_roster_screen`) com o rodapé
## "Press any key to continue."; qualquer tecla fecha e volta ao menu.
func _test_f30b_roster_screen() -> void:
	_section("F30b roster na cidade: Ctrl-L, qualquer tecla e layout F30")
	_check(
		GameScreenScript.ROSTER_FOOTER_Y == 183.0
			and GameScreenScript.roster_cases_x(7) == 265.0
			and GameScreenScript.roster_cases_x(14) == 261.0,
		"F30b: rodapé em y=183; contagem centrada em x=268 (1 dígito x265, 2 dígitos x261; capturas roster_current/roster_two_digits)"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var city_start: int = source.find("func _draw_city()")
	var city_end: int = source.find("func _draw_city_menu()")
	var city_source: String = source.substr(city_start, city_end - city_start)
	_check(
		city_start >= 0 and city_end > city_start
			and city_source.contains("flow.roster_open")
			and city_source.contains("_draw_roster_screen()"),
		"F30b: a cidade desenha o roster por Ctrl-L quando `flow.roster_open`"
	)
	var roster_start: int = source.find("func _draw_roster_screen(")
	var roster_end: int = source.find("func _draw_roster_frame()")
	var roster_source: String = source.substr(roster_start, roster_end - roster_start)
	_check(
		roster_start >= 0 and roster_end > roster_start
			and roster_source.contains("roster_continue")
			and roster_source.contains("get_roster_lines()"),
		"F30b: a sobreposição reusa `_draw_roster_screen` (registros + rodapé 0xE203), sem desenho paralelo"
	)
	_check(
		not city_source.contains("Acme Detective Roster"),
		"F30b: o texto do título vem do pacote, não de literal na cidade"
	)

	if not _f6_ensure_pack():
		print("  SKIP  F30b fluxo do roster na cidade (pacote gerado ausente)")
		return
	var flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if flow == null:
		_check(false, "F30b: fluxo de cidade inicia")
		return
	flow.roster = [
		{"name": "nicholas", "solved": 0},
		{"name": "gregory", "solved": 10},
		{"name": "abcdefghijklmnop", "solved": 0},
	]
	_check(
		flow.screen == FlowScript.Screen.CITY_MENU and not flow.roster_open,
		"F30b: fixture começa no menu principal com o roster fechado"
	)
	_check(flow.open_roster() and flow.roster_open, "F30b: roster abre no menu principal")
	var lines: Array = flow.get_roster_lines()
	_check(
		lines.size() == 3
			and str((lines[1] as Dictionary).get("rank", "")) == "Ace Detective"
			and int((lines[1] as Dictionary).get("cases", 0)) == 10,
		"F30b: a sobreposição mostra nome, rank e casos do roster do fluxo"
	)
	_check(flow.close_roster() and not flow.roster_open, "F30b: qualquer tecla fecha o roster")
	_check(not flow.close_roster(), "F30b: fechar com o roster fechado não faz nada")
	flow.city_menu_activate(1)
	_check(flow.screen == FlowScript.Screen.TRAVEL, "F30b: fixture entra no menu de viagem")
	_check(
		not flow.open_roster() and not flow.roster_open,
		"F30b: fora do menu principal o roster não abre (não provado)"
	)
	flow.close_screen()

	var main: Node = MAIN_SCENE.instantiate()
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		print("  SKIP  F30b cena do roster (pacote sem dados de programa)")
		root.remove_child(main)
		main.free()
		return
	var scene_flow: FlowScript = game_screen.get("flow") as FlowScript
	_send_key(main, KEY_ENTER)
	for letter: String in ["T", "E", "S", "T"]:
		_send_key(main, letter.unicode_at(0))
	_send_key(main, KEY_ENTER)
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(scene_flow.state == FlowScript.State.CITY, "F30b: teclado chega à cidade")
	_send_ctrl_key(main, KEY_F)
	var hall_was_open: bool = scene_flow.hall_of_fame_open
	_send_key(main, KEY_ESCAPE)
	_check(hall_was_open and not scene_flow.roster_open, "F30b: Ctrl-F abre o Hall, não o roster")
	_send_ctrl_key(main, KEY_L)
	_check(
		scene_flow.roster_open and not scene_flow.hall_of_fame_open,
		"F30b: Ctrl-L abre o roster no menu da cidade (sem abrir o Hall)"
	)
	_send_key(main, KEY_A)
	_check(
		not scene_flow.roster_open and scene_flow.screen == FlowScript.Screen.CITY_MENU,
		"F30b: qualquer tecla fecha o roster e volta ao menu da cidade"
	)
	_send_ctrl_key(main, KEY_L)
	_check(scene_flow.roster_open, "F30b: Ctrl-L reabre o roster")
	_send_ctrl_key(main, KEY_L)
	_check(not scene_flow.roster_open, "F30b: Ctrl-L com o roster aberto também fecha (qualquer tecla)")
	root.remove_child(main)
	main.free()


## F9 (§9.11): menu CTRL-D (0x210dc) no menu principal da cidade. Teclas pela
## tabela do assembly 0x234dc, seleção 1-based, wrap circular, pulo de '~',
## remoção com gravação imediata (0x2198e), índice clampado e menu vazio.
func _test_f9_ctrl_d_menu() -> void:
	_section("F9 menu CTRL-D: seleção, destaque, remoção e menu vazio")
	_check(
		GameScreenScript.ROSTER_BAR_FIRST_Y == 35.0
			and GameScreenScript.ROSTER_BAR_HEIGHT == 11.0
			and GameScreenScript.ROSTER_BAR_X == 28.0
			and GameScreenScript.ROSTER_BAR_WIDTH == 264.0
			and GameScreenScript.roster_bar_rect(1) == Rect2(28.0, 35.0, 264.0, 11.0)
			and GameScreenScript.roster_bar_rect(2) == Rect2(28.0, 46.0, 264.0, 11.0),
		"F9: barra y35..45, x28..291 (DS:0xdf99 = 35,14,11,132; capturas ctrl_d_menu e ctrl_d_menu_move)"
	)
	var header_underline: Rect2 = GameScreenScript.ROSTER_HEADER_UNDERLINES[0]
	_check(
		header_underline.end.y <= GameScreenScript.roster_bar_rect(1).position.y,
		"F9: a barra começa em y35 e não afeta o sublinhado do cabeçalho (y30..31)"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var city_start: int = source.find("func _draw_city()")
	var city_end: int = source.find("func _draw_city_menu()")
	var city_source: String = source.substr(city_start, city_end - city_start)
	_check(
		city_source.contains("flow.roster_delete_open")
			and city_source.contains("_draw_roster_delete_menu()"),
		"F9: a cidade desenha o menu CTRL-D quando `flow.roster_delete_open`"
	)
	_check(
		not source.contains("No detectives to delete!")
			and not source.contains("Use (ENTER) to delete, (ESC) to abort."),
		"F9: textos do menu vêm do pacote (0xE225/0xE28D), sem literais no código"
	)
	if not _f6_ensure_pack():
		print("  SKIP  F9 fluxo do menu CTRL-D (pacote gerado ausente)")
		return
	var strings: Dictionary = _f6_pack.get_program_strings()
	_check(
		str(strings.get("roster_delete_footer", "")) == "Use (ENTER) to delete, (ESC) to abort."
			and str(strings.get("roster_empty", "")) == "No detectives to delete!",
		"F9: rodapé 0xE225 e mensagem 0xE28D vêm do pacote"
	)

	var title_flow: FlowScript = FlowScript.new()
	title_flow.configure(_f6_pack.load_program_data())
	title_flow.set_case_data(_f6_city_map)
	title_flow.start(1986, _f6_pack.get_cities())
	_check(
		title_flow.state == FlowScript.State.TITLE and not title_flow.open_roster_delete(),
		"F9: Ctrl-D no título não abre o menu (só na cidade, como Ctrl-F/L)"
	)

	var flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	if flow == null:
		_check(false, "F9: fluxo de cidade inicia")
		return
	flow.roster = [
		{"name": "alpha", "solved": 0},
		{"name": "beta", "solved": 1},
		{"name": "~gone", "solved": 0},
		{"name": "gamma", "solved": 2},
	]
	_check(flow.open_roster_delete() and flow.roster_delete_open, "F9: Ctrl-D abre no menu principal")
	_check(
		flow.roster_delete_index == 1 and not flow.roster_delete_bar_hidden,
		"F9: seleção 1-based começa em 1 (0x21156), com a barra ligada"
	)
	_check(
		flow.roster_delete_move(1) and flow.roster_delete_index == 2,
		"F9: descer vai do 1.º para o 2.º registro"
	)
	_check(
		flow.roster_delete_move(1) and flow.roster_delete_index == 4,
		"F9: descer pula o registro '~' (2 → 4, 0x2353b)"
	)
	_check(
		flow.roster_delete_move(1) and flow.roster_delete_index == 1,
		"F9: wrap circular do último para o primeiro"
	)
	_check(
		flow.roster_delete_move(-1) and flow.roster_delete_index == 4,
		"F9: wrap circular do primeiro para o último"
	)
	_check(
		flow.roster_delete_move(-1) and flow.roster_delete_index == 2,
		"F9: subir pula o registro '~' (4 → 2)"
	)
	flow.roster = [{"name": "~a", "solved": 0}, {"name": "~b", "solved": 0}]
	flow.roster_delete_index = 1
	_check(
		not flow.roster_delete_move(1) and flow.roster_delete_index == 1,
		"F9: se todos os registros são '~', a seleção não muda (0x2353d)"
	)
	flow.city_menu_activate(1)
	_check(
		not flow.open_roster_delete(),
		"F9: fora do menu principal da cidade o menu não abre (não provado)"
	)
	flow.close_screen()

	flow.roster = [
		{"name": "alpha", "solved": 0},
		{"name": "beta", "solved": 1},
		{"name": "gamma", "solved": 2},
	]
	flow.open_roster_delete()
	flow.roster_delete_move(1)
	_check(flow.roster_delete_apply(), "F9: ENTER apaga a linha selecionada")
	_check(
		flow.get_roster_delete_count() == 2
			and str((flow.roster[1] as Dictionary).get("name", "")) == "gamma",
		"F9: count−1 e os registros deslocam (0x21180/REP MOVSB)"
	)
	_check(
		flow.roster_delete_bar_hidden and flow.roster_delete_index == 2,
		"F9: a barra não volta até a próxima tecla"
	)
	_check(
		flow.roster_delete_apply() and flow.roster_delete_index == 1,
		"F9: apagar o último registro clampa o índice (bug de ~64 KB não replicado)"
	)
	_check(
		flow.roster_delete_apply() and flow.get_roster_delete_count() == 0
			and flow.roster_delete_index == 0 and flow.roster_delete_bar_hidden,
		"F9: apagar o único registro deixa count 0 e sem seleção"
	)
	_check(not flow.roster_delete_apply(), "F9: duplo ENTER no roster vazio não apaga nem desloca")

	# Gravação imediata (0x2198e) em diretório isolado; o save real não é tocado.
	var store_dir: String = _f8_dir("f9_ctrl_d")
	var store: SaveStoreScript = SaveStoreScript.new(store_dir)
	var saved_flow: FlowScript = _f6_flow_to_city(1986, 0, -1)
	saved_flow.attach_save_store(store)
	saved_flow.roster = [
		{"name": "alpha", "solved": 0},
		{"name": "beta", "solved": 1},
		{"name": "gamma", "solved": 2},
	]
	saved_flow.open_roster_delete()
	saved_flow.roster_delete_move(1)
	var real_save_path: String = "user://saves/carmen-1986-detectiv.json"
	var real_save_before: String = FileAccess.get_file_as_string(real_save_path)
	_check(saved_flow.roster_delete_apply(), "F9: apagar com store grava na hora")
	_check(
		FileAccess.file_exists(store.detective_path())
			and FileAccess.file_exists(store.hall_of_fame_path()),
		"F9: DETECTIV.DAT e HALLFAME.DAT equivalentes são gravados (0x2198e)"
	)
	var saved_doc: Dictionary = _read_json_file(store.detective_path())
	var saved_roster: Array = saved_doc.get("roster", []) as Array
	var saved_names: PackedStringArray = PackedStringArray()
	for entry_value: Variant in saved_roster:
		if typeof(entry_value) == TYPE_DICTIONARY:
			saved_names.append(str((entry_value as Dictionary).get("name", "")))
	_check(
		saved_names == PackedStringArray(["alpha", "gamma"]),
		"F9: o arquivo salvo reflete a remoção e o deslocamento"
	)
	_check(
		SaveStoreScript.default_root() == "user://f8_tests"
			and store_dir.begins_with("user://f8_tests/"),
		"F9: a gravação usa a raiz isolada dos testes, não `user://saves`"
	)
	_check(
		FileAccess.get_file_as_string(real_save_path) == real_save_before,
		"F9: o save real (`user://saves`) não é tocado pelo apagar"
	)

	# Teclas e menu vazio pelo caminho do jogador (cena real).
	var main: Node = MAIN_SCENE.instantiate()
	root.add_child(main)
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if game_screen == null or not bool(main.call("start_game", 1986)):
		print("  SKIP  F9 cena do menu CTRL-D (pacote sem dados de programa)")
		root.remove_child(main)
		main.free()
		return
	var scene_flow: FlowScript = game_screen.get("flow") as FlowScript
	_send_key(main, KEY_ENTER)
	for letter: String in ["T", "E", "S", "T"]:
		_send_key(main, letter.unicode_at(0))
	_send_key(main, KEY_ENTER)
	for _page: int in range(4):
		_send_key(main, KEY_SPACE)
	_check(scene_flow.state == FlowScript.State.CITY, "F9: teclado chega à cidade")
	scene_flow.roster = [
		{"name": "alpha", "solved": 0},
		{"name": "beta", "solved": 1},
		{"name": "gamma", "solved": 2},
	]
	_send_ctrl_key(main, KEY_D)
	_check(
		scene_flow.roster_delete_open and scene_flow.roster_delete_index == 1,
		"F9: Ctrl-D abre o menu pelo caminho do jogador"
	)
	_send_key(main, KEY_DOWN)
	_check(scene_flow.roster_delete_index == 2, "F9: seta ↓ desce")
	_send_key(main, KEY_UP)
	_check(scene_flow.roster_delete_index == 1, "F9: seta ↑ sobe")
	_send_key(main, KEY_SPACE)
	_check(
		scene_flow.roster_delete_index == 2,
		"F9: espaço desce (+1 no assembly 0x234e7→0x23510)"
	)
	_send_key(main, KEY_LEFT)
	_check(scene_flow.roster_delete_index == 1, "F9: seta ← sobe")
	_send_key(main, KEY_RIGHT)
	_check(scene_flow.roster_delete_index == 2, "F9: seta → desce")
	_send_key(main, KEY_A)
	_check(
		scene_flow.roster_delete_index == 2 and scene_flow.roster_delete_open,
		"F9: qualquer outra tecla não faz nada"
	)
	_send_key(main, KEY_ESCAPE)
	_check(not scene_flow.roster_delete_open, "F9: ESC aborta o menu")
	_send_ctrl_key(main, KEY_D)
	_send_key(main, KEY_DOWN)
	var scene_real_before: String = FileAccess.get_file_as_string(real_save_path)
	_send_key(main, KEY_ENTER)
	_check(
		scene_flow.get_roster_delete_count() == 2
			and str((scene_flow.roster[1] as Dictionary).get("name", "")) == "gamma"
			and scene_flow.roster_delete_bar_hidden,
		"F9: ENTER na cena apaga, desloca e esconde a barra"
	)
	var scene_doc: Dictionary = _read_json_file(
		"user://f8_tests/carmen-1986-detectiv.json"
	)
	var scene_names: PackedStringArray = PackedStringArray()
	for entry_value: Variant in (scene_doc.get("roster", []) as Array):
		if typeof(entry_value) == TYPE_DICTIONARY:
			scene_names.append(str((entry_value as Dictionary).get("name", "")))
	_check(
		scene_names == PackedStringArray(["alpha", "gamma"]),
		"F9: a cena grava o roster apagado no diretório isolado na hora"
	)
	_check(
		FileAccess.get_file_as_string(real_save_path) == scene_real_before,
		"F9: a cena também não toca o save real"
	)
	_send_key(main, KEY_A)
	_check(
		scene_flow.roster_delete_open and not scene_flow.roster_delete_bar_hidden,
		"F9: a próxima tecla repõe a barra"
	)
	_send_key(main, KEY_ESCAPE)
	_check(not scene_flow.roster_delete_open, "F9: ESC fecha depois de repor a barra")

	scene_flow.roster = [{"name": "only", "solved": 0}]
	_send_ctrl_key(main, KEY_D)
	_check(
		scene_flow.roster_delete_open and scene_flow.roster_delete_index == 1,
		"F9: menu reabre com um registro"
	)
	_send_key(main, KEY_ENTER)
	_check(
		scene_flow.get_roster_delete_count() == 0 and scene_flow.roster_delete_index == 0,
		"F9: apagar o último registro deixa o menu vazio"
	)
	_send_key(main, KEY_A)
	_check(not scene_flow.roster_delete_open, "F9: no menu vazio qualquer tecla fecha (0x28a8)")
	_send_ctrl_key(main, KEY_D)
	_check(
		scene_flow.roster_delete_open and scene_flow.get_roster_delete_count() == 0
			and scene_flow.roster_delete_index == 0,
		"F9: menu vazio abre sem seleção (captura ctrl_d_menu_empty)"
	)
	_send_key(main, KEY_ESCAPE)
	_check(not scene_flow.roster_delete_open, "F9: ESC também fecha o menu vazio")

	scene_flow.city_menu_activate(1)
	_send_ctrl_key(main, KEY_D)
	_check(
		not scene_flow.roster_delete_open,
		"F9: Ctrl-D não abre fora do menu principal (menu de viagem)"
	)
	root.remove_child(main)
	main.free()


func _test_f33_signon_refusals() -> void:
	_section("F33 sign-on: 14.º registro, Hall e caminho feliz")
	_check(FlowScript.ROSTER_MAX_LINES == 13, "F33: ROSTER_MAX_LINES é 13 (0x0D)")
	if not _f6_ensure_pack():
		print("  SKIP  F33 fluxo do sign-on (pacote gerado ausente)")
		return
	var strings: Dictionary = _f6_pack.get_program_strings()
	_check(
		str(strings.get("sign_on_files_full", "")).contains("Interpol files are full.")
			and str(strings.get("sign_on_files_full", "")).contains("delete (use CTRL-D)"),
		"F33: mensagem 0xE7C0 vem do pacote"
	)
	_check(
		str(strings.get("sign_on_famous", "")).contains("You're a famous Ace Detective!")
			and str(strings.get("sign_on_famous", "")).contains("assumed name."),
		"F33: mensagem 0xE444 vem do pacote"
	)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	_check(
		not source.contains("Interpol files are full.")
			and not source.contains("You're a famous Ace Detective!"),
		"F33: nenhuma das mensagens é literal no código"
	)

	var flow: FlowScript = _f33_sign_on_flow()
	if flow == null:
		_check(false, "F33: fluxo do sign-on inicia")
		return
	for index: int in range(11):
		flow.roster.append({"name": "R%02d" % index, "solved": 0})
	flow.roster.append({"name": "fill12", "solved": 0})
	flow.roster.append({"name": "fill13", "solved": 0})
	var full_roster: Array = flow.roster.duplicate(true)
	for index: int in range("newcomer".length()):
		flow.type_character("newcomer".substr(index, 1))
	_check(not flow.submit_name(), "F33: 14.º registro recusado (0x2178F)")
	_check(
		flow.state == FlowScript.State.SIGN_ON,
		"F33: recusa do roster volta ao prompt"
	)
	_check(
		flow.roster == full_roster and flow.roster.size() == FlowScript.ROSTER_MAX_LINES,
		"F33: recusa do roster não cria o 14.º registro"
	)
	_check(
		flow.sign_on_paper == ["sign_on_files_full", "sign_on_prompt"],
		"F33: papel do 0xE7C0 traz a mensagem e o prompt (0x16C7)"
	)
	_check(not flow.sign_on_waiting_key, "F33: 0xE7C0 não espera tecla (0x2179A)")
	_check(
		flow.detective_name == "newcomer" and flow.sign_on_input_fresh,
		"F33: buffer preservado; o line edit recomeça vazio (DI=0)"
	)
	flow.type_character("Z")
	_check(
		flow.detective_name == "Z" and not flow.sign_on_input_fresh,
		"F33: o primeiro caractere sobrescreve o buffer preservado (0x2062F)"
	)

	var hall_flow: FlowScript = _f33_sign_on_flow()
	if hall_flow == null:
		_check(false, "F33: fluxo do Hall inicia")
		return
	hall_flow.hall_of_fame = [
		{"name": "test", "solved": 0},
		{"name": "gregory", "solved": 0},
		{"name": "nicholas", "solved": 0},
	]
	for index: int in range("TEST".length()):
		hall_flow.type_character("TEST".substr(index, 1))
	_check(not hall_flow.submit_name(), "F33: nome já na Hall é recusado (0x21736)")
	_check(
		hall_flow.state == FlowScript.State.SIGN_ON and hall_flow.roster.is_empty(),
		"F33: recusa do Hall não cria registro e volta ao sign-on"
	)
	_check(
		hall_flow.sign_on_paper == ["sign_on_famous"],
		"F33: papel do Hall traz a mensagem 0xE444"
	)
	_check(hall_flow.sign_on_waiting_key, "F33: Hall espera qualquer tecla (0x1A51)")
	_check(
		hall_flow.detective_name == "TEST" and hall_flow.sign_on_input_fresh,
		"F33: nome da recusa do Hall preservado no buffer"
	)
	_check(
		hall_flow.dismiss_sign_on_notice() and not hall_flow.sign_on_waiting_key,
		"F33: qualquer tecla dispensa o aviso do Hall"
	)
	_check(
		hall_flow.sign_on_paper == ["sign_on_famous", "sign_on_prompt"]
			and hall_flow.state == FlowScript.State.SIGN_ON,
		"F33: depois da tecla o prompt volta ao papel"
	)
	_check(
		not hall_flow.dismiss_sign_on_notice(),
		"F33: dispensar sem aviso pendente não faz nada"
	)

	var happy: FlowScript = _f33_sign_on_flow()
	if happy == null:
		_check(false, "F33: fluxo do caminho feliz inicia")
		return
	for index: int in range("DETECTIVE".length()):
		happy.type_character("DETECTIVE".substr(index, 1))
	_check(happy.submit_name(), "F33: caminho feliz continua aceitando o nome")
	_check(
		happy.state == FlowScript.State.ASSIGNMENT
			and happy.roster.size() == 1
			and str((happy.roster[0] as Dictionary).get("name", "")) == "DETECTIVE",
		"F33: caminho feliz cria o registro e chega à atribuição"
	)

	var existing: FlowScript = _f33_sign_on_flow()
	if existing == null:
		_check(false, "F33: fluxo de nome existente inicia")
		return
	existing.roster = [{"name": "TEST", "solved": 5}]
	for index: int in range("test".length()):
		existing.type_character("test".substr(index, 1))
	_check(
		existing.submit_name() and existing.roster.size() == 1,
		"F33: nome já no roster é adotado, sem duplicar"
	)


## F33 (§9.11): fluxo parado no sign-on, sem tocar em saves.
func _f33_sign_on_flow() -> FlowScript:
	if not _f6_ensure_pack():
		return null
	var flow: FlowScript = FlowScript.new()
	flow.configure(_f6_pack.load_program_data())
	flow.set_case_data(_f6_city_map)
	if not flow.start(1986, _f6_pack.get_cities()):
		return null
	if not flow.advance_to_sign_on():
		return null
	return flow


func _test_f26_warrant_layout() -> void:
	_section("F26 mandado: terminal, CRIME COMPUTER e destaque medidos")
	var blank: Dictionary = GameScreenScript.warrant_paper_layout(1)
	_check(
		blank.get("paper", Rect2()) == Rect2(28.0, 123.0, 120.0, 31.0)
			and (blank.get("line_y", []) as Array) == [134.0],
		"F26: papel com uma linha em x28..147, topo y=123 e linha em y=134 (captura 12)"
	)
	var result: Dictionary = GameScreenScript.warrant_paper_layout(8)
	var result_y: Array = result.get("line_y", []) as Array
	_check(
		result.get("paper", Rect2()) == Rect2(28.0, 53.0, 120.0, 101.0)
			and result_y.size() == 8 and result_y[0] == 64.0 and result_y[7] == 134.0,
		"F26: oito linhas com topo do papel em y=53 e passo 10 (captura 20)"
	)
	var overflow: Dictionary = GameScreenScript.warrant_paper_layout(12)
	_check(
		int(overflow.get("dropped", -1)) == 1
			and (overflow.get("paper", Rect2()) as Rect2).position.y == 33.0,
		"F26/F27: mais de onze linhas param no topo de P2 (y=33); excesso sai pelo topo"
	)
	_check(
		GameScreenScript.warrant_row_cap_y(0) == 45.0
			and GameScreenScript.warrant_row_cap_y(4) == 89.0
			and GameScreenScript.warrant_row_cap_y(6) == 111.0,
		"F26: campos em y=45+11*i, COMPUTE na linha 6 (y=111; linha 5 em branco)"
	)
	_check(
		GameScreenScript.warrant_row_bar(0) == Rect2(168.0, 44.0, 124.0, 11.0)
			and GameScreenScript.warrant_row_bar(6) == Rect2(168.0, 110.0, 124.0, 11.0),
		"F26: barra de campo 124x11 em x=168, um pixel acima do cap-top"
	)
	var pack: ResourcePackScript = _load_f5_pack()
	if pack == null or not pack.has_program_data():
		print("  SKIP  F26 textos do pacote (pacote gerado sem data/program.json)")
	else:
		var strings: Dictionary = pack.get_program_strings()
		_check(
			str(strings.get("warrant_ready", "")) == "READY.\r"
				and str(strings.get("warrant_title", "")) == "CRIME COMPUTER"
				and str(strings.get("warrant_suspect", "")) == "Suspect:\r"
				and str(strings.get("warrant_issued", "")) == "You now have a warrant to arrest:\r",
			"F26: textos do terminal e do título vêm do pacote (offsets 0x04B3, 0x02E4, 0x04BB, 0x04DC)"
		)
		var font: FontScript = FontScript.new()
		font.load_program_font(pack.get_program_font())
		var wrapped: PackedStringArray = font.wrap_text(
			"You now have a warrant to arrest:", GameScreenScript.WARRANT_WRAP_WIDTH
		)
		_check(
			wrapped == PackedStringArray(["You now have a", "warrant to", "arrest:"]),
			"F26: frase de emissão quebra em 'You now have a / warrant to / arrest:' (captura 20)"
		)
	var source: String = FileAccess.get_file_as_string("res://src/app/game_screen.gd")
	var warrant_start: int = source.find("func _draw_warrant()")
	var warrant_end: int = source.find("func _draw_outcome()")
	var warrant_source: String = source.substr(warrant_start, warrant_end - warrant_start)
	_check(
		warrant_start >= 0 and warrant_end > warrant_start
			and not warrant_source.contains("\"---\"")
			and not warrant_source.contains("\">\"")
			and not warrant_source.contains("_frame_rect")
			and not warrant_source.contains("_opaque_panel")
			and not warrant_source.contains("_draw_city_header"),
		"F26: tela do mandado sem '---', sem '>', sem moldura cinza e sem caixa de mensagem"
	)


func _test_app_paths() -> void:
	_section("app_paths")

	var root: String = OS.get_user_data_dir().path_join("app_paths_tests")
	if DirAccess.dir_exists_absolute(root):
		_remove_dir_recursive(root)
	DirAccess.make_dir_recursive_absolute(root)
	var exe_dir: String = root.path_join("release")
	DirAccess.make_dir_recursive_absolute(exe_dir)

	_check(
		AppPathsScript.external_pack_path(exe_dir, "1986")
			== exe_dir.path_join("data").path_join("1986"),
		"external pack path is <exe>/data/<version>"
	)
	_check(
		AppPathsScript.external_pack_path("", "1986").is_empty(),
		"external pack path is empty without an executable folder"
	)
	_check(
		AppPathsScript.dev_pack_path("1986") == "res://assets/generated",
		"1986 development pack is res://assets/generated"
	)
	_check(
		AppPathsScript.dev_pack_path("1990") == "res://assets/generated-1990",
		"1990 development pack is res://assets/generated-1990"
	)
	_check(
		AppPathsScript.dev_pack_path("1992") == "res://assets/generated-1992",
		"1992 development pack is res://assets/generated-1992"
	)
	_check(
		AppPathsScript.dev_pack_path("1999").is_empty(),
		"unknown versions have no bundled pack path"
	)

	_check(
		not AppPathsScript.pack_exists_for(exe_dir, "1992", false),
		"missing external manifest with no bundled pack is not a pack"
	)
	_check(
		AppPathsScript.pack_exists_for(exe_dir, "1986", false)
			== FileAccess.file_exists("res://assets/generated/manifest.json"),
		"missing external data falls back to the bundled pack existence"
	)
	_check(
		AppPathsScript.pack_path_for(exe_dir, "1986", false) == "res://assets/generated",
		"without external data the dev fallback is used"
	)

	var external_1986: String = exe_dir.path_join("data").path_join("1986")
	_write_manifest(external_1986)
	_check(
		AppPathsScript.pack_exists_for(exe_dir, "1986", false),
		"external manifest is detected"
	)
	_check(
		AppPathsScript.pack_path_for(exe_dir, "1986", false) == external_1986,
		"external data wins over the dev fallback"
	)

	var partial_1992: String = exe_dir.path_join("data").path_join("1992")
	DirAccess.make_dir_recursive_absolute(partial_1992)
	_check(
		not AppPathsScript.pack_exists_for(exe_dir, "1992", false),
		"directory without manifest.json is not a pack"
	)
	_check(
		AppPathsScript.pack_path_for(exe_dir, "1992", false)
			== "res://assets/generated-1992",
		"directory without manifest.json falls back to the dev pack"
	)

	var external_1992: String = partial_1992
	_write_manifest(external_1992)
	_check(
		AppPathsScript.pack_path_for(exe_dir, "1992", false) == external_1992,
		"1992 also resolves external data when present"
	)

	_check(
		AppPathsScript.pack_path_for(exe_dir, "1986", true) == "res://assets/generated",
		"editor/web builds always use the bundled 1986 pack"
	)
	_check(
		AppPathsScript.pack_exists_for(exe_dir, "1986", true)
			== FileAccess.file_exists("res://assets/generated/manifest.json"),
		"editor/web pack existence follows the bundled path"
	)
	_check(
		AppPathsScript.pack_path("1986")
			== AppPathsScript.pack_path_for(
				AppPathsScript.executable_directory(),
				"1986",
				AppPathsScript.is_bundled_environment()
			),
		"high-level 1986 resolution delegates to the pure function"
	)
	_check(
		AppPathsScript.pack_exists("1986")
			== AppPathsScript.pack_exists_for(
				AppPathsScript.executable_directory(),
				"1986",
				AppPathsScript.is_bundled_environment()
			),
		"high-level 1986 existence delegates to the pure function"
	)

	_remove_dir_recursive(root)


func _test_app_controller_hotkeys() -> void:
	_section("app_controller")

	_check(
		AppControllerScript.action_for_key(KEY_F11, false, false, false)
			== AppControllerScript.ACTION_TOGGLE_FULLSCREEN,
		"F11 toggles fullscreen"
	)
	_check(
		AppControllerScript.action_for_key(KEY_ENTER, false, true, false)
			== AppControllerScript.ACTION_TOGGLE_FULLSCREEN,
		"Alt+Enter toggles fullscreen"
	)
	_check(
		AppControllerScript.action_for_key(KEY_KP_ENTER, false, true, false)
			== AppControllerScript.ACTION_TOGGLE_FULLSCREEN,
		"Alt+keypad Enter toggles fullscreen"
	)
	_check(
		AppControllerScript.action_for_key(KEY_Q, true, false, false)
			== AppControllerScript.ACTION_QUIT,
		"Ctrl+Q quits"
	)
	_check(
		AppControllerScript.action_for_key(KEY_Q, false, false, false)
			== AppControllerScript.ACTION_NONE,
		"plain Q is not a global hotkey"
	)
	_check(
		AppControllerScript.action_for_key(KEY_F10, false, false, false)
			== AppControllerScript.ACTION_BACK_TO_MENU,
		"F10 returns to the boot menu"
	)
	_check(
		AppControllerScript.action_for_key(KEY_ESCAPE, false, false, true)
			== AppControllerScript.ACTION_MENU_BACK,
		"Esc exits from the boot menu"
	)
	_check(
		AppControllerScript.action_for_key(KEY_ESCAPE, false, false, false)
			== AppControllerScript.ACTION_NONE,
		"Esc keeps the game's own behavior outside the menu"
	)
	_check(
		AppControllerScript.action_for_key(KEY_F11, true, true, true)
			== AppControllerScript.ACTION_TOGGLE_FULLSCREEN,
		"F11 wins even with modifiers held"
	)

	var event: InputEventKey = InputEventKey.new()
	event.pressed = false
	event.keycode = KEY_F11
	_check(
		AppControllerScript.action_for_event(event, false) == AppControllerScript.ACTION_NONE,
		"release never fires a hotkey"
	)
	event.pressed = true
	event.echo = true
	_check(
		AppControllerScript.action_for_event(event, false) == AppControllerScript.ACTION_NONE,
		"key echo never fires a hotkey"
	)
	event.echo = false
	_check(
		AppControllerScript.action_for_event(event, false)
			== AppControllerScript.ACTION_TOGGLE_FULLSCREEN,
		"pressed F11 event fires"
	)
	event.keycode = KEY_NONE
	event.physical_keycode = KEY_F10
	_check(
		AppControllerScript.action_for_event(event, false)
			== AppControllerScript.ACTION_BACK_TO_MENU,
		"physical keycode is used when keycode is empty"
	)
	event.physical_keycode = KEY_ESCAPE
	_check(
		AppControllerScript.action_for_event(event, true)
			== AppControllerScript.ACTION_MENU_BACK,
		"physical Esc is mapped in the menu"
	)


func _test_boot_menu() -> void:
	_section("boot_menu")

	var menu: Control = BootMenuScript.new()
	menu.call("set_pack_availability", {"1986": true, "1990": true, "1992": true})
	_check(int(menu.call("entry_count")) == 3, "menu lists three versions")
	_check(str(menu.call("selected_version")) == "1986", "1986 starts selected")
	_check(bool(menu.call("entry_enabled", 0)), "1986 is enabled by its pack")
	_check(bool(menu.call("entry_enabled", 1)), "1990 is enabled by its pack")
	_check(not bool(menu.call("entry_enabled", 2)), "1992 is always disabled")
	_check(
		str(menu.call("entry_version", 0)) == "1986"
			and str(menu.call("entry_version", 1)) == "1990"
			and str(menu.call("entry_version", 2)) == "1992",
		"menu versions are 1986, 1990 and 1992"
	)

	menu.call("move_selection", 1)
	_check(str(menu.call("selected_version")) == "1990", "down moves to 1990")
	menu.call("move_selection", 1)
	_check(
		str(menu.call("selected_version")) == "1986",
		"down skips disabled 1992 and wraps to 1986"
	)
	menu.call("move_selection", -1)
	_check(str(menu.call("selected_version")) == "1990", "up wraps back to 1990")

	_check(
		str(menu.call("choose_index", 0)) == "res://src/app/main.tscn",
		"option 1 loads the 1986 scene"
	)
	_check(
		str(menu.call("choose_index", 1)) == "res://src/app/main_1990.tscn",
		"option 2 loads the 1990 scene"
	)
	_check(
		str(menu.call("choose_index", 2)).is_empty(),
		"option 3 cannot start the disabled 1992"
	)

	menu.call("choose_index", 0)
	var down: InputEventKey = InputEventKey.new()
	down.pressed = true
	down.keycode = KEY_DOWN
	_check(bool(menu.call("handle_key_event", down)), "Down is consumed by the menu")
	_check(str(menu.call("selected_version")) == "1990", "Down key selects 1990")

	var s_key: InputEventKey = InputEventKey.new()
	s_key.pressed = true
	s_key.keycode = KEY_S
	_check(bool(menu.call("handle_key_event", s_key)), "S is consumed by the menu")
	_check(str(menu.call("selected_version")) == "1986", "S wraps to 1986")

	var up: InputEventKey = InputEventKey.new()
	up.pressed = true
	up.keycode = KEY_UP
	_check(bool(menu.call("handle_key_event", up)), "Up is consumed by the menu")
	_check(str(menu.call("selected_version")) == "1990", "Up key selects 1990")

	var w_key: InputEventKey = InputEventKey.new()
	w_key.pressed = true
	w_key.keycode = KEY_W
	_check(bool(menu.call("handle_key_event", w_key)), "W is consumed by the menu")
	_check(str(menu.call("selected_version")) == "1986", "W wraps to 1986")

	var echo: InputEventKey = InputEventKey.new()
	echo.pressed = true
	echo.echo = true
	echo.keycode = KEY_DOWN
	_check(not bool(menu.call("handle_key_event", echo)), "echo is ignored by the menu")

	var release: InputEventKey = InputEventKey.new()
	release.pressed = false
	release.keycode = KEY_DOWN
	_check(not bool(menu.call("handle_key_event", release)), "release is ignored by the menu")

	var ctrl_shortcut: InputEventKey = InputEventKey.new()
	ctrl_shortcut.pressed = true
	ctrl_shortcut.ctrl_pressed = true
	ctrl_shortcut.keycode = KEY_S
	_check(
		not bool(menu.call("handle_key_event", ctrl_shortcut)),
		"Ctrl shortcuts do not become menu navigation"
	)

	menu.call("set_pack_availability", {"1986": false, "1990": false, "1992": false})
	_check(not bool(menu.call("has_any_pack")), "no pack means no available version")
	_check(str(menu.call("selected_version")) == "1986", "1986 stays the default row")
	_check(str(menu.call("confirm")).is_empty(), "confirm does nothing without packs")
	_check(str(menu.call("choose_index", 0)).is_empty(), "disabled 1986 cannot start")
	_check(str(menu.call("choose_index", 1)).is_empty(), "disabled 1990 cannot start")

	menu.call("set_pack_availability", {"1986": false, "1990": true, "1992": false})
	_check(
		str(menu.call("selected_version")) == "1990",
		"selection jumps to the only enabled version"
	)
	_check(
		str(menu.call("confirm")) == "res://src/app/main_1990.tscn",
		"confirm returns the enabled version's scene"
	)

	_check(DosFontScript.measure_text("") == 0, "DOS font measures empty text as zero")
	_check(DosFontScript.measure_text("A") == 5, "DOS font A is five pixels wide")
	_check(DosFontScript.measure_text("AB") == 11, "DOS font adds the one-pixel gap")
	_check(DosFontScript.cells_for("A").size() == 7, "DOS font A has seven rows")
	_check(DosFontScript.cells_for("?").size() == 7, "DOS font has the question mark")
	_check(DosFontScript.cells_for("~").size() == 7, "unknown DOS font glyph is blank")

	var instructions: PackedStringArray = menu.call("hotkey_instructions")
	var joined: String = "\n".join(instructions)
	_check(instructions.size() == 2, "menu exposes two hotkey instruction lines")
	_check(joined.contains("F11"), "menu instructions mention F11")
	_check(joined.contains("ALT+ENTER"), "menu instructions mention Alt+Enter")
	_check(joined.contains("CTRL+Q"), "menu instructions mention Ctrl+Q")
	_check(joined.contains("F10"), "menu instructions mention F10")
	_check(joined.contains("ESC"), "menu instructions mention Esc")
	_check(joined.contains("ENTER ESCOLHER"), "menu instructions mention Enter to choose")
	_check(joined.contains("1 2 3"), "menu instructions highlight the 1/2/3 shortcuts")

	menu.call("set_pack_availability", {"1986": false, "1990": false, "1992": false})
	var no_pack_instructions: PackedStringArray = menu.call("hotkey_instructions")
	_check(
		no_pack_instructions.size() == 2 and no_pack_instructions[0].contains("F11"),
		"hotkey instructions stay visible without any pack"
	)

	menu.free()


func _test_boot_scene() -> void:
	_section("boot_scene")

	var main_scene_setting: String = str(
		ProjectSettings.get_setting("application/run/main_scene", "")
	)
	_check(
		main_scene_setting == "res://src/app/boot_menu.tscn",
		"project main scene is the boot menu"
	)
	_check(
		ResourceLoader.exists(main_scene_setting),
		"boot menu main scene resource exists"
	)

	var boot: Node = BOOT_MENU_SCENE.instantiate()
	_check(boot != null, "boot menu scene instantiates")
	if boot == null:
		return
	boot.call("set_pack_availability", {"1986": true, "1990": true, "1992": false})
	root.add_child(boot)
	_check(boot.is_in_group(&"boot_menu"), "boot menu joins the boot_menu group")
	_check(str(boot.call("selected_version")) == "1986", "boot scene starts on 1986")
	_check(boot.get_viewport() != null, "boot menu attaches to the viewport")
	root.remove_child(boot)
	boot.free()

	var main_1990: Node = MAIN_1990_SCENE.instantiate()
	_check(main_1990 != null, "1990 scene instantiates")
	if main_1990 == null:
		return
	root.add_child(main_1990)
	var viewport: SubViewport = main_1990.get_node_or_null("GameViewport") as SubViewport
	_check(viewport != null, "1990 scene keeps its SubViewport")
	if viewport != null:
		_check(viewport.size == Vector2i(320, 200), "1990 SubViewport stays 320x200")
	root.remove_child(main_1990)
	main_1990.free()


## Global hotkeys are advertised only in the boot menu; the running game must
## not carry a permanent HUD or overlay with that information.
func _test_no_gameplay_hud() -> void:
	_section("gameplay_hud")

	var main: Node = MAIN_SCENE.instantiate()
	_check(main != null, "1986 scene instantiates for the HUD check")
	if main == null:
		return
	root.add_child(main)
	_check(
		root.get_tree().get_nodes_in_group("hotkey_hud").is_empty(),
		"1986 gameplay has no hotkey HUD group"
	)
	_check(_find_hud_node(main).is_empty(), "1986 gameplay has no HUD node")
	root.remove_child(main)
	main.free()

	var main_1990: Node = MAIN_1990_SCENE.instantiate()
	_check(main_1990 != null, "1990 scene instantiates for the HUD check")
	if main_1990 == null:
		return
	root.add_child(main_1990)
	_check(
		root.get_tree().get_nodes_in_group("hotkey_hud").is_empty(),
		"1990 gameplay has no hotkey HUD group"
	)
	_check(_find_hud_node(main_1990).is_empty(), "1990 gameplay has no HUD node")
	root.remove_child(main_1990)
	main_1990.free()


func _find_hud_node(node: Node) -> String:
	var lowered: String = str(node.name).to_lower()
	if lowered.contains("hotkey") or lowered.begins_with("hud") or lowered.contains("_hud"):
		return str(node.name)
	for child: Node in node.get_children():
		var found: String = _find_hud_node(child)
		if not found.is_empty():
			return found
	return ""


func _write_manifest(pack_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(pack_dir)
	var file: FileAccess = FileAccess.open(
		pack_dir.path_join("manifest.json"), FileAccess.WRITE
	)
	if file == null:
		return
	file.store_string("{}")
	file.close()


func _remove_dir_recursive(path: String) -> void:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		var full: String = path.path_join(entry)
		if dir.current_is_dir():
			_remove_dir_recursive(full)
		else:
			DirAccess.remove_absolute(full)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
