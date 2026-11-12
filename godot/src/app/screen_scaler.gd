extends RefCounted

## Integer scaling helper for the 320x200 internal screen. Kept outside the
## scene so the tests can validate the layout math headlessly.

const BASE_WIDTH: int = 320
const BASE_HEIGHT: int = 200


static func integer_scale(
	available: Vector2i, base: Vector2i = Vector2i(BASE_WIDTH, BASE_HEIGHT)
) -> int:
	if base.x <= 0 or base.y <= 0:
		return 1
	var horizontal: int = floori(float(available.x) / float(base.x))
	var vertical: int = floori(float(available.y) / float(base.y))
	return maxi(1, mini(horizontal, vertical))


## Rect (position and size) of the centered, integer-scaled screen.
static func fit_rect(
	available: Vector2i, base: Vector2i = Vector2i(BASE_WIDTH, BASE_HEIGHT)
) -> Rect2:
	var scale_factor: int = integer_scale(available, base)
	var displayed: Vector2 = Vector2(base) * float(scale_factor)
	var centered: Vector2 = ((Vector2(available) - displayed) * 0.5).floor()
	return Rect2(centered, displayed)
