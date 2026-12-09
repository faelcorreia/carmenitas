extends RefCounted

## Grafo de viagens do original (`build_travel_graph`, 0x10a7c;
## `city_within_hops`, 0x10b01). É construído uma vez por sessão, antes do
## sign-on, e reutilizado entre casos; os draws vêm do LCG único da sessão.

const RngBaseScript = preload("res://src/core/rng_base.gd")
const MapLabelLayout1990Script = preload("res://src/core/map_label_layout_1990.gd")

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


## Grafo de viagem 1990 (`FUN_0000_FBF6`, `0xFBF6`), separado do 1986.
##
## Duas diferenças provadas: o draw e' `rng(0x36AA)` = `next_int(0, count)`
## (0..30 para 30 cidades, nao 0..29) e o no' escolhido anda `draw` passos a
## partir da propria cidade (`draw + 1` no 1986). A aceitacao usa a mesma
## checagem de alcance `within_hops(..., 4)` e o filtro de layout de
## `FUN_0000_F31E`: quando `cities` traz `map.x/map.y`, o
## `MapLabelLayout1990` testa os rótulos da cidade e do vizinho e desfaz a
## aresta se algum não couber (`0x0fbf6.c:44-59`). A regra foi reproduzida
## byte a byte nos três dumps (`GRAPH_1990_A/B/C`) e rejeita ~0,2% dos seeds
## de `INT 1A` (ver `reference/1990/README.md` §5.12). Sem `map` (testes
## sintéticos), o filtro fica desligado.
static func build_1990(
	rng: RngBaseScript, city_count: int, cities: Array = []
) -> Array:
	var adjacency: Array = []
	var counts: Array[int] = []
	for index: int in range(city_count):
		adjacency.append([])
		counts.append(0)
	if city_count <= 0:
		return adjacency
	# `FUN_0000_F31E`: o layout dos rótulos no mapa 300x107 filtra a aresta.
	# Sem as cidades/fonte (testes sintéticos), o filtro fica desligado.
	var label_layout: MapLabelLayout1990Script = null
	if cities.size() == city_count:
		var candidate_layout: MapLabelLayout1990Script = (
			MapLabelLayout1990Script.new()
		)
		if candidate_layout.configure(cities):
			label_layout = candidate_layout
	for level: int in range(1, MAX_NEIGHBORS + 1):
		for city: int in range(city_count):
			if counts[city] >= level:
				continue
			var draw: int = rng.next_int(0, city_count)
			var candidate: int = city
			for _step: int in range(draw):
				candidate = (candidate + 1) % city_count
			var start: int = candidate
			while true:
				if (
					counts[candidate] < level
					and not within_hops(adjacency, candidate, city, MAX_HOPS)
				):
					(adjacency[city] as Array).append(candidate)
					counts[city] += 1
					(adjacency[candidate] as Array).append(city)
					counts[candidate] += 1
					var accepted: bool = true
					if label_layout != null:
						accepted = label_layout.fits(city, adjacency[city])
						if accepted:
							accepted = label_layout.fits(
								candidate, adjacency[candidate]
							)
					if accepted:
						break
					(adjacency[city] as Array).pop_back()
					counts[city] -= 1
					(adjacency[candidate] as Array).pop_back()
					counts[candidate] -= 1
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
