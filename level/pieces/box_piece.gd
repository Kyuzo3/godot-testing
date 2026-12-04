@tool
class_name BoxPiece
extends StaticBody3D
## A solid box of level geometry (wall, floor tile, ceiling, counter) on the WORLD layer.
## Its BodyShape and Mesh follow `size`, so a designer resizes it in the Inspector instead of
## scaling it (scaled collision shapes misbehave). The origin is the box's centre.

## Size of the box in metres.
@export var size: Vector3 = Vector3(4.0, 3.6, 0.3):
	set(value):
		size = value
		_apply()
## Surface material; empty keeps the piece's own.
@export var material: Material:
	set(value):
		material = value
		_apply()


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD
	_apply()


func _apply() -> void:
	var body := get_node_or_null(^"BodyShape") as CollisionShape3D
	var mesh := get_node_or_null(^"Mesh") as MeshInstance3D
	if body == null or mesh == null:
		return
	(body.shape as BoxShape3D).size = size
	(mesh.mesh as BoxMesh).size = size
	if material != null:
		mesh.material_override = material
