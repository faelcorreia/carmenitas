extends "res://src/core/rng_base.gd"

## LCG de 32 bits do Carmen Sandiego Enhanced 1990.
##
## A sequência foi provada na decompilação (`FUN_1000_3FE9`, `0x13FE9`) e
## confirmada por dois dumps do DOSBox:
##
##     state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
##     draw  = ((state >> 16) & 0xFFFF) % (max + 1)
##
## O estado mora em `DS:0x3494` (baixo) e `DS:0x3496` (alto); a semente inicial
## é o contador de ticks do BIOS (`INT 1A AH=0`, `0x1543C`). O caminho 1986
## continua no LCG16 de `deterministic_rng.gd`; esta classe só entra quando o
## programa 1990 pede (`case_style = "1990"`).
##
## O estado 0 é válido. `next_int` usa a palavra alta e o intervalo inclusivo,
## como `FUN_1000_3FE9(n)` retornando 0..n.

const MULTIPLIER: int = 0x343FD
const INCREMENT: int = 0x269EC3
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


func get_state() -> int:
	return _state


func set_state(state_value: int) -> bool:
	if state_value < 0 or state_value > MASK32:
		return false
	_state = state_value
	return true


func next_u16() -> int:
	_advance()
	return (_state >> 16) & 0xFFFF


func next_int(min_value: int, max_value: int) -> int:
	assert(max_value >= min_value, "next_int: max_value must be >= min_value")
	_advance()
	var span: int = max_value - min_value + 1
	return min_value + (((_state >> 16) & 0xFFFF) % span)


func _advance() -> void:
	_state = (_state * MULTIPLIER + INCREMENT) & MASK32
