extends Control

## Placeholder screen drawn with our own shapes and colors. It deliberately
## contains no original game art, text or binaries.

const BACKGROUND: Color = Color(0.02, 0.02, 0.08, 1.0)
const FRAME: Color = Color(0.16, 0.32, 0.55, 1.0)
const BLOCK: Color = Color(0.10, 0.24, 0.48, 1.0)
const ACCENT: Color = Color(0.95, 0.72, 0.15, 1.0)
const FOREGROUND: Color = Color(0.88, 0.93, 1.0, 1.0)
const MUTED: Color = Color(0.55, 0.66, 0.82, 1.0)

var press_count: int = 0
var last_action: StringName = &""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)
	queue_redraw()


func trigger(action: StringName) -> void:
	press_count += 1
	last_action = action
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND, true)

	# Own abstract skyline: block shapes, no game assets.
	draw_rect(Rect2(24.0, 92.0, 38.0, 96.0), BLOCK, true)
	draw_rect(Rect2(70.0, 60.0, 46.0, 128.0), BLOCK, true)
	draw_rect(Rect2(124.0, 108.0, 30.0, 80.0), BLOCK, true)
	draw_rect(Rect2(162.0, 74.0, 52.0, 114.0), BLOCK, true)
	draw_rect(Rect2(222.0, 120.0, 34.0, 68.0), BLOCK, true)
	draw_rect(Rect2(264.0, 96.0, 32.0, 92.0), BLOCK, true)

	# Accent band and a simple round marker.
	draw_rect(Rect2(24.0, 186.0, 272.0, 2.0), ACCENT, true)
	draw_circle(Vector2(288.0, 48.0), 14.0, ACCENT, true)

	# Frame.
	draw_rect(Rect2(1.0, 1.0, size.x - 2.0, size.y - 2.0), FRAME, false, 2.0)

	var font: Font = ThemeDB.fallback_font
	draw_string(
		font,
		Vector2(12.0, 24.0),
		"CARMEN / F3 PLACEHOLDER",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		12,
		FOREGROUND
	)
	draw_string(
		font,
		Vector2(12.0, 38.0),
		"320x200 | nearest | escala inteira",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		9,
		MUTED
	)
	draw_string(
		font,
		Vector2(12.0, 196.0),
		"Tecla ou toque: %d" % press_count,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		9,
		FOREGROUND
	)
