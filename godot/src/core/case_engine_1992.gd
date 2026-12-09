extends RefCounted

## Núcleo headless do caso 1992 (Fatia 1).
##
## Este arquivo implementa só as partes provadas e independentes do layout de
## `OFNI`: o LCG32, o seletor sem repetição `FUN_1000_A53C`, os dois draws de
## startup (`FUN_1000_004E`) e os draws de caso cujo resultado não depende dos
## dados do grafo (`FUN_1000_99F3`, `FUN_1000_A64A`, `FUN_1000_A882`,
## `FUN_1000_BCA8`). A posição desses draws no LCG depende do rebuild do grafo,
## que ainda não foi portado.
##
## O que ainda não entra e por quê:
##
## - `FUN_1000_9047` reconstrói o grafo a cada caso e consome o LCG antes do
##   primeiro país. A aceitação de aresta usa `FUN_1000_91D1` (alcance em até
##   3 arestas, provado) e `FUN_1000_93CA` (geometria do país via `OFNI`,
##   `[unk]`). Sem o layout de `OFNI` não é possível reproduzir a topologia
##   nem o estado do LCG depois do grafo.
## - `FUN_1000_A186` escolhe as três localizações das pistas com `be73` e a
##   tabela `0x1FAC:0x017E`, que também dependem do `OFNI`.
## - `FUN_1000_B740` escolhe a combinação do mandado na STRL 8070; essa etapa
##   consome draws antes de `0x20F6` e ainda não foi portada.
##
## Por isso as funções deste núcleo são passos explícitos, não um `start_case`
## que finge fidelidade. A ordem real de um caso é: `draw_case_parameter`,
## rebuild do grafo (externo), `draw_initial_country` (primeiro, descartado),
## `draw_date`, `draw_initial_country` (segundo, vale), `draw_treasure`,
## `draw_suspect`, mandado (`B740`, externo), `draw_bonus`,
## `draw_case_number_letter` e os draws de UI que `A64A` faz depois de `BCA8`.
## Quem chamar é responsável por avançar o LCG pelas etapas externas;
## `set_rng_state` aceita um estado conhecido para continuar daqui. Ver
## `reference/1992/README.md`.

const Lcg32Script = preload("res://src/core/lcg32_1992.gd")

const COUNTRY_COUNT: int = 45
const VILLAIN_COUNT: int = 20
const REPEAT_SLOT_COUNT: int = 16
const MASK16: int = 0xFFFF
## Trava de segurança do port: o original pode repetir o sorteio para sempre
## quando os flags/máscaras esgotam; o port devolve -1 em vez de travar.
const SUSPECT_ATTEMPTS: int = 256
const A53C_ATTEMPTS: int = 256

## Endereços do estado no original (DS), usados na documentação.
const DS_CASE_PARAMETER: int = 0x2108
const DS_START_HOUR_OFFSET: int = 0x2100
const DS_START_WEEKDAY_OFFSET: int = 0x20FE
const DS_SUSPECT_INDEX: int = 0x20FC
const DS_TREASURE_INDEX: int = 0x20F0
const DS_CASE_DIFFICULTY: int = 0x20F8
const DS_BONUS: int = 0x20F6

var rng: Lcg32Script = null
var locations: Array = []
var villains: Array = []

var start_hour_offset: int = 0
var start_weekday_offset: int = 0
var case_parameter: int = 0
var country_index: int = -1
var country_id: int = 0
var treasure_index: int = -1
var suspect_index: int = -1
var suspect_ds_index: int = -1
var bonus: int = 0
var case_field_2104: int = 0
var case_field_2102: int = 0
var case_field_2106: int = 0

var _repeat_masks: PackedInt32Array = PackedInt32Array()
var _suspect_flags: PackedByteArray = PackedByteArray()


func configure(locations_data: Array, villains_data: Array) -> bool:
	if locations_data.size() != COUNTRY_COUNT:
		return false
	if villains_data.size() != VILLAIN_COUNT:
		return false
	locations = locations_data
	villains = villains_data
	_repeat_masks.resize(REPEAT_SLOT_COUNT)
	_reset_repeat_masks()
	_suspect_flags.resize(VILLAIN_COUNT)
	_suspect_flags.fill(0)
	return true


## `FUN_1000_004E`: dois sorteios de startup, antes de qualquer caso.
## `0x2100 = rand(3) + 7` (7..10) e `0x20FE = rand(4)` (0..4).
func start_session(seed_value: int) -> bool:
	if locations.size() != COUNTRY_COUNT or villains.size() != VILLAIN_COUNT:
		return false
	rng = Lcg32Script.new(seed_value)
	_reset_repeat_masks()
	_suspect_flags.fill(0)
	start_hour_offset = rng.next_int(0, 3) + 7
	start_weekday_offset = rng.next_int(0, 4)
	return true


## `FUN_1000_99C0`: parâmetro de caso 0..2 sem repetição, no slot 4 do
## bitmask de `0x212B`. No original vem antes do rebuild do grafo.
func draw_case_parameter() -> int:
	if rng == null:
		return -1
	case_parameter = select_without_repeat(0, 3, 4)
	return case_parameter


## `FUN_1000_A53C`: sorteia 0..n-1 e avança até um bit livre do slot.
## Se todos os bits do slot já estão usados, reinicia o slot com `flags`.
## O slot é um word de 16 bits no original; `& 0xFFFF` reproduz a perda dos
## bits >= 16 quando `n` passa de 16.
func select_without_repeat(flags: int, n: int, slot: int) -> int:
	if rng == null or n <= 0 or slot < 0 or slot >= REPEAT_SLOT_COUNT:
		return -1
	var mask: int = (_repeat_masks[slot] | flags) & MASK16
	var initial: int = rng.next_int(0, n - 1)
	var current: int = initial
	var attempts: int = 0
	while (mask & (1 << current)) != 0:
		current = (current + 1) % n
		if current == initial:
			mask = flags & MASK16
		attempts += 1
		if attempts >= A53C_ATTEMPTS:
			return -1
	_repeat_masks[slot] = (mask | (1 << current)) & MASK16
	return current


## `FUN_1000_99F3`: quando o nó atual é a raiz, o original sorteia um dos 45
## países caminhando a lista ligada: `rand(0x2C) + 1` passos a partir da
## cabeça. Como a lista é circular, o índice útil é `(draw + 1) % 45`. A lista
## de `8EF7` é montada em ids 1000..5400, a mesma ordem do pack.
## O caso chama esta função **duas vezes**: `99C0` (primeiro país, descartado)
## e `A64A` (depois do draw de data, é o que vale). O chamador precisa consumir
## os dois `rand(0x2C)` na ordem real, com o rebuild do grafo no meio.
func draw_initial_country() -> int:
	if rng == null or locations.size() != COUNTRY_COUNT:
		return -1
	var steps: int = rng.next_int(0, COUNTRY_COUNT - 1) + 1
	country_index = steps % COUNTRY_COUNT
	country_id = int(locations[country_index].get("country_id", 0))
	return country_index


## `FUN_1000_A64A`: `rand(3)` alimenta três campos do caso. A semântica de
## `0x2102`/`0x2104`/`0x2106` ainda é `[unk]`; os nomes abaixo são os
## endereços, não hora/dia/ano provados.
## `0x2104 = (draw + 7 + 0x2100) % 24`;
## `0x2102 = ((0x2104 < 0x2100) + 0x20FE + 6) % 7`;
## `0x2106 = draw + 0x97`.
func draw_date() -> Dictionary:
	if rng == null:
		return {}
	var draw: int = rng.next_int(0, 3)
	case_field_2104 = (draw + 7 + start_hour_offset) % 24
	var carry: int = 1 if case_field_2104 < start_hour_offset else 0
	case_field_2102 = (carry + start_weekday_offset + 6) % 7
	case_field_2106 = draw + 0x97
	return {
		"draw": draw,
		"field_2104": case_field_2104,
		"field_2102": case_field_2102,
		"field_2106": case_field_2106,
	}


## `FUN_1000_A64A`: o tesouro é `rand(count - 1)` no banco `c05` do país.
## O contador é o segundo byte do payload cru (`payload[1]`, dentro do prefixo
## de 2 bytes que `FUN_1d3e_0666` pula); a lista de strings começa em
## `payload[2]`. O pack já entrega `treasures` com esse tamanho.
func draw_treasure() -> int:
	if rng == null or country_index < 0:
		return -1
	var treasures: Array = locations[country_index].get("treasures", [])
	if treasures.is_empty():
		treasure_index = -1
		return -1
	treasure_index = rng.next_int(0, treasures.size() - 1)
	return treasure_index


## `FUN_1000_A882`: suspeito 1..19 no caminho normal. Com dificuldade 6,
## compara o byte com sinal `DS:0x33EF` com a word `DS:0x0264`: `<` sorteia
## 0..19 (Carmen pode sair) e `>=` força Carmen sem draw. `0x0264` é um valor
## de dados injetado, não a constante 612. O flag de cada vilão evita
## repetição e é zerado quando os 20 acabam.
func draw_suspect(
	difficulty_nibble: int = 0,
	carmen_threshold: int = 0,
	carmen_limit: int = -1,
) -> int:
	if rng == null or villains.size() != VILLAIN_COUNT:
		return -1
	var local: int = 0
	var attempts: int = 0
	if (difficulty_nibble & 0xF) == 6:
		if carmen_limit < 0:
			return -1
		if carmen_threshold < carmen_limit:
			while true:
				local = rng.next_int(0, VILLAIN_COUNT - 1)
				if _suspect_flags[local] == 0:
					break
				attempts += 1
				if attempts >= SUSPECT_ATTEMPTS:
					return -1
		else:
			local = 0
	else:
		while true:
			local = rng.next_int(0, VILLAIN_COUNT - 2) + 1
			if _suspect_flags[local] == 0:
				break
			attempts += 1
			if attempts >= SUSPECT_ATTEMPTS:
				return -1
	_suspect_flags[local] = 1
	var start: int = 0 if (difficulty_nibble & 0xF) == 6 else 1
	var index: int = start
	while index < VILLAIN_COUNT and _suspect_flags[index] != 0:
		index += 1
	if index == VILLAIN_COUNT:
		_suspect_flags.fill(0)
	suspect_index = local
	suspect_ds_index = local + 1
	return local


## `FUN_1000_A882` depois de `FUN_1000_B740`: `0x20F6 = rand(0x20F8 - 1) + 1`
## com `0x20F8 = (dificuldade & 0xF) + 3`. Só pode ser chamado depois dos
## draws do mandado combinado, que ainda não foram portados.
func draw_bonus(difficulty_nibble: int = 0) -> int:
	if rng == null:
		return -1
	var case_difficulty: int = (difficulty_nibble & 0xF) + 3
	bonus = rng.next_int(0, case_difficulty - 1) + 1
	return bonus


## `FUN_1000_BCA8`: consome `rand(9999)` (o valor não entra no número) e
## sorteia uma letra A..Z com `rand(0x19)`. O número em si usa o contador de
## save do original, que não faz parte do núcleo.
func draw_case_number_letter() -> String:
	if rng == null:
		return ""
	rng.next_int(0, 9999)
	var letter: int = rng.next_int(0, 0x19)
	return String.chr(0x41 + letter)


func get_rng_state() -> int:
	return rng.get_state() if rng != null else -1


## Continua de um estado capturado (dump) depois do grafo ou do mandado.
func set_rng_state(state_value: int) -> bool:
	return rng != null and rng.set_state(state_value)


func _reset_repeat_masks() -> void:
	_repeat_masks.fill(0)
