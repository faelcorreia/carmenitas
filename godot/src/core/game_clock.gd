extends RefCounted

## Logical game clock. Advances only through explicit calls; it never reads
## wall-clock time, so a replay from the same seed sees the same timestamps.

const MINUTES_PER_DAY: int = 24 * 60
const MINUTES_PER_HOUR: int = 60

var minutes_per_turn: int = 60
var turn_index: int = 0
var elapsed_minutes: int = 0


func _init(p_minutes_per_turn: int = 60) -> void:
	assert(p_minutes_per_turn > 0, "minutes_per_turn must be positive")
	minutes_per_turn = p_minutes_per_turn


func advance_turn(count: int = 1) -> void:
	assert(count >= 0, "count must be non-negative")
	turn_index += count
	elapsed_minutes += minutes_per_turn * count


func advance_minutes(minutes: int) -> void:
	assert(minutes >= 0, "minutes must be non-negative")
	elapsed_minutes += minutes


func get_day_number() -> int:
	return floori(float(elapsed_minutes) / float(MINUTES_PER_DAY)) + 1


func get_minute_of_day() -> int:
	return elapsed_minutes % MINUTES_PER_DAY


func get_hour() -> int:
	return floori(float(get_minute_of_day()) / float(MINUTES_PER_HOUR))


func get_minute() -> int:
	return get_minute_of_day() % MINUTES_PER_HOUR


func reset() -> void:
	turn_index = 0
	elapsed_minutes = 0
