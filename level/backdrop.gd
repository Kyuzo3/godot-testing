@tool
class_name Backdrop
extends Node2D
## Distant hills and clouds behind the level. Placed inside a Parallax2D so they scroll slower.

## How far the hills and clouds reach, in pixels. Set it to about the level width.
@export var width: float = 3392.0:
	set(value):
		width = value
		queue_redraw()
## Where the ground line is, in pixels from the top.
@export var height: float = 224.0:
	set(value):
		height = value
		queue_redraw()


func _draw() -> void:
	var far := Color("9fd3a8")
	var near := Color("7cc48a")
	var x := -64.0
	var i := 0
	while x < width:
		var w := 96.0 + float((i * 37) % 64)
		var h := 40.0 + float((i * 53) % 48)
		_hill(Vector2(x, height - 32.0), w, h, far)
		x += w * 0.7
		i += 1
	x = 20.0
	i = 0
	while x < width:
		var w := 60.0 + float((i * 29) % 40)
		_hill(Vector2(x, height - 32.0), w, 24.0 + float((i * 17) % 20), near)
		x += w + 80.0 + float((i * 41) % 90)
		i += 1
	x = 40.0
	i = 0
	while x < width:
		_cloud(Vector2(x, 24.0 + float((i * 23) % 50)))
		x += 140.0 + float((i * 61) % 120)
		i += 1


func _hill(base_left: Vector2, w: float, h: float, color: Color) -> void:
	var points := PackedVector2Array()
	for s in 13:
		var t := float(s) / 12.0
		points.append(base_left + Vector2(t * w, -sin(t * PI) * h))
	draw_colored_polygon(points, color)


func _cloud(at: Vector2) -> void:
	var white := Color(1, 1, 1, 0.9)
	draw_circle(at, 9.0, white)
	draw_circle(at + Vector2(10, -4), 11.0, white)
	draw_circle(at + Vector2(22, 0), 8.0, white)
	draw_rect(Rect2(at + Vector2(0, 0), Vector2(22, 8)), white)
