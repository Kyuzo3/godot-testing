@tool
class_name Crosshair
extends Control
## Four short ticks and a dot at the center of the screen. Turns the locked color when the hero tracks a target.

## Length of each tick in pixels.
@export_range(1, 40) var tick_length: float = 8.0
## Gap from the center to each tick in pixels.
@export_range(0, 40) var gap: float = 6.0
## Line width in pixels.
@export_range(0.5, 6.0, 0.5) var thickness: float = 2.0
@export var idle_color: Color = Color(1, 1, 1, 0.75)
@export var locked_color: Color = Color(1, 0.85, 0.35, 1)

var locked: bool = false:
	set(value):
		locked = value
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var color := locked_color if locked else idle_color
	for dir: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(c + dir * gap, c + dir * (gap + tick_length), color, thickness, true)
	draw_circle(c, thickness, color)
