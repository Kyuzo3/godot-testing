@tool
class_name DoorFrame
extends Node3D
## A stretch of wall with an opening in it: a doorway (put a level/door.tscn in it) or a wide arch.
## The origin is the wall's centre line at floor height; the wall runs along local X, its faces
## look along ±Z. LeftWall, RightWall and Lintel are wall pieces sized from the numbers below.

## Length of the whole wall stretch along X.
@export_range(0.5, 40.0, 0.05) var length: float = 4.0:
	set(value):
		length = value
		_apply()
## Wall height.
@export_range(0.5, 12.0, 0.05) var height: float = 3.6:
	set(value):
		height = value
		_apply()
## Wall thickness.
@export_range(0.05, 1.0, 0.05) var thickness: float = 0.3:
	set(value):
		thickness = value
		_apply()
## Width of the opening.
@export_range(0.5, 10.0, 0.05) var opening_width: float = 1.5:
	set(value):
		opening_width = value
		_apply()
## Height of the opening.
@export_range(0.5, 12.0, 0.05) var opening_height: float = 2.3:
	set(value):
		opening_height = value
		_apply()
## Centre of the opening along X, from the wall's centre.
@export var opening_offset: float = 0.0:
	set(value):
		opening_offset = value
		_apply()
## Wall material; empty keeps the wall piece's own.
@export var material: Material:
	set(value):
		material = value
		_apply()


func _ready() -> void:
	_apply()


func _apply() -> void:
	var left := get_node_or_null(^"LeftWall") as BoxPiece
	var right := get_node_or_null(^"RightWall") as BoxPiece
	var lintel := get_node_or_null(^"Lintel") as BoxPiece
	if left == null or right == null or lintel == null:
		return
	var half := length / 2.0
	var o0 := opening_offset - opening_width / 2.0
	var o1 := opening_offset + opening_width / 2.0
	_place(left, -half, o0, 0.0, height)
	_place(right, o1, half, 0.0, height)
	_place(lintel, o0, o1, opening_height, height)


func _place(piece: BoxPiece, x0: float, x1: float, y0: float, y1: float) -> void:
	# An unused part (an opening at the wall's end, an arch as tall as the wall) shrinks to a
	# hidden sliver at the opening's edge, so it never blocks the opening or the navmesh.
	var used := x1 - x0 > 0.01 and y1 - y0 > 0.01
	piece.visible = used
	(piece.get_node(^"BodyShape") as CollisionShape3D).disabled = not used
	if material != null:
		piece.material = material
	piece.position = Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, 0.0)
	piece.size = Vector3(maxf(x1 - x0, 0.01), maxf(y1 - y0, 0.01), thickness if used else 0.01)
