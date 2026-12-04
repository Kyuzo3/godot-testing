@tool
class_name Shelf
extends StaticBody3D
## Open shelving: a back, two sides and four boards (floor board, two middle, top). The origin is
## the floor under its centre; the open front faces +Z. Small valuables go on the boards.

## Width (X), height (Y) and depth (Z), in metres.
@export var size: Vector3 = Vector3(1.6, 1.9, 0.45):
	set(value):
		size = value
		_apply()
## Material; empty keeps the default.
@export var material: Material:
	set(value):
		material = value
		_apply()

const PLANK := 0.04
const BOARDS := 4


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD
	_apply()


## Height of the top surface of board `i` (0 is the floor board, BOARDS - 1 the top).
func board_height(i: int) -> float:
	return 0.08 + (size.y - 0.08) * float(i) / float(BOARDS - 1)


func _apply() -> void:
	if get_node_or_null(^"BackShape") == null:
		return
	_part("Back", Vector3(size.x, size.y, PLANK), Vector3(0.0, size.y / 2.0, -size.z / 2.0 + PLANK / 2.0))
	_part("SideL", Vector3(PLANK, size.y, size.z), Vector3(-size.x / 2.0 + PLANK / 2.0, size.y / 2.0, 0.0))
	_part("SideR", Vector3(PLANK, size.y, size.z), Vector3(size.x / 2.0 - PLANK / 2.0, size.y / 2.0, 0.0))
	for i in BOARDS:
		_part("Board%d" % i, Vector3(size.x - 2.0 * PLANK, PLANK, size.z - PLANK), Vector3(0.0, board_height(i) - PLANK / 2.0, PLANK / 2.0))


func _part(part: String, part_size: Vector3, at: Vector3) -> void:
	var shape := get_node_or_null(part + "Shape") as CollisionShape3D
	var mesh := get_node_or_null(part + "Mesh") as MeshInstance3D
	if shape == null or mesh == null:
		return
	var box := BoxShape3D.new()
	box.size = part_size
	shape.shape = box
	var m := BoxMesh.new()
	m.size = part_size
	mesh.mesh = m
	shape.position = at
	mesh.position = at
	mesh.material_override = material
