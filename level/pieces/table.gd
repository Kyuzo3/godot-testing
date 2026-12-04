@tool
class_name Table
extends StaticBody3D
## A table: a top on four legs. The origin is the floor under its centre. A table taller than the
## player's crouch height (1.0 m) is a hiding place: crouch under it. Valuables go on its top.

## Width (X), height to the top surface (Y) and depth (Z), in metres.
@export var size: Vector3 = Vector3(1.6, 0.8, 0.9):
	set(value):
		size = value
		_apply()
## Material of top and legs; empty keeps the default.
@export var material: Material:
	set(value):
		material = value
		_apply()

const TOP := 0.06
const LEG := 0.08
const LEGS: Array[String] = ["A", "B", "C", "D"]


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD
	_apply()


## Height of the top surface: where valuables stand.
func top_height() -> float:
	return size.y


func _apply() -> void:
	var top_shape := get_node_or_null(^"BodyShape") as CollisionShape3D
	var top_mesh := get_node_or_null(^"TopMesh") as MeshInstance3D
	if top_shape == null or top_mesh == null:
		return
	var top_size := Vector3(size.x, TOP, size.z)
	(top_shape.shape as BoxShape3D).size = top_size
	(top_mesh.mesh as BoxMesh).size = top_size
	top_shape.position = Vector3(0.0, size.y - TOP / 2.0, 0.0)
	top_mesh.position = top_shape.position
	top_mesh.material_override = material
	var leg_size := Vector3(LEG, size.y - TOP, LEG)
	var corners := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	for i in LEGS.size():
		var shape := get_node_or_null("LegShape" + LEGS[i]) as CollisionShape3D
		var mesh := get_node_or_null("LegMesh" + LEGS[i]) as MeshInstance3D
		if shape == null or mesh == null:
			continue
		var c: Vector2 = corners[i]
		var at := Vector3(c.x * (size.x / 2.0 - LEG), leg_size.y / 2.0, c.y * (size.z / 2.0 - LEG))
		(shape.shape as BoxShape3D).size = leg_size
		(mesh.mesh as BoxMesh).size = leg_size
		shape.position = at
		mesh.position = at
		mesh.material_override = material
