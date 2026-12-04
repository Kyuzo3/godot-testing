@tool
class_name LockMarker
extends Control
## Corner brackets drawn around the hero's tracked target. The HUD moves it each frame.

## Length of each bracket arm in pixels.
@export_range(2, 40) var arm: float = 10.0
## Line width in pixels.
@export_range(0.5, 6.0, 0.5) var thickness: float = 2.5
@export var color: Color = Color(1, 0.85, 0.35, 1)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if corner.x <= r.position.x else -1.0
		var sy := 1.0 if corner.y <= r.position.y else -1.0
		draw_line(corner, corner + Vector2(arm * sx, 0), color, thickness, true)
		draw_line(corner, corner + Vector2(0, arm * sy), color, thickness, true)
