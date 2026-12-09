extends "res://src/core/rng_base.gd"

## LCG de 32 bits do Carmen Sandiego Deluxe 1992.
##
## A fórmula foi provada na imagem descompactada de 1992 no runtime
## `0xD3E:0x046E` (arquivo `0xD84E`):
##
##     state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
##     draw  = ((state >> 16) & 0xFFFF) % (max + 1)
##
## O estado mora em `DS:0x214C` (baixo) e `DS:0x214E` (alto); a cópia para
## save/load fica em `DS:0x210C`/`DS:0x210E`. A semente de um caso novo ainda é
## uma lacuna documentada em `reference/1992/README.md` §4.2, por isso o port
## injeta a semente em vez de ler o relógio.
##
## Esta classe é separada de `lcg32_1990.gd` de propósito: o 1992 tem ordem de
## draws e conteúdo próprios, e o 1990 não pode ser acoplado ao modo deluxe.
## O estado 0 é válido e a sequência de vetores de fórmula está em
## `reference/1992/lcg-vectors.md`.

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
