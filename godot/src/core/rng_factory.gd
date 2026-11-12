extends RefCounted

## Fábrica do gerador de sessão (F14). Centraliza os nomes de modo usados na
## configuração persistida, no caso salvo e na tela de opções.

const RngBaseScript = preload("res://src/core/rng_base.gd")
const ClassicRngScript = preload("res://src/core/classic_rng.gd")
const AlternateRngScript = preload("res://src/core/alternate_rng.gd")

const MODE_CLASSIC: String = "classic"
const MODE_ALTERNATE: String = "alternate"


## Qualquer valor diferente de "alternate" cai no clássico, que é o padrão.
static func normalize_mode(value: Variant) -> String:
	if typeof(value) == TYPE_STRING:
		var text: String = str(value).strip_edges().to_lower()
		if text == MODE_ALTERNATE:
			return MODE_ALTERNATE
	return MODE_CLASSIC


static func create(mode: String, seed_value: int) -> RngBaseScript:
	if normalize_mode(mode) == MODE_ALTERNATE:
		return AlternateRngScript.new(seed_value)
	return ClassicRngScript.new(seed_value)


static func mode_of(rng: RngBaseScript) -> String:
	if rng != null and rng.get_script() == AlternateRngScript:
		return MODE_ALTERNATE
	return MODE_CLASSIC
