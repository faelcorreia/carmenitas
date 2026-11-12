extends RefCounted

## Contrato mínimo dos geradores de sessão (F14).
##
## O modo clássico usa o LCG16 do binário 1986 (`deterministic_rng.gd`); o modo
## alternativo usa xorshift32 (`alternate_rng.gd`). Fluxo, motor e grafo falam
## apenas com esta interface, então trocar o algoritmo não muda a lógica do
## caso. `set_state` recusa estados fora da faixa do gerador concreto.

func _init(_seed_value: int = 0) -> void:
	pass


func set_seed(_seed_value: int) -> void:
	pass


func get_initial_seed() -> int:
	return 0


func get_state() -> int:
	return 0


func set_state(_state_value: int) -> bool:
	return false


func next_u16() -> int:
	return 0


func next_int(_min_value: int, _max_value: int) -> int:
	return 0
