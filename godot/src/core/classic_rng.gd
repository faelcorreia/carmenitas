extends "res://src/core/rng_base.gd"

## Adaptador do modo clássico (F14).
##
## O LCG16 de `deterministic_rng.gd` permanece intocado; este adaptador apenas
## expõe o mesmo contrato de `rng_base.gd` usado pelo fluxo e pelo motor. A
## sequência e o estado são exatamente os do gerador original.

const ClassicRngScript = preload("res://src/core/deterministic_rng.gd")

var _rng: ClassicRngScript = null


func _init(seed_value: int = 0) -> void:
	_rng = ClassicRngScript.new(seed_value)


func set_seed(seed_value: int) -> void:
	_rng.set_seed(seed_value)


func get_initial_seed() -> int:
	return _rng.get_initial_seed()


func get_state() -> int:
	return _rng.get_state()


func set_state(state_value: int) -> bool:
	return _rng.set_state(state_value)


func next_u16() -> int:
	return _rng.next_u16()


func next_int(min_value: int, max_value: int) -> int:
	return _rng.next_int(min_value, max_value)
