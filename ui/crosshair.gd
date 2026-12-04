class_name Crosshair
extends Control
## The small mark at the centre of the screen. Its look says what the player is aiming at.

enum Mode { NONE, GRAB, INTERACT, HOLDING, DRIVING }

## Colour of the plain dot, the grab ring, the interact ring, a held item and a driven cart.
@export var colors: Array[Color] = [Color(1, 1, 1, 0.75), Color(1, 0.85, 0.35, 1), Color(0.45, 0.9, 1, 1), Color(1, 0.6, 0.25, 1), Color(0.3, 1, 0.75, 1)]
## Radius of the dot and of the rings, in pixels.
@export_range(1.0, 10.0, 0.5) var dot_radius: float = 2.5
@export_range(4.0, 40.0, 0.5) var ring_radius: float = 11.0

var mode: Mode = Mode.NONE


func set_mode(m: Mode) -> void:
	if m == mode:
		return
	mode = m
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var color: Color = colors[mode] if mode < colors.size() else Color.WHITE
	draw_circle(c, dot_radius, color)
	match mode:
		Mode.GRAB, Mode.HOLDING, Mode.DRIVING:
			draw_arc(c, ring_radius, 0.0, TAU, 32, color, 2.0, true)
		Mode.INTERACT:
			var r := ring_radius
			draw_polyline(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0), c + Vector2(0, -r)]), color, 2.0, true)
