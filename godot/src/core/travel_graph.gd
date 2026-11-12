extends RefCounted

## Grafo de viagens do original (`build_travel_graph`, 0x10a7c;
## `city_within_hops`, 0x10b01). É construído uma vez por sessão, antes do
## sign-on, e reutilizado entre casos; os draws vêm do LCG único da sessão.

const RngBaseScript = preload("res://src/core/rng_base.gd")

const MAX_NEIGHBORS: int = 4
const MAX_HOPS: int = 4


static func build(rng: RngBaseScript, city_count: int) -> Array:
	var adjacency: Array = []
	var counts: Array[int] = []
	for index: int in range(city_count):
		adjacency.append([])
		counts.append(0)
	if city_count <= 0:
		return adjacency
	for level: int in range(1, MAX_NEIGHBORS + 1):
		for city: int in range(city_count):
			if counts[city] >= level:
				continue
			var draw: int = rng.next_int(0, city_count - 1)
			var start: int = city
			for _step: int in range(draw + 1):
				start = (start + 1) % city_count
			var candidate: int = start
			while true:
				if not within_hops(adjacency, candidate, city, MAX_HOPS) and counts[candidate] < level:
					(adjacency[city] as Array).append(candidate)
					counts[city] += 1
					(adjacency[candidate] as Array).append(city)
					counts[candidate] += 1
					break
				candidate = (candidate + 1) % city_count
				if candidate == start:
					break
	return adjacency


static func within_hops(adjacency: Array, candidate: int, source: int, hops: int) -> bool:
	if candidate == source:
		return true
	if hops <= 0:
		return false
	if candidate < 0 or candidate >= adjacency.size():
		return false
	var neighbors: Array = adjacency[candidate] as Array
	for value: Variant in neighbors:
		if within_hops(adjacency, int(value), source, hops - 1):
			return true
	return false
