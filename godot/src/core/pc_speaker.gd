extends RefCounted

## Decodificador deterministico do PC speaker do Carmen Sandiego 1986.
##
## O original nao guarda audio em arquivo: `play_sound` (CARMEN.EXE 0x129a9)
## programa o canal 2 do PIT com divisor `0x1234DE / frequencia` e liga o
## alto-falante pela porta 0x61. A duracao fica em DS:0x90 e e decrementada
## pelo tratador do timer (0x12984); ao chegar a zero ele avanca 4 bytes e
## toca a proxima nota. Cada nota e um par u16 {frequencia Hz, duracao ticks}
## e uma duracao 0 encerra a sequencia.
##
## O timer do canal 0 e reprogramado no inicio para divisor 0x4000
## (0x10d01: out 0x40,0 / out 0x40,0x40), ou seja 1193182/16384 = 72.826 Hz.
## Assim uma nota de N ticks dura N*16384/1193182 segundos.
##
## A saida e PCM 16 bits mono little-endian (pronto para AudioStreamWAV),
## gerada por um acumulador de fase inteiro Q32. O alto-falante real e 1 bit;
## a amplitude escolhida e apenas uma escala de reproducao.

const PIT_HZ: int = 0x1234DE
const TIMER_DIVISOR: int = 0x4000
const DEFAULT_SAMPLE_RATE: int = 22050
const DEFAULT_AMPLITUDE: int = 0x4000
const PHASE_PERIOD: int = 0x100000000
const PHASE_HALF: int = 0x80000000
const PHASE_MASK: int = 0xFFFFFFFF
const MAX_FREQUENCY_HZ: int = 20000


static func tick_hz() -> float:
	return float(PIT_HZ) / float(TIMER_DIVISOR)


static func tick_seconds() -> float:
	return float(TIMER_DIVISOR) / float(PIT_HZ)


static func duration_seconds(ticks: int) -> float:
	if ticks <= 0:
		return 0.0
	return float(ticks) * tick_seconds()


static func samples_for_ticks(ticks: int, sample_rate: int = DEFAULT_SAMPLE_RATE) -> int:
	if ticks <= 0 or sample_rate <= 0:
		return 0
	return int(round(float(ticks) * float(TIMER_DIVISOR)
		* float(sample_rate) / float(PIT_HZ)))


static func sequence_duration_seconds(notes: Array) -> float:
	var total_ticks: int = 0
	for entry_value: Variant in notes:
		if typeof(entry_value) != TYPE_ARRAY:
			continue
		var entry: Array = entry_value as Array
		if entry.size() < 2:
			continue
		var duration: int = int(entry[1])
		if duration <= 0:
			break
		total_ticks += duration
	return duration_seconds(total_ticks)


static func sequence_samples(notes: Array, sample_rate: int = DEFAULT_SAMPLE_RATE) -> int:
	var total: int = 0
	for entry_value: Variant in notes:
		if typeof(entry_value) != TYPE_ARRAY:
			continue
		var entry: Array = entry_value as Array
		if entry.size() < 2:
			continue
		var duration: int = int(entry[1])
		if duration <= 0:
			break
		total += samples_for_ticks(duration, sample_rate)
	return total


## Uma nota (frequencia Hz, duracao em ticks) em PCM 16 bits mono.
## Frequencia 0 produz silencio com a mesma duracao.
static func note_to_pcm(
	frequency: int,
	ticks: int,
	sample_rate: int = DEFAULT_SAMPLE_RATE,
	amplitude: int = DEFAULT_AMPLITUDE
) -> PackedByteArray:
	var sample_count: int = samples_for_ticks(ticks, sample_rate)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	if sample_count == 0 or frequency <= 0:
		return pcm

	var level: int = clampi(amplitude, 0, 32767)
	var nyquist_limit: int = maxi(1, int(float(sample_rate) / 2.0) - 1)
	var effective_frequency: int = mini(frequency, nyquist_limit)
	var phase_increment: int = int(
		float(effective_frequency) * float(PHASE_PERIOD) / float(sample_rate)
	)
	var phase: int = 0
	for index: int in range(sample_count):
		var value: int = level if phase < PHASE_HALF else -level
		pcm.encode_u16(index * 2, value & 0xFFFF)
		phase = (phase + phase_increment) & PHASE_MASK
	return pcm


## Sequencia de notas em PCM. Para na primeira duracao 0 (terminador do
## formato): o original desliga o alto-falante e nao agenda a proxima nota.
static func sequence_to_pcm(
	notes: Array,
	sample_rate: int = DEFAULT_SAMPLE_RATE,
	amplitude: int = DEFAULT_AMPLITUDE
) -> PackedByteArray:
	var pcm: PackedByteArray = PackedByteArray()
	for entry_value: Variant in notes:
		if typeof(entry_value) != TYPE_ARRAY:
			continue
		var entry: Array = entry_value as Array
		if entry.size() < 2:
			continue
		var frequency: int = int(entry[0])
		var duration: int = int(entry[1])
		if duration <= 0:
			break
		pcm.append_array(note_to_pcm(frequency, duration, sample_rate, amplitude))
	return pcm


static func is_valid_sequence(notes: Variant) -> bool:
	if typeof(notes) != TYPE_ARRAY:
		return false
	var sequence: Array = notes as Array
	if sequence.is_empty():
		return false
	for entry_value: Variant in sequence:
		if typeof(entry_value) != TYPE_ARRAY:
			return false
		var entry: Array = entry_value as Array
		if entry.size() < 2:
			return false
		var frequency: int = int(entry[0])
		var duration: int = int(entry[1])
		if frequency < 0 or frequency > MAX_FREQUENCY_HZ:
			return false
		if duration <= 0:
			return false
	return true
