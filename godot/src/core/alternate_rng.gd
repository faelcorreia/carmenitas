extends "res://src/core/rng_base.gd"

## Randomização alternativa (F14): xorshift32 de Marsaglia, o algoritmo que o
## port usava antes da paridade da F11.
##
##     state ^= state << 13
##     state ^= state >> 17
##     state ^= state << 5
##
## Estado de 32 bits. A semente de sessão do app vem de entropia do SO
## (`Crypto.generate_random_bytes(4)`); uma seed explícita continua servindo
## para replay/testes. O estado 0 é o único ponto fixo do xorshift32 — a
## sequência fica em zero — e por isso não é usado como semente padrão.

const MASK32: int = 0xFFFFFFFF

var _initial_seed: int = 0
var _state: int = 0


func _init(seed_value: int = 0) -> void:
	set_seed(seed_value)


func set_seed(seed_value: int) -> void:
	_initial_seed = seed_value & MASK32
	_state = _initial_seed


func get_initial_seed() -> int:
	return _initial_seed


## Estado atual de 32 bits, gravado no caso salvo para retomada fiel.
func get_state() -> int:
	return _state


## Restaura um estado de 32 bits. O zero é aceito (é ponto fixo), mas estados
## fora da faixa são recusados.
func set_state(state_value: int) -> bool:
	if state_value < 0 or state_value > MASK32:
		return false
	_state = state_value
	return true


func next_u16() -> int:
	_state ^= (_state << 13) & MASK32
	_state &= MASK32
	_state ^= _state >> 17
	_state ^= (_state << 5) & MASK32
	_state &= MASK32
	return _state & 0xFFFF


## Mesmo contrato do LCG16: intervalo inclusivo. Os chamadores do jogo usam
## `next_int(0, n - 1)`.
func next_int(min_value: int, max_value: int) -> int:
	assert(max_value >= min_value, "next_int: max_value must be >= min_value")
	var span: int = max_value - min_value + 1
	return min_value + (next_u16() % span)
