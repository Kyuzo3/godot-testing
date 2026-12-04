class_name Debris
extends Node2D
## Four brick chunks flying out of a broken brick. Visual only.

const LIFE := 1.2
const GRAVITY := 900.0

var _age: float = 0.0
var _pieces: Array[Vector2] = []
var _speeds: Array[Vector2] = []


func _init(at: Vector2) -> void:
	position = at
	z_index = 5
	for dir in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, -0.6), Vector2(1, -0.6)]:
		_pieces.append(Vector2.ZERO)
		_speeds.append(Vector2(dir.x * 60.0, dir.y * 320.0))


func _process(delta: float) -> void:
	_age += delta
	for i in _pieces.size():
		_speeds[i].y += GRAVITY * delta
		_pieces[i] += _speeds[i] * delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	for piece in _pieces:
		draw_rect(Rect2(piece - Vector2(3, 3), Vector2(6, 6)), Tiles.BRICK)
		draw_rect(Rect2(piece - Vector2(3, 3), Vector2(6, 1)), Tiles.MORTAR)
