extends SceneTree

## Renderiza o fluxo F5 até a cidade e grava o SubViewport real em PNG.
##
## Uso (com servidor X, por exemplo `xvfb-run -a`):
##   godot --path godot --script res://tests/render_snapshot.gd \
##     -- --seed 1986 --out /caminho/absoluto/f5_city_seed1986.png \
##     [--state title|sign_on|assignment|assignment_flash|city|
##      city_connections|map_message|warrant_message|travel|
##      investigate_blank|warrant_blank|warrant_result|outcome|outcome_chase|
##      outcome_jail|epilogue_text|epilogue_promotion|next_case|roster|
##      hall_empty|hall_names|roster_current|roster_two_digits|
##      roster_long_name|signon_roster_full|signon_hall_name|
##      ctrl_d_menu|ctrl_d_menu_move|ctrl_d_menu_after_delete|ctrl_d_menu_empty]
##
## Não usa `--headless`: o renderer dummy não preenche a textura do viewport.

const MAIN_SCENE: PackedScene = preload("res://src/app/main.tscn")
const FlowScript = preload("res://src/core/game_flow.gd")


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var seed_value: int = 1986
	var out_path: String = ""
	var state_name: String = "city"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for index: int in range(args.size()):
		if args[index] == "--seed" and index + 1 < args.size():
			seed_value = int(args[index + 1])
		elif args[index] == "--out" and index + 1 < args.size():
			out_path = args[index + 1]
		elif args[index] == "--state" and index + 1 < args.size():
			state_name = args[index + 1]
	if out_path.is_empty():
		printerr("erro: --out <arquivo.png> é obrigatório")
		quit(1)
		return

	# O fluxo real autosalva o caso ao iniciar/trocar de tela; snapshots nunca
	# podem tocar nos saves do jogador. O diretório isolado é limpo a cada
	# captura para que o perfil persistido de uma execução anterior (roster,
	# casos resolvidos) não mude o caso sorteado nem o desfecho.
	ProjectSettings.set_setting("carmen/saves/root", "user://snapshot_saves")
	_clear_dir(ProjectSettings.globalize_path("user://snapshot_saves"))

	var main: Node = MAIN_SCENE.instantiate()
	if main == null:
		printerr("erro: não foi possível instanciar a cena principal")
		quit(1)
		return
	root.add_child(main)
	if not bool(main.call("start_game", seed_value)):
		printerr("erro: pacote sem dados de programa; nada para renderizar")
		quit(1)
		return

	var game_screen: Control = main.get_node_or_null("GameViewport/GameScreen") as Control
	var viewport: SubViewport = main.get_node_or_null("GameViewport") as SubViewport
	if game_screen == null or viewport == null:
		printerr("erro: GameScreen/GameViewport ausentes")
		quit(1)
		return
	var flow: RefCounted = game_screen.get("flow") as RefCounted
	if flow == null:
		printerr("erro: fluxo ausente")
		quit(1)
		return
	if state_name == "sign_on":
		flow.call("advance_to_sign_on")
	elif state_name == "assignment":
		flow.call("advance_to_sign_on")
		flow.call("type_character", "D")
		flow.call("submit_name")
	elif state_name == "assignment_flash":
		# Página do FLASH: após identificar o detetive, um avanço no fluxo mostra
		# "*** FLASH ***" e o tesouro juntos (mesma tela de assignment).
		flow.call("advance_to_sign_on")
		flow.call("type_character", "D")
		flow.call("submit_name")
		flow.call("advance")
	elif state_name == "city":
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
	elif state_name == "city_connections":
		# F16: menu da cidade com o painel de conexões aberto.
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 0)
	elif state_name == "map_message":
		# F16: Investigate com a caixa de mensagem opaca preenchida.
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 2)
		flow.call("map_confirm")
		if str(flow.get("map_message")) == "":
			printerr("erro: seed %d não gerou mensagem de Investigate" % seed_value)
			quit(1)
			return
	elif state_name == "warrant_message":
		# F16: Interpol com a caixa de mensagem opaca preenchida.
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 3)
		flow.call("warrant_compute")
		if str(flow.get("warrant_message")) == "":
			printerr("erro: seed %d não gerou mensagem do Interpol" % seed_value)
			quit(1)
			return
	elif state_name == "hall_empty" or state_name == "hall_names":
		# F7 (§9.11): Hall da Fama aberto por Ctrl-F no menu principal (captura
		# hall_empty/hall_names). hall_names usa a fixture da captura em memória
		# (nomes na ordem do arquivo); o HALLFAME.DAT do jogo não é tocado.
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		if state_name == "hall_names":
			flow.set("hall_of_fame", _hall_fixture())
		if not bool(flow.call("open_hall_of_fame")):
			printerr("erro: Hall da Fama não abriu no menu da cidade")
			quit(1)
			return
	elif state_name in ["roster_current", "roster_two_digits", "roster_long_name"]:
		# F30b (§9.11): página do roster aberta por Ctrl-L no menu principal da
		# cidade. Mesmo caminho do jogador (`open_roster`), com a fixture de cada
		# captura só em memória; o DETECTIV.DAT do jogo não é tocado.
		if not bool(game_screen.call("advance_to_city", "test")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.set("roster", _roster_city_fixture(state_name))
		if not bool(flow.call("open_roster")):
			printerr("erro: roster não abriu no menu da cidade")
			quit(1)
			return
	elif state_name in ["ctrl_d_menu", "ctrl_d_menu_move", "ctrl_d_menu_after_delete", "ctrl_d_menu_empty"]:
		# F9 (§9.11): menu CTRL-D aberto pelo caminho do jogador (Ctrl-D). A
		# fixture é só em memória; o DETECTIV.DAT do jogo não é tocado. O menu
		# vazio é aberto com o roster já sem registros (captura ctrl_d_menu_empty).
		if not bool(game_screen.call("advance_to_city", "test")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		if state_name == "ctrl_d_menu_empty":
			flow.set("roster", [])
		else:
			flow.set("roster", _roster_city_fixture("roster_current"))
		_send_ctrl_key(main, KEY_D)
		if state_name == "ctrl_d_menu_move":
			_send_key(main, KEY_DOWN)
		elif state_name == "ctrl_d_menu_after_delete":
			_send_key(main, KEY_ENTER)
		# Confere que o painel/menu ficou aberto e, no apagar, que a barra saiu.
		if not bool(flow.get("roster_delete_open")):
			printerr("erro: menu CTRL-D fechou antes do snapshot")
			quit(1)
			return
		if state_name == "ctrl_d_menu_after_delete" and not bool(flow.get("roster_delete_bar_hidden")):
			printerr("erro: a barra voltou depois de apagar")
			quit(1)
			return
	elif state_name in ["signon_roster_full", "signon_hall_name"]:
		# F33 (§9.11): recusas do sign-on. A fixture entra só na memória do
		# fluxo (DETECTIV/HALLFAME do jogo não são tocados): 13 registros no
		# roster ou "test" na Hall. O nome digitado é o das capturas.
		flow.call("advance_to_sign_on")
		var typed_name: String = "newcomer"
		if state_name == "signon_roster_full":
			flow.set("roster", _roster_city_fixture(state_name))
		else:
			typed_name = "TEST"
			flow.set("hall_of_fame", _hall_signon_fixture())
		for index: int in range(typed_name.length()):
			flow.call("type_character", typed_name.substr(index, 1))
		if bool(flow.call("submit_name")):
			printerr("erro: sign-on aceitou a recusa (%s)" % state_name)
			quit(1)
			return
	elif state_name == "travel":
		# F18: menu de partida (tela 22_* do original).
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 1)
	elif state_name == "investigate_blank":
		# F18: Investigate sem mensagem (tela 24_* só existe com resultado).
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 2)
	elif state_name == "warrant_blank":
		# F18: Interpol virgem (tela 12 do original).
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		flow.call("city_menu_activate", 3)
	elif state_name == "warrant_result":
		# F18: mandado computado com sucesso, sem fechar o computador (tela 20_*
		# do original). Mesmo caminho do jogador que `_issue_warrant`.
		if not bool(game_screen.call("advance_to_city", "DETECTIVE")):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		if not _issue_warrant(flow, false):
			printerr("erro: não foi possível emitir o mandado para o caso")
			quit(1)
			return
	elif state_name in ["outcome", "outcome_chase", "outcome_jail", "epilogue_text", "epilogue_promotion", "next_case", "roster"]:
		# F18: desfecho (25_*), epílogo e prompt do próximo caso (26_*). O
		# caminho é o do jogo: viajar até a cidade do suspeito e investigar o
		# esconderijo; nada é forçado fora da API do fluxo.
		# F29 (§9.9): a captura 26_epilogue_11 foi feita com o nome "test"; com
		# "DETECTIVE" a pergunta quebra em 3 linhas e empurra o papel uma linha.
		# F30 (§9.10): a captura 26_epilogue_9 tem "test" como detetive do caso
		# (último registro do roster), por isso o estado roster usa esse nome.
		# F32 (§9.8): a captura 26_epilogue_10 foi feita com "test"; com
		# "DETECTIVE" a frase de promoção quebra em 4 linhas e o papel sobe uma
		# linha (cap-top 34 extra). epilogue_promotion também usa "test".
		var detective_name: String = "test" if state_name in ["next_case", "roster", "epilogue_promotion"] else "DETECTIVE"
		if not bool(game_screen.call("advance_to_city", detective_name)):
			printerr("erro: fluxo não chegou à cidade")
			quit(1)
			return
		if state_name == "roster":
			# F30: fixture da captura 26_epilogue_9 no lugar do roster sorteado
			# (`_build_outcome_pages` lê o roster no desfecho).
			flow.set("roster", _roster_fixture())
		# Sem mandado o desfecho é NO_WARRANT e não há roster. Emite o mandado
		# pelo mesmo caminho do jogador (Interpol), preenchendo os campos com os
		# atributos do suspeito sorteado para o caso.
		if not _issue_warrant(flow):
			printerr("erro: não foi possível emitir o mandado para o caso")
			quit(1)
			return
		if not _reach_hideout(flow):
			printerr(
				"erro: seed %d não levou ao esconderijo dentro do orçamento"
				% seed_value
			)
			quit(1)
			return
		var engine: Object = flow.get("engine") as Object
		flow.call("city_menu_activate", 2)
		flow.set("map_index", int(engine.get("hideout_location")) - 1)
		flow.call("map_confirm")
		if str(flow.call("get_screen_name")) != "outcome":
			printerr("erro: investigar o esconderijo não abriu o desfecho")
			quit(1)
			return
		# F28 (§9.8): etapas da prisão (uma tecla cada) e páginas do papel. Cada
		# estado só anda o necessário; o roster e o próximo caso seguem abaixo.
		if state_name == "outcome_chase":
			flow.call("outcome_advance")
		elif state_name == "outcome_jail":
			flow.call("outcome_advance")
			flow.call("outcome_advance")
		elif state_name == "epilogue_text":
			# 3 etapas + 1 para a página 0 + 1 para a página 1 (Katherine Drib).
			for _step: int in range(4):
				flow.call("outcome_advance")
		elif state_name == "epilogue_promotion":
			var last_page: int = int(flow.call("get_outcome_page_count")) - 1
			var promo_guard: int = 0
			while int(flow.get("outcome_page_index")) < last_page and promo_guard < 30:
				promo_guard += 1
				flow.call("outcome_advance")
			if int(flow.get("outcome_page_index")) != last_page:
				printerr("erro: epílogo não chegou à página de promoção")
				quit(1)
				return
		if state_name == "next_case":
			var page_guard: int = 0
			while str(flow.call("get_screen_name")) == "outcome" and page_guard < 20:
				page_guard += 1
				flow.call("outcome_advance")
			if str(flow.call("get_screen_name")) != "next_case":
				printerr("erro: epílogo não chegou ao próximo caso")
				quit(1)
				return
		elif state_name == "roster":
			# O roster do original é a página "Acme Detective Roster" dentro do
			# epílogo, não uma tela própria; o port não tem tela de Hall da Fama.
			var roster_found: bool = false
			var page_guard: int = 0
			while str(flow.call("get_screen_name")) == "outcome" and page_guard < 20:
				if str(flow.call("get_outcome_page_text")) == FlowScript.OUTCOME_PAGE_ROSTER:
					roster_found = true
					break
				page_guard += 1
				flow.call("outcome_advance")
			if not roster_found:
				printerr("erro: desfecho não contém a página do roster")
				quit(1)
				return
	elif state_name != "title":
		printerr("erro: --state desconhecido: %s" % state_name)
		quit(1)
		return
	game_screen.queue_redraw()

	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty():
		printerr("erro: textura do viewport vazia")
		quit(1)
		return
	if image.get_width() != 320 or image.get_height() != 200:
		printerr(
			"erro: snapshot %dx%d (esperado 320x200)"
			% [image.get_width(), image.get_height()]
		)
		quit(1)
		return

	var bytes: PackedByteArray = image.save_png_to_buffer()
	var file: FileAccess = FileAccess.open(out_path, FileAccess.WRITE)
	if file == null:
		printerr("erro: não foi possível gravar %s" % out_path)
		quit(1)
		return
	file.store_buffer(bytes)
	file.close()

	var distinct: Dictionary = {}
	var non_black: int = 0
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var color: Color = image.get_pixel(x, y)
			if color.r > 0.0 or color.g > 0.0 or color.b > 0.0:
				non_black += 1
			distinct[color.to_html(false)] = true

	print(
		"SNAPSHOT path=%s width=%d height=%d bytes=%d non_black=%d colors=%d"
		% [out_path, image.get_width(), image.get_height(), bytes.size(),
			non_black, distinct.size()]
	)
	print("sha256=%s" % _sha256(bytes))
	quit(0)


## F30 (§9.10): roster da captura 26_epilogue_9 (DOSBox): 11 registros na ordem
## do arquivo, com os casos antes do caso. "test" é o detetive (0 casos antes;
## vira 1 ao resolver, pelo desfecho).
func _roster_fixture() -> Array:
	var names: Array = ["nicholas", "gregory", "em", "slayerfan", "Slayer", "1234", "123123", "Latis", "Rafal", "est", "test"]
	var solved: Array = [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var roster: Array = []
	for index: int in range(names.size()):
		roster.append({"name": names[index], "solved": solved[index]})
	return roster


## F7 (§9.11): fixture da captura hall_names (HALLFAME.DAT com contagem 3 e
## nomes gregory, nicholas, slayerfan nos slots 0..2).
func _hall_fixture() -> Array:
	var names: Array = ["gregory", "nicholas", "slayerfan"]
	var entries: Array = []
	for name: String in names:
		entries.append({"name": name, "solved": 0})
	return entries


## F30b (§9.11): fixtures das capturas do roster na cidade, a partir do
## DETECTIV.DAT como está no repositório (as mesmas 11 entradas de
## `_roster_fixture`). Conforme o manifest.json:
## - roster_current: nenhuma fixture;
## - roster_two_digits: casos do slot 1 = 10 e do slot 2 = 12, nomes iguais;
## - roster_long_name: sign-on cria o 12.º registro, gravado com 16 letras
##   ("abcdefghijklmnopqrs" digitado; o original guarda "abcdefghijklmnop").
## - signon_roster_full: contagem 13 com "fill12"/"fill13" nos slots 11 e 12
##   (0 casos); o 14.º registro é recusado.
func _roster_city_fixture(state_name: String) -> Array:
	var roster: Array = _roster_fixture()
	if state_name == "roster_two_digits":
		(roster[1] as Dictionary)["solved"] = 10
		(roster[2] as Dictionary)["solved"] = 12
	elif state_name == "roster_long_name":
		roster.append({"name": "abcdefghijklmnop", "solved": 0})
	elif state_name == "signon_roster_full":
		roster.append({"name": "fill12", "solved": 0})
		roster.append({"name": "fill13", "solved": 0})
	return roster


## F33 (§9.11): fixture da captura signon_hall_name (HALLFAME.DAT com contagem
## 3 e "test" no slot 0, seguido de gregory e nicholas).
func _hall_signon_fixture() -> Array:
	var entries: Array = []
	for name: String in ["test", "gregory", "nicholas"]:
		entries.append({"name": name, "solved": 0})
	return entries


## Preenche o computador de mandados com os atributos do suspeito sorteado e
## computa, pelo mesmo caminho do jogador (abrir Interpol, ciclar campos). Usa
## os dados do caso apenas como entrada determinística; nenhum texto é criado.
func _issue_warrant(flow: RefCounted, close_after: bool = true) -> bool:
	var engine: Object = flow.get("engine") as Object
	if engine == null:
		return false
	if str(flow.call("city_menu_activate", 3)) != "warrant":
		return false
	var suspect_index: int = int(engine.get("suspect_index"))
	var suspects: Array = engine.get("suspects") as Array
	if suspect_index < 0 or suspect_index >= suspects.size():
		return false
	var suspect: Dictionary = suspects[suspect_index] as Dictionary
	var attributes: Array = suspect.get("attributes", []) as Array
	var desired: Array[int] = [int(suspect.get("sex", 1))]
	for index: int in range(4):
		desired.append(int(attributes[index]))
	for field: int in range(5):
		flow.set("warrant_field_index", field)
		var guard: int = 0
		while (
			int(Array(engine.get("warrant_fields"))[field]) != desired[field]
			and guard < 12
		):
			flow.call("warrant_change", 1)
			guard += 1
	var result: Dictionary = flow.call("warrant_compute") as Dictionary
	# WarrantResult.ONE == 2.
	if int(result.get("result", 0)) != 2:
		return false
	if close_after:
		flow.call("close_screen")
	return true


## Caminha como o jogador: abre "Depart by plane", segue o menor caminho até a
## cidade atual do suspeito e para quando o esconderijo aparece. Usa só a API
## do fluxo/engine; nenhum estado do caso é sobrescrito.
func _reach_hideout(flow: RefCounted) -> bool:
	var engine: Object = flow.get("engine") as Object
	if engine == null:
		return false
	for _guard: int in range(40):
		if bool(engine.get("finished")):
			return false
		if (
			int(engine.get("city_index")) == int(engine.get("suspect_city_index"))
			and int(engine.get("hideout_location")) > 0
		):
			return true
		if str(flow.call("get_screen_name")) != "city_menu":
			flow.call("close_screen")
		if str(flow.call("city_menu_activate", 1)) != "travel":
			return false
		var path: Array = _bfs_path(
			engine.get("adjacency") as Array,
			int(engine.get("city_index")),
			int(engine.get("suspect_city_index"))
		)
		if path.size() < 2:
			return false
		var target_stem: String = str(engine.call("get_city_stem", int(path[1])))
		var found: int = -1
		var entries: Array = flow.call("get_travel_entries") as Array
		for index: int in range(entries.size()):
			if str((entries[index] as Dictionary).get("stem", "")) == target_stem:
				found = index
				break
		if found < 0:
			return false
		flow.set("travel_index", found)
		if not bool(flow.call("travel_confirm")):
			return false
	return false


## Menor caminho no grafo de viagens; devolve [] se não houver rota.
func _bfs_path(adjacency: Array, start: int, goal: int) -> Array:
	if start == goal:
		return [start]
	if (
		start < 0 or goal < 0
		or start >= adjacency.size() or goal >= adjacency.size()
	):
		return []
	var queue: Array[int] = [start]
	var came_from: Dictionary = {start: -1}
	var head: int = 0
	while head < queue.size():
		var node: int = queue[head]
		head += 1
		for neighbor_value: Variant in adjacency[node] as Array:
			var neighbor: int = int(neighbor_value)
			if came_from.has(neighbor):
				continue
			came_from[neighbor] = node
			if neighbor == goal:
				var path: Array = [goal]
				var current: int = goal
				while int(came_from[current]) >= 0:
					current = int(came_from[current])
					path.push_front(current)
				return path
			queue.append(neighbor)
	return []


## Encaminha uma tecla pelo mesmo `_input` da cena principal (caminho do
## jogador).
func _send_key(main: Node, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	main.call("_input", event)


func _send_ctrl_key(main: Node, keycode: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.pressed = true
	event.ctrl_pressed = true
	event.keycode = keycode
	main.call("_input", event)


## Remove recursivamente o diretório isolado de saves dos snapshots.
func _clear_dir(absolute: String) -> void:
	var dir: DirAccess = DirAccess.open(absolute)
	if dir == null:
		return
	dir.include_hidden = true
	for file_name: String in dir.get_files():
		dir.remove(file_name)
	for dir_name: String in dir.get_directories():
		_clear_dir(absolute.path_join(dir_name))
		dir.remove(dir_name)


func _sha256(bytes: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()
