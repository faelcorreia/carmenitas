extends "res://src/core/audio_pack_1990.gd"

## Loader do pack de audio opcional da versao deluxe 1992.
##
## Reusa toda a validacao de `audio_pack_1990.gd` (manifest, SHA-256, WAV PCM,
## aliases e grupos) e acrescenta a secao `scenes`, que lista os ids logicos
## do AUDIO.DAT ja resolvidos pelo conversor. A escolha de dispositivo
## (PC speaker, AdLib, Sound Blaster, MT-32) e' do jogo original; o pack expoe
## as cues `digi_*`, `ibm_*`, `midi_*` e `mt32_*` com os nomes do arquivo de
## origem. O unico alias de evento e' `key_beep -> digi_0`, provado pelo
## resolvedor DNS (o ultimo arquivo aberto vence e DIGISND e' aberto depois de
## IBM_SND/MIDISND com o CONFIG.DAT real).
##
## Gerado por:
##   python3 build/build_resource_pack.py \
##       --audio-1992-source versions/deluxe-1992-vga/source \
##       --audio-1992-out godot/assets/generated/audio-1992
##
## Nenhum audio do jogo original e versionado.

const FORMAT_ID_1992: String = "carmen-sandiego-1992-audio-pack"
const FORMAT_VERSION_1992: int = 1


func _format_id() -> String:
	return FORMAT_ID_1992


func _format_version() -> int:
	return FORMAT_VERSION_1992


func _label() -> String:
	return "1992"
