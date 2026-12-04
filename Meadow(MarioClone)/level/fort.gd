@tool
class_name Fort
extends Node2D
## The small stone fort at the end of the level. The hero walks in through its door.
## The origin is the fort's bottom-left corner.

const WIDTH := 5 * 16
const HEIGHT := 5 * 16

var door_x: float:
	get:
		return global_position.x + WIDTH * 0.5

var _flag_up: float = 0.0
var _raising: bool = false


func raise_flag() -> void:
	_raising = true
	Log.info("fort", "flag raised")


func _process(delta: float) -> void:
	if _raising and _flag_up < 1.0:
		_flag_up = minf(_flag_up + delta, 1.0)
		queue_redraw()


func _draw() -> void:
	var stone := Color("a39a8c")
	var dark := Color("6d655a")
	var light := Color("c9c1b3")
	# Lower wall and upper tower.
	draw_rect(Rect2(0, -48, WIDTH, 48), stone)
	draw_rect(Rect2(16, -80, 48, 32), stone)
	# Battlements.
	for i in 5:
		draw_rect(Rect2(i * 16 + 2, -54, 10, 6), stone)
	for i in 3:
		draw_rect(Rect2(16 + i * 16 + 2, -86, 10, 6), stone)
	# Stone lines.
	for row in range(1, 6):
		draw_line(Vector2(0, -row * 8), Vector2(WIDTH, -row * 8), dark)
	draw_rect(Rect2(0, -48, WIDTH, 1), light)
	# Window and door.
	draw_rect(Rect2(36, -72, 8, 10), Color("2b2a33"))
	draw_rect(Rect2(32, -22, 16, 22), Color("2b2a33"))
	draw_circle(Vector2(40, -22), 8.0, Color("2b2a33"))
	# Flag on the tower.
	var pole_top := -86.0 - 18.0
	draw_line(Vector2(40, -86), Vector2(40, pole_top), Color("e8eef2"))
	if _flag_up > 0.0:
		var y := -86.0 - 12.0 * _flag_up
		draw_colored_polygon(PackedVector2Array([Vector2(40, y - 5), Vector2(50, y - 2.5), Vector2(40, y)]), Color("f08a3c"))
