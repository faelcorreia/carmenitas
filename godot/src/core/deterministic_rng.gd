extends RefCounted

## Gerador 16-bit do binário 1986 (`rng_range`, 0x1268d):
##
##     state = ror16((state + 0x9248) & 0xFFFF, 3)
##     ret   = state % (AX + 1)
##
## A semente vem do PIT no original (`0x10d39–0x10d43`); aqui ela é o estado
## inicial do LCG, usado como checkpoint de sessão/caso. O estado 0 é válido.

const ADDEND: int = 0x9248
const MASK16: int = 0xFFFF

var _initial_seed: int = 0
var _state: int = 0


func _init(seed_value: int = 0) -> void:
	set_seed(seed_value)


func set_seed(seed_value: int) -> void:
	_initial_seed = seed_value & MASK16
	_state = _initial_seed


func get_initial_seed() -> int:
	return _initial_seed


## Estado atual do LCG (16 bits), usado pelos saves (F8) e pelos vetores
## dourados (F11). Não é o seed inicial: cada draw avança o estado.
func get_state() -> int:
	return _state


## Restaura um estado salvo. O estado zero é válido: o LCG continua a partir
## de 0x9248. Estados fora de 16 bits são recusados.
func set_state(state_value: int) -> bool:
	if state_value < 0 or state_value > MASK16:
		return false
	_state = state_value
	return true


func next_u16() -> int:
	var value: int = (_state + ADDEND) & MASK16
	_state = ((value >> 3) | (value << 13)) & MASK16
	return _state


## Equivalente a `rng_range(AX)`: intervalo inclusivo 0..AX (span = AX + 1).
## `next_int(min, max)` desloca o resultado; os chamadores do jogo usam
## `next_int(0, n - 1)`, que reproduz `state % n`.
func next_int(min_value: int, max_value: int) -> int:
	assert(max_value >= min_value, "next_int: max_value must be >= min_value")
	var span: int = max_value - min_value + 1
	return min_value + (next_u16() % span)
