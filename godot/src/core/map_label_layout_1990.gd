extends RefCounted

## Layout dos rótulos das arestas no mapa 1990 (`FUN_0000_F31E`, `0xF31E`).
##
## O grafo de `FBF6` chama este validador depois de tentar uma aresta: se os
## rótulos da cidade ou do vizinho não couberem no mapa, a aresta é desfeita
## (`0x0fbf6.c:44-59`). A geometria foi reproduzida byte a byte contra os três
## dumps (`run1/run2/run3`) e está em `reference/1990/README.md` §5.12.
##
## O mapa 320x200 é desenhado rotacionado: o viewport lógico é
## `(73,10)-(180,310)`; cada cidade vira um slot 4x4 em
## `(map.y+71, map.x+8)`. O rótulo é vertical: 7 px (`CROSS`) de largura por
## `largura_small(nome)+1` de altura. As oito direções são tentadas a partir
## de `retry`, com até 8 recuos.
##
## A largura do nome usa a fonte `small` do pack (`fonts.json`): a soma dos
## `step` de cada caractere. A tabela 32..126 está embutida para o núcleo não
## depender do pack; os valores são os do `fonts.json` 1990.

const VIEWPORT: Rect2i = Rect2i(73, 10, 107, 300)
const CROSS: int = 7
const SMALL_FIRST: int = 32
## `step` de cada glifo 32..126 da fonte `small` (caixa alta 5 px + spacing 1).
const SMALL_STEPS: Array[int] = [
	4, 2, 4, 6, 6, 8, 6, 2, 3, 3, 4, 4, 3, 4, 2, 6,
	6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 2, 3, 4, 4, 4, 5,
	5, 5, 5, 5, 5, 5, 5, 5, 5, 4, 5, 5, 5, 6, 6, 5,
	5, 6, 5, 5, 6, 5, 6, 6, 6, 6, 6, 4, 6, 4, 4, 5,
	3, 5, 5, 5, 5, 5, 5, 5, 5, 4, 5, 5, 5, 6, 6, 5,
	5, 6, 5, 5, 6, 5, 6, 6, 6, 6, 6, 4, 2, 4, 5,
]
const DIRECTIONS: Array[Vector2i] = [
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(-1, 1),
	Vector2i(-1, -1),
	Vector2i(1, 1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0),
]

var _slots: Array[Rect2i] = []
var _widths: Array[int] = []


## Configura os slots/rotulos a partir das cidades do pack 1990
## (`name` + `map.x`/`map.y`). Devolve `false` se a lista estiver vazia.
func configure(cities: Array) -> bool:
	_slots.clear()
	_widths.clear()
	for city_value: Variant in cities:
		if typeof(city_value) != TYPE_DICTIONARY:
			_slots.clear()
			_widths.clear()
			return false
		var city: Dictionary = city_value as Dictionary
		var map_value: Variant = city.get("map", null)
		if typeof(map_value) != TYPE_DICTIONARY:
			_slots.clear()
			_widths.clear()
			return false
		var map: Dictionary = map_value as Dictionary
		if not map.has("x") or not map.has("y"):
			_slots.clear()
			_widths.clear()
			return false
		var map_x: int = int(map.get("x", 0))
		var map_y: int = int(map.get("y", 0))
		_slots.append(Rect2i(map_y + 71, map_x + 8, 4, 4))
		_widths.append(city_name_width(str(city.get("name", ""))))
	return not _slots.is_empty()


## Largura do nome na fonte `small` (soma dos `step`; caractere fora da
## tabela contribui zero, como o `FUN_0000_0069` do original).
static func city_name_width(name: String) -> int:
	var total: int = 0
	for index: int in range(name.length()):
		var code: int = name.unicode_at(index) - SMALL_FIRST
		if code >= 0 and code < SMALL_STEPS.size():
			total += SMALL_STEPS[code]
	return total


## `true` se a cidade e os vizinhos (na ordem do grafo) cabem no mapa.
## `neighbors` são índices na mesma lista de `configure`; a cidade entra como
## o primeiro rótulo, como `FUN_0000_F31E` faz do nó 0..grau.
func fits(city: int, neighbors: Array) -> bool:
	if _slots.is_empty():
		return true
	if city < 0 or city >= _slots.size():
		return false
	var order: Array[int] = [city]
	for neighbor_value: Variant in neighbors:
		var neighbor: int = int(neighbor_value)
		if neighbor < 0 or neighbor >= _slots.size():
			return false
		order.append(neighbor)
	for retry: int in range(8):
		var placed: Array[Rect2i] = []
		var ok: bool = true
		for position: int in range(order.size()):
			var city_index: int = order[position]
			var long_size: int = _widths[city_index] + 1
			var found: bool = false
			for step: int in range(8):
				var direction: Vector2i = DIRECTIONS[(retry + step) % 8]
				var rect: Rect2i = _label(_slots[city_index], direction, long_size)
				if not _inside_viewport(rect):
					continue
				var collision: bool = false
				for other_position: int in range(order.size()):
					if other_position == position:
						continue
					var other_slot: Rect2i = _slots[order[other_position]]
					var expanded: Rect2i = Rect2i(
						other_slot.position - Vector2i(2, 2),
						other_slot.size + Vector2i(4, 4)
					)
					if _overlaps(rect, expanded):
						collision = true
						break
				if collision:
					continue
				for placed_index: int in range(placed.size()):
					if _overlaps(rect, placed[placed_index]):
						collision = true
						break
				if collision:
					continue
				placed.append(rect)
				found = true
				break
			if not found:
				ok = false
				break
		if ok:
			return true
	return false


## Canto externo do slot na direção `direction` (pseudocódigo de §4 do
## relatório): o rótulo cresce para fora do slot, com `CROSS` de largura.
static func _label(slot: Rect2i, direction: Vector2i, long_size: int) -> Rect2i:
	var y1: int
	if direction.y < 0:
		y1 = slot.position.y - 1
	elif direction.y == 0:
		y1 = slot.position.y + (long_size >> 1) + 2
	else:
		y1 = slot.position.y + slot.size.y + long_size + 1
	var x1: int
	if direction.x < 0:
		x1 = slot.position.x - 1
	elif direction.x == 0:
		x1 = slot.position.x + (CROSS >> 1) + 2
	else:
		x1 = slot.position.x + slot.size.x + CROSS + 1
	return Rect2i(x1 - CROSS, y1 - long_size, CROSS, long_size)


## Interseção estrita de `FUN_0000_1679`: encostar na borda não conta.
static func _overlaps(a: Rect2i, b: Rect2i) -> bool:
	var top: int = maxi(a.position.y, b.position.y)
	var bottom: int = mini(a.position.y + a.size.y, b.position.y + b.size.y)
	if top >= bottom:
		return false
	var left: int = maxi(a.position.x, b.position.x)
	var right: int = mini(a.position.x + a.size.x, b.position.x + b.size.x)
	return left < right


## Contenção total no viewport (o `memcmp` de `FUN_1000_51B6` contra a
## interseção com `DS:0x184A..0x1851`).
static func _inside_viewport(rect: Rect2i) -> bool:
	return (
		rect.position.x >= VIEWPORT.position.x
		and rect.position.y >= VIEWPORT.position.y
		and rect.position.x + rect.size.x <= VIEWPORT.position.x + VIEWPORT.size.x
		and rect.position.y + rect.size.y <= VIEWPORT.position.y + VIEWPORT.size.y
	)
