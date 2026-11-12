extends SceneTree

## Demonstracao isolada do decodificador PC speaker.
##
## Le as sequencias de notas do pacote gerado, converte para PCM e grava WAVs
## em `build/audio/` (ignorado pelo git). Nenhum audio original e versionado:
## os WAVs sao sintetizados a partir das tabelas extraidas pelo conversor.
##
## Uso, da raiz do repositorio:
##   godot --headless --path godot --script res://tests/audio_demo.gd

const PcSpeaker = preload("res://src/core/pc_speaker.gd")
const ResourcePackScript = preload("res://src/assets/resource_pack.gd")

const SAMPLE_RATE: int = 22050


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var pack: ResourcePackScript = ResourcePackScript.new()
	if not pack.load_pack() or not pack.has_program_data():
		print("SKIP  pacote gerado sem data/program.json (rode o conversor)")
		quit(0)
		return

	var program: Dictionary = pack.load_program_data()
	var sounds_value: Variant = program.get("sounds", null)
	if typeof(sounds_value) != TYPE_DICTIONARY:
		print("SKIP  program.json sem tabelas de som")
		quit(0)
		return
	var sounds: Dictionary = sounds_value as Dictionary
	var cues_value: Variant = sounds.get("cues", null)
	if typeof(cues_value) != TYPE_DICTIONARY:
		print("SKIP  program.json sem cues de som")
		quit(0)
		return
	var cues: Dictionary = cues_value as Dictionary
	if cues.is_empty():
		print("SKIP  nenhuma cue de som no pacote")
		quit(0)
		return

	var out_dir: String = ProjectSettings.globalize_path("res://").path_join(
		"../build/audio"
	).simplify_path()
	var err: Error = DirAccess.make_dir_recursive_absolute(out_dir)
	if err != OK:
		print("FAIL  nao foi possivel criar %s (erro %d)" % [out_dir, err])
		quit(1)
		return

	print("saida=%s" % out_dir)
	var names: PackedStringArray = PackedStringArray()
	for key_value: Variant in cues.keys():
		names.append(str(key_value))
	names.sort()
	var failures: int = 0
	for name: String in names:
		var entry_value: Variant = cues[name]
		if typeof(entry_value) != TYPE_DICTIONARY:
			failures += 1
			continue
		var entry: Dictionary = entry_value as Dictionary
		var notes_value: Variant = entry.get("notes", null)
		if not PcSpeaker.is_valid_sequence(notes_value):
			print("FAIL  %s: sequencia invalida" % name)
			failures += 1
			continue
		var notes: Array = notes_value as Array
		var pcm: PackedByteArray = PcSpeaker.sequence_to_pcm(notes, SAMPLE_RATE)
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = SAMPLE_RATE
		stream.stereo = false
		stream.data = pcm
		var path: String = out_dir.path_join("%s.wav" % name)
		var save_err: Error = stream.save_to_wav(path)
		if save_err != OK:
			print("FAIL  %s: save_to_wav erro %d" % [name, save_err])
			failures += 1
			continue
		var peak: int = 0 if notes.is_empty() else 0x4000
		print(
			"%s notas=%d duracao=%.3fs amostras=%d bytes=%d pico=%d"
			% [
				name,
				notes.size(),
				PcSpeaker.sequence_duration_seconds(notes),
				pcm.size() / 2,
				pcm.size(),
				peak,
			]
		)

	print("RESULT: %d cues, %d failed" % [names.size(), failures])
	quit(0 if failures == 0 else 1)
