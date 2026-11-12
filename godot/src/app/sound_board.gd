extends Node

## Reproducao dos efeitos PC speaker do original via AudioStreamWAV.
##
## Politica de autoplay do export Web: o barramento comeca mudo
## (`enabled = false`, `unlocked = false`). A primeira interacao do usuario
## chama `notify_interaction()`, que libera o audio e liga o som (o original
## comeca com som ligado). O Ctrl+S alterna som on/off como em 0x127ee;
## desligar para os players e nada mais toca ate religar.
##
## Os dados vem de `program.json` (`sounds.cues`, extraido do CARMEN.EXE pelo
## conversor) e nunca sao embutidos no codigo. Sem pacote, o board fica vazio
## e a aplicacao segue sem audio.

const PcSpeaker = preload("res://src/core/pc_speaker.gd")
const AudioPack1990 = preload("res://src/core/audio_pack_1990.gd")
const AudioPack1992 = preload("res://src/core/audio_pack_1992.gd")

const SAMPLE_RATE: int = 22050
const AUDIO_1990_DIR: String = "res://assets/generated/audio-1990"
const AUDIO_1992_DIR: String = "res://assets/generated/audio-1992"

var enabled: bool = false
var unlocked: bool = false
var pack_kind: String = "1986"

var _cues: Dictionary = {}
var _groups: Dictionary = {}
var _streams: Dictionary = {}
var _group_cursor: Dictionary = {}
var _aliases: Dictionary = {}
var _pack: AudioPack1990 = null
var _current_sound: String = ""
var _fx_player: AudioStreamPlayer = null
var _music_player: AudioStreamPlayer = null
var _current_fx: String = ""
var _current_music: String = ""
var _revision: int = 0
# No headless nao ha driver de audio real; nao criamos playbacks (o servidor
# dummy nao os coleta no shutdown). O estado de reproducao e simulado para os
# testes da cena; no jogo e no export Web os players tocam de verdade.
var _headless: bool = DisplayServer.get_name() == "headless"
var _sim_fx_playing: bool = false
var _sim_music_playing: bool = false


func setup(program_data: Dictionary) -> bool:
	_ensure_players()
	pack_kind = "1986"
	_pack = null
	_aliases.clear()
	_cues.clear()
	_groups.clear()
	_streams.clear()
	_group_cursor.clear()
	_current_fx = ""
	_current_music = ""
	_current_sound = ""
	var sounds_value: Variant = program_data.get("sounds", null)
	if typeof(sounds_value) != TYPE_DICTIONARY:
		return false
	var sounds: Dictionary = sounds_value as Dictionary
	var cues_value: Variant = sounds.get("cues", null)
	if typeof(cues_value) != TYPE_DICTIONARY:
		return false
	var cues: Dictionary = cues_value as Dictionary
	for key_value: Variant in cues.keys():
		var entry_value: Variant = cues[key_value]
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value as Dictionary
		var notes_value: Variant = entry.get("notes", null)
		if PcSpeaker.is_valid_sequence(notes_value):
			_cues[str(key_value)] = notes_value
	_load_random_groups(sounds)
	_publish_web_state()
	return not _cues.is_empty() or not _groups.is_empty()


## Carrega o pack opcional 1990 (WAVs ja renderizados pelo conversor).
## Em caso de falha, deixa o board vazio; o chamador pode cair para o 1986.
func setup_1990(base_dir: String = AUDIO_1990_DIR) -> bool:
	return _setup_pack(AudioPack1990.new(), "1990", base_dir)


## Carrega o pack opcional 1992 (WAVs do deluxe, ja renderizados).
## As cues sao nomeadas por origem (`digi_*`, `ibm_*`, `midi_*`, `mt32_*`);
## o manifest traz `key_beep -> digi_0`, provado pelo resolvedor DNS (ultimo
## arquivo aberto vence e DIGISND e' aberto por ultimo com o CONFIG.DAT real).
## Em caso de falha, o board fica vazio e o chamador cai para o 1986.
func setup_1992(base_dir: String = AUDIO_1992_DIR) -> bool:
	return _setup_pack(AudioPack1992.new(), "1992", base_dir)


func _setup_pack(loader: AudioPack1990, kind: String, base_dir: String) -> bool:
	_ensure_players()
	pack_kind = kind
	_pack = null
	_aliases.clear()
	_cues.clear()
	_groups.clear()
	_streams.clear()
	_group_cursor.clear()
	_current_fx = ""
	_current_music = ""
	_current_sound = ""
	if not loader.load_pack(base_dir):
		pack_kind = "1986"
		_publish_web_state()
		return false
	_pack = loader
	for key_value: Variant in loader.get_cue_names():
		var key: String = str(key_value)
		_cues[key] = loader.get_cue(key)
	for name_value: Variant in loader.groups.keys():
		var name: String = str(name_value)
		_groups[name] = loader.get_group(name)
	_aliases = loader.aliases.duplicate(true)
	_publish_web_state()
	return not _cues.is_empty()


func get_pack_errors() -> PackedStringArray:
	if _pack == null:
		return PackedStringArray()
	return _pack.errors


func has_pack() -> bool:
	return _pack != null and not _cues.is_empty()


func has_pack_1990() -> bool:
	return pack_kind == "1990" and has_pack()


func has_pack_1992() -> bool:
	return pack_kind == "1992" and has_pack()


func has_audio_scene(scene: String) -> bool:
	return _pack != null and _pack.has_scene(scene)


func get_audio_scene(scene: String) -> Array:
	if _pack == null:
		return []
	return _pack.get_scene(scene)


## Grupos de sequencias alternativas do original (`sounds.random_groups`):
## cada grupo tem N variantes e o binario sorteia uma em 0x11d59/0x11d80.
func _load_random_groups(sounds: Dictionary) -> void:
	var groups_value: Variant = sounds.get("random_groups", null)
	if typeof(groups_value) != TYPE_DICTIONARY:
		return
	var groups: Dictionary = groups_value as Dictionary
	for group_key: Variant in groups.keys():
		var group_value: Variant = groups[group_key]
		if typeof(group_value) != TYPE_DICTIONARY:
			continue
		var group: Dictionary = group_value as Dictionary
		var entries_value: Variant = group.get("entries", null)
		if typeof(entries_value) != TYPE_ARRAY:
			continue
		var entries: Array = entries_value as Array
		var valid_entries: Array = []
		for entry_value: Variant in entries:
			if typeof(entry_value) != TYPE_DICTIONARY:
				continue
			var entry: Dictionary = entry_value as Dictionary
			var notes_value: Variant = entry.get("notes", null)
			if PcSpeaker.is_valid_sequence(notes_value):
				valid_entries.append(notes_value)
		if not valid_entries.is_empty():
			_groups[str(group_key)] = valid_entries


func has_cues() -> bool:
	return not _cues.is_empty()


func get_cue_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for key_value: Variant in _cues.keys():
		names.append(str(key_value))
	names.sort()
	return names


func has_cue(cue: String) -> bool:
	if _cues.has(cue):
		return true
	return pack_kind != "1986" and _aliases.has(cue)


func has_random_group(group: String) -> bool:
	return _groups.has(group)


func get_random_group_names() -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for key_value: Variant in _groups.keys():
		names.append(str(key_value))
	names.sort()
	return names


func get_random_group_size(group: String) -> int:
	if not _groups.has(group):
		return 0
	return (_groups[group] as Array).size()


## Primeira interacao do usuario. Sem isso o board permanece mudo, o que
## satisfaz a politica de autoplay do navegador.
func notify_interaction() -> void:
	if unlocked:
		return
	unlocked = true
	enabled = true
	_publish_web_state()


func toggle() -> bool:
	unlocked = true
	enabled = not enabled
	if not enabled:
		stop_all()
	_publish_web_state()
	return enabled


func set_enabled(value: bool) -> void:
	unlocked = true
	enabled = value
	if not enabled:
		stop_all()
	_publish_web_state()


func play(cue: String, as_music: bool = false) -> bool:
	if not enabled or not unlocked:
		return false
	if pack_kind != "1986":
		return _play_pack(cue, cue, as_music)
	var notes_value: Variant = _cues.get(cue, null)
	if notes_value == null:
		return false
	return _play_notes(cue, notes_value as Array, as_music)


## Toca a proxima variante de um grupo aleatorio (rotacao local do board).
## O original consome um draw do LCG em 0x11d59/0x11d80; repetir esse draw
## aqui mudaria o estado do caso, entao a rotacao e apenas de apresentacao.
func play_random_group(group: String) -> bool:
	if not enabled or not unlocked:
		return false
	var entries_value: Variant = _groups.get(group, null)
	if entries_value == null:
		return false
	var entries: Array = entries_value as Array
	if entries.is_empty():
		return false
	var cursor: int = int(_group_cursor.get(group, 0)) % entries.size()
	_group_cursor[group] = (cursor + 1) % entries.size()
	var key: String = "%s[%d]" % [group, cursor]
	if pack_kind != "1986":
		return _play_pack(str(entries[cursor]), key, false)
	return _play_notes(key, entries[cursor] as Array, false)


func _play_notes(cue: String, notes: Array, as_music: bool) -> bool:
	var stream: AudioStreamWAV = _stream_for(cue, notes)
	if stream == null:
		return false
	if as_music:
		_current_music = cue
		_current_sound = "pc-speaker"
		if _headless:
			_sim_music_playing = true
		else:
			_music_player.stream = stream
			_music_player.play()
	else:
		_current_fx = cue
		_current_sound = "pc-speaker"
		if _headless:
			_sim_fx_playing = true
		else:
			_fx_player.stream = stream
			_fx_player.play()
	_publish_web_state()
	return true


## Toca uma cue de um pack 1990/1992. `cue_key` e o nome da cue
## (`id_211`/`digi_239`) ou um alias do port (`key_beep`); `display` e o nome
## publicado no estado do smoke.
func _play_pack(cue_key: String, display: String, as_music: bool) -> bool:
	var target: String = cue_key
	if not _cues.has(target):
		target = str(_aliases.get(cue_key, ""))
	var data_value: Variant = _cues.get(target, null)
	if data_value == null:
		return false
	var data: Dictionary = data_value as Dictionary
	var stream: AudioStreamWAV = _stream_for_pack(target, data)
	if stream == null:
		return false
	var sound_path: String = str(data.get("path", ""))
	if as_music:
		_current_music = display
		_current_sound = sound_path
		if _headless:
			_sim_music_playing = true
		else:
			_music_player.stream = stream
			_music_player.play()
	else:
		_current_fx = display
		_current_sound = sound_path
		if _headless:
			_sim_fx_playing = true
		else:
			_fx_player.stream = stream
			_fx_player.play()
	_publish_web_state()
	return true


func stop_all() -> void:
	if _fx_player != null:
		_fx_player.stop()
		_fx_player.stream = null
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	_sim_fx_playing = false
	_sim_music_playing = false
	_current_fx = ""
	_current_music = ""
	_current_sound = ""
	_publish_web_state()


func is_playing() -> bool:
	return is_fx_playing() or is_music_playing()


func is_fx_playing() -> bool:
	if _headless:
		return _sim_fx_playing
	return _fx_player != null and _fx_player.playing


func is_music_playing() -> bool:
	if _headless:
		return _sim_music_playing
	return _music_player != null and _music_player.playing


func get_current_fx() -> String:
	return _current_fx


func get_current_music() -> String:
	return _current_music


func get_current_sound() -> String:
	return _current_sound


func get_sample_rate() -> int:
	return SAMPLE_RATE


func _exit_tree() -> void:
	# Evita deixar playbacks ativos quando a cena e liberada (inclusive nos
	# testes headless, onde o servidor de audio dummy nao os coleta).
	stop_all()


func _ensure_players() -> void:
	if _fx_player == null:
		_fx_player = AudioStreamPlayer.new()
		_fx_player.name = "FxPlayer"
		add_child(_fx_player)
	if _music_player == null:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "MusicPlayer"
		add_child(_music_player)


func _stream_for(cue: String, notes: Array) -> AudioStreamWAV:
	var cached: Variant = _streams.get(cue, null)
	if cached != null:
		return cached as AudioStreamWAV
	var pcm: PackedByteArray = PcSpeaker.sequence_to_pcm(notes, SAMPLE_RATE)
	if pcm.is_empty():
		return null
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm
	_streams[cue] = stream
	return stream


func _stream_for_pack(cue: String, data: Dictionary) -> AudioStreamWAV:
	var cached: Variant = _streams.get(cue, null)
	if cached != null:
		return cached as AudioStreamWAV
	var pcm_value: Variant = data.get("pcm", null)
	if typeof(pcm_value) != TYPE_PACKED_BYTE_ARRAY:
		return null
	var pcm: PackedByteArray = pcm_value as PackedByteArray
	if pcm.is_empty():
		return null
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = int(data.get("sample_rate", SAMPLE_RATE))
	stream.stereo = int(data.get("channels", 1)) == 2
	stream.data = pcm
	_streams[cue] = stream
	return stream


## Instrumentacao para o smoke do export Web: publica o estado no objeto
## global `window.__carmenAudio` (somente em builds Web, sem efeito no resto).
func _publish_web_state() -> void:
	if not OS.has_feature("web"):
		return
	if not Engine.has_singleton("JavaScriptBridge"):
		return
	var bridge: Object = Engine.get_singleton("JavaScriptBridge")
	if bridge == null:
		return
	_revision += 1
	var state: Dictionary = {
		"enabled": enabled,
		"unlocked": unlocked,
		"pack": pack_kind,
		"current_fx": _current_fx,
		"current_music": _current_music,
		"current_fx_sound": _current_sound,
		"fx_playing": is_fx_playing(),
		"music_playing": is_music_playing(),
		"cue_count": _cues.size(),
		"scene_count": _pack.scenes.size() if _pack != null else 0,
		"sample_rate": SAMPLE_RATE,
		"revision": _revision,
	}
	var code: String = "window.__carmenAudio = %s;" % JSON.stringify(state)
	bridge.call("eval", code)
