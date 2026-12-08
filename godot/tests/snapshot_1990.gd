extends SceneTree

## Renderiza o shell 1990 em um PNG de 320x200.
##
## Uso (precisa de servidor X; rode com `xvfb-run -a`):
##   xvfb-run -a godot --path godot --script res://tests/snapshot_1990.gd \
##     -- --out /caminho/absoluto/ui1990.png \
##     --state splash|intro_thief|intro_cops|intro_poster|title|sign_on|yesno|assignment|city|see|query|witness|suspect|witness_capture|travel|warrant|warrant_result|acme|roster|hall|dossiers|dossier_card|outcome|outcome_prompt|outcome_timeout|outcome_carmen|outcome_promotion|about|about_credits|new_case|options|options_sound_off|options_joystick|resume_prompt|resume_yes|resume_no|resume_none|resume_error

const MAIN_SCENE: PackedScene = preload("res://src/app/main_1990.tscn")
const EngineScript = preload("res://src/core/case_engine.gd")
const ResourcePack1990Script = preload("res://src/assets/resource_pack_1990.gd")


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var out_path: String = ""
	var state: String = "city"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(args.size()):
		if args[index] == "--out" and index + 1 < args.size():
			out_path = args[index + 1]
		elif args[index] == "--state" and index + 1 < args.size():
			state = args[index + 1]
	if out_path.is_empty():
		printerr("erro: --out <arquivo.png> é obrigatório")
		quit(1)
		return

	# Snapshots não podem depender de saves reais do usuário: usa um root
	# isolado e apaga o perfil 1990 antes de montar a cena.
	ProjectSettings.set_setting("carmen/saves/root", "user://snapshot_1990_saves")
	for file_name: String in ["carmen-1990-detectiv.json", "carmen-1990-hallfame.json"]:
		var save_path: String = "user://snapshot_1990_saves".path_join(file_name)
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(save_path)

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		printerr("erro: não foi possível instanciar a cena 1990")
		quit(1)
		return
	root.add_child(main)
	await process_frame
	await process_frame

	var viewport: SubViewport = main.get_node_or_null("GameViewport") as SubViewport
	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	if viewport == null or game_screen == null:
		printerr("erro: GameViewport/GameScreen ausentes")
		quit(1)
		return

	# O `main_1990` começa no splash; os snapshots de tela pulam a intro para
	# preservar o contrato antigo (título → sign-on → …). Os estados de intro
	# avançam até a fase pedida e congelam o `_process` para a pose ser exata.
	if state == "splash":
		game_screen.set_process(false)
	elif state == "intro_thief" or state == "intro_cops" or state == "intro_poster":
		# Fachada fixa para o snapshot não depender do segundo do relógio.
		game_screen.call("start_intro", 0)
		var intro_seconds: float = 12.8 + 0.4 + 0.6
		if state == "intro_cops":
			intro_seconds = 12.8 + 0.4 + 5.6 + 5.6 + 0.6
		elif state == "intro_poster":
			intro_seconds = 12.8 + 0.4 + 5.6 + 5.6 + 4.8 + 0.8 + 0.6
		game_screen.call("advance_intro", intro_seconds)
		game_screen.set_process(false)
	else:
		game_screen.call("skip_intro")

	if state.begins_with("resume_"):
		_prepare_resume(game_screen, state)

	var city_states: Array[String] = [
		"city", "see", "query", "witness", "suspect", "witness_capture",
		"travel", "warrant", "warrant_result", "acme", "roster", "hall",
		"dossiers", "dossier_card", "outcome", "outcome_prompt",
		"outcome_timeout", "outcome_carmen", "outcome_promotion", "about",
		"about_credits", "new_case", "options", "options_sound_off",
		"options_joystick"
	]
	if state == "sign_on" or state == "yesno" or state == "assignment" or city_states.has(state):
		_press(game_screen, KEY_ENTER)
		for character: int in [KEY_T, KEY_E, KEY_S, KEY_T]:
			_press(game_screen, character)
	if state == "yesno" or state == "assignment" or city_states.has(state):
		# Submete o nome desconhecido e abre "Are you new here?".
		_press(game_screen, KEY_ENTER)
	if state == "assignment" or city_states.has(state):
		# Return escolhe Yes e entra na atribuição.
		_press(game_screen, KEY_ENTER)
	if state == "assignment":
		# Página "suspeito + atribuição" (a segunda das três páginas).
		_press(game_screen, KEY_SPACE)
		_press(game_screen, KEY_SPACE)
	if city_states.has(state):
		# Identificação + três páginas de atribuição até a cidade.
		for _page: int in range(4):
			_press(game_screen, KEY_SPACE)
	if state == "see":
		# Foco em SEE (o padrão é ?) e abre a lista de conexões.
		_press(game_screen, KEY_LEFT)
		_press(game_screen, KEY_LEFT)
		_press(game_screen, KEY_ENTER)
	if state == "query":
		# Foco em ? e abre o popup de 3 locais.
		_press(game_screen, KEY_ENTER)
	if state == "travel":
		# Item 21: foco em DEPART (SEE, DEPART) abre a viagem com a lista e o
		# mapa 1003; o primeiro destino fica focado, como na captura.
		_press(game_screen, KEY_LEFT)
		_press(game_screen, KEY_LEFT)
		_press(game_screen, KEY_RIGHT)
		_press(game_screen, KEY_ENTER)
	if state == "warrant" or state == "warrant_result":
		# Item 21: foco em CRIME abre o computador; dois Downs vão a HAIR e
		# Return grava "brown" (mesmo estado de probe14/10_warrant).
		_press(game_screen, KEY_RIGHT)
		_press(game_screen, KEY_ENTER)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "warrant_result":
		# COMPUTE com HAIR = brown: imprime o resultado no papel (não há
		# captura do original; a posição no papel é a lacuna do item 21).
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "witness" or state == "suspect":
		# Abre o popup e investiga o primeiro local.
		_press(game_screen, KEY_ENTER)
		if state == "suspect":
			# Snapshot de prova: força a cidade do suspeito e a base no rodapé
			# do painel. O caminho real (viagem até a cidade do suspeito) é o
			# item 21; o desenho do corpo 1400 é o que este item entrega.
			var flow: Object = game_screen.call("get_flow")
			var engine: Object = flow.get("engine")
			engine.set("moves_used", engine.get("move_budget"))
			engine.set("city_index", engine.get("suspect_city_index"))
			engine.set("previous_suspect_city_index", -1)
			engine.set("hideout_location", 0)
			var stem: String = str(engine.call("get_city_stem"))
			flow.set("city_stem", stem)
			flow.set("city_name", str(engine.call("get_city_name")))
			game_screen.call("_load_city", int(stem))
		_press(game_screen, KEY_ENTER)
	if state == "witness_capture":
		# Reproduz a captura CARMEN09: San Marino, testemunha de Airport, destino
		# Reykjavik, papel Baggage clerk (3.º) e atributo "driver along".
		# A composição vem do mesmo `compose_speech_1990` do motor.
		var flow: Object = game_screen.call("get_flow")
		var engine: Object = flow.get("engine")
		engine.set("city_index", _city_index(engine, "126"))
		engine.set("previous_suspect_city_index", _city_index(engine, "126"))
		engine.set("suspect_city_index", _city_index(engine, "123"))
		engine.set("suspect_index", 1)
		engine.get("clock").call("advance_minutes", 120)
		flow.set("city_stem", "126")
		flow.set("city_name", "San Marino")
		game_screen.call("_load_city", 126)
		var speech: String = EngineScript.compose_speech_1990(
			"A reliable source told me",
			"left in a plane with a red and blue flag on its wing",
			"@0 had @2 driver along"
		)
		engine.set("clues", [{
			"index": 0,
			"category": 6,
			"location": "Airport",
			"text": "Baggage clerk:\r" + speech,
			"role_index": 2,
		}])
		flow.set("map_index", 0)
		game_screen.set("_city_panel", "witness")
		game_screen.set("_map_result_kind", "suspicious")
	if state == "acme":
		# Menu Acme aberto sem item destacado (probe14/01_acme).
		_press_alt(game_screen, KEY_A)
	if state == "about" or state == "about_credits":
		# Game > About Carmen... (probe27/02_about_00): página de Design; o
		# estado `about_credits` mostra a página de Programming.
		_press_alt(game_screen, KEY_G)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
		if state == "about_credits":
			game_screen.call("set_about_page", 1)
	if state == "new_case":
		# Game > New: a pergunta do próximo caso no papel (probe29).
		_press_alt(game_screen, KEY_G)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "roster":
		# Roster modal com 10 linhas para mostrar a lista e a scrollbar. Os
		# nomes são do próprio teste; a captura tem os nomes do ACME.DAT local.
		var flow_roster: Object = game_screen.call("get_flow")
		var entries: Array = []
		for index: int in range(10):
			entries.append({"name": "ROOKIE %d" % (index + 1), "solved": index})
		flow_roster.set("roster", entries)
		_press_alt(game_screen, KEY_A)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "hall":
		# Mesmos quatro nomes da captura probe16/04_hall.png, em ordem por
		# coluna; a fonte small converte as minúsculas em maiúsculas.
		var flow_hall: Object = game_screen.call("get_flow")
		flow_hall.set("hall_of_fame", [
			{"name": "Ben", "solved": 0},
			{"name": "zygy", "solved": 1},
			{"name": "Hana", "solved": 2},
			{"name": "Hannah", "solved": 3},
		])
		_press_alt(game_screen, KEY_A)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "dossiers":
		# Dropdown como em `probe14/06_menu_d` (nenhum item destacado).
		_press_alt(game_screen, KEY_D)
	if state == "options" or state == "options_sound_off" or state == "options_joystick":
		# Item 14: Options aberto sem foco (probe35/01_title_options), com o
		# check do Sound; `options_sound_off` alterna e reabre sem o check, e
		# `options_joystick` seleciona Joystick para a caixa de mensagem.
		_press_alt(game_screen, KEY_O)
		if state == "options_sound_off":
			_press(game_screen, KEY_DOWN)
			_press(game_screen, KEY_ENTER)
			_press_alt(game_screen, KEY_O)
		elif state == "options_joystick":
			_press(game_screen, KEY_DOWN)
			_press(game_screen, KEY_DOWN)
			_press(game_screen, KEY_ENTER)
	if state == "dossier_card":
		# Primeiro vilão do pack 1990 (Carmen, retrato 1301). O caso/cidade do
		# snapshot é sintético, mas o registro do card vem de
		# `dossier_strings.json` (extração do EXE), não de dados inventados.
		_press_alt(game_screen, KEY_D)
		_press(game_screen, KEY_DOWN)
		_press(game_screen, KEY_ENTER)
	if state == "outcome" or state == "outcome_prompt" or state == "outcome_timeout" or state == "outcome_carmen" or state == "outcome_promotion":
		# Força o desfecho no motor (o teste da fatia percorre o caminho real de
		# perseguição). O timeout e Carmen usam o mesmo `_sync_outcome` público
		# do fluxo; a promoção é o sucesso com `promoted`.
		var flow_outcome: Object = game_screen.call("get_flow")
		var engine_outcome: Object = flow_outcome.get("engine")
		engine_outcome.set("city_index", engine_outcome.get("suspect_city_index"))
		engine_outcome.set("previous_suspect_city_index", -1)
		engine_outcome.set("hideout_location", 1)
		var outcome_stem: String = str(engine_outcome.call("get_city_stem"))
		flow_outcome.set("city_stem", outcome_stem)
		flow_outcome.set("city_name", str(engine_outcome.call("get_city_name")))
		game_screen.call("_load_city", int(outcome_stem))
		if state == "outcome_timeout":
			engine_outcome.set("outcome", EngineScript.Outcome.TIMEOUT)
			engine_outcome.set("finished", true)
			flow_outcome.call("_sync_outcome")
		else:
			if state == "outcome_carmen":
				engine_outcome.set("suspect_index", 0)
				engine_outcome.set("warrant_suspect_index", 0)
			elif state == "outcome_promotion":
				engine_outcome.set("warrant_suspect_index",
					engine_outcome.get("suspect_index"))
				engine_outcome.set("promoted", true)
				engine_outcome.set(
					"rank_level_after",
					int(engine_outcome.get("rank_level_before")) + 1
				)
			else:
				engine_outcome.set("warrant_suspect_index",
					engine_outcome.get("suspect_index"))
			flow_outcome.call("city_menu_activate", 2)
			flow_outcome.set("map_index", 0)
			flow_outcome.call("map_confirm")
		game_screen.call("advance_outcome_print", 1000000.0)
	await process_frame
	await process_frame

	var image: Image = viewport.get_texture().get_image()
	if image == null:
		printerr("erro: textura do viewport vazia")
		quit(1)
		return
	var error: Error = image.save_png(out_path)
	if error != OK:
		printerr("erro ao salvar %s: %s" % [out_path, error_string(error)])
		quit(1)
		return
	print("snapshot 1990: %s" % out_path)
	quit(0)


## Item 20: monta um save 1990 determinístico com o detetive TEST, reinicia o
## shell carregando o perfil e para no estado pedido da retomada. O caso salvo
## é o mesmo caso determinístico do shell (SESSION_SEED).
func _prepare_resume(game_screen: Control, state: String) -> void:
	var pack: ResourcePack1990Script = ResourcePack1990Script.new()
	if not pack.load_pack(ResourcePack1990Script.DEFAULT_PACK_PATH):
		printerr("erro: pack 1990 ausente para o snapshot de retomada")
		return
	# Cria o caso no mesmo caminho do snapshot `city`: title -> sign-on TEST ->
	# Are you new here? Yes -> quatro páginas -> cidade.
	_press(game_screen, KEY_ENTER)
	for character: int in [KEY_T, KEY_E, KEY_S, KEY_T]:
		_press(game_screen, character)
	_press(game_screen, KEY_ENTER)
	_press(game_screen, KEY_ENTER)
	for _page: int in range(4):
		_press(game_screen, KEY_SPACE)
	var flow: Object = game_screen.call("get_flow")
	flow.call("save_current_case")
	if state == "resume_none":
		var store_none: Object = game_screen.call("get_saves")
		store_none.call(
			"save_profile",
			flow.get("roster"),
			flow.get("hall_of_fame"),
			null
		)
	# Reinicia carregando o perfil/caso recém-gravado.
	game_screen.call("setup", pack, true)
	_press(game_screen, KEY_ENTER)
	for character2: int in [KEY_T, KEY_E, KEY_S, KEY_T]:
		_press(game_screen, character2)
	_press(game_screen, KEY_ENTER)
	if state == "resume_no":
		_press(game_screen, KEY_N)
	elif state == "resume_yes":
		_press(game_screen, KEY_ENTER)
	elif state == "resume_error":
		# O save some depois da pergunta: Yes falha e imprime o "Sorry...".
		var store_bad: Object = game_screen.call("get_saves")
		DirAccess.remove_absolute(str(store_bad.call("detective_path")))
		_press(game_screen, KEY_ENTER)


func _press(game_screen: Control, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.pressed = true
	game_screen.call("handle_key", event)


func _press_alt(game_screen: Control, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.alt_pressed = true
	event.pressed = true
	game_screen.call("handle_key", event)


func _city_index(engine: Object, stem: String) -> int:
	var cities: Array = engine.get("cities") as Array
	for index: int in range(cities.size()):
		if typeof(cities[index]) == TYPE_DICTIONARY:
			if str((cities[index] as Dictionary).get("stem", "")) == stem:
				return index
	return -1
