class_name DebrisShard
extends RigidBody3D
## One piece of a broken valuable. Not grabbable and touches only the world, so it never blocks
## the beam, the interact ray or discovery. It fades out and frees itself after `lifetime`.

## Seconds before the piece is gone.
@export_range(0.5, 20.0, 0.1) var lifetime: float = 3.0
## Seconds of fading at the end of its life.
@export_range(0.0, 5.0, 0.1) var fade_time: float = 0.8
## Piece size as a share of the broken item's radius.
@export_range(0.05, 1.0, 0.01) var size_share: float = 0.22

@onready var mesh: MeshInstance3D = $Mesh
var _material: StandardMaterial3D


func _ready() -> void:
	add_to_group(&"debris")
	collision_layer = 0
	collision_mask = Layers.WORLD
	var timer := get_tree().create_timer(lifetime, false, true)
	timer.timeout.connect(queue_free)
	if fade_time > 0.0:
		get_tree().create_timer(maxf(lifetime - fade_time, 0.0), false, true).timeout.connect(_fade)


## Sets the piece flying, coloured like what broke, scaled to its size.
func launch(velocity: Vector3, color: Color, item_radius: float) -> void:
	linear_velocity = velocity
	angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	var s := clampf(item_radius * size_share * randf_range(0.6, 1.3), 0.02, 0.35)
	# Bodies must not be scaled: size the mesh and give the piece its own box.
	var k := s / 0.1
	mesh.scale = Vector3.ONE * k
	var shape_node := $BodyShape as CollisionShape3D
	var box := (shape_node.shape as BoxShape3D).duplicate() as BoxShape3D
	box.size *= k
	shape_node.shape = box
	_material = StandardMaterial3D.new()
	_material.albedo_color = color
	_material.roughness = 0.5
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = _material


func _fade() -> void:
	if _material == null:
		return
	var tween := create_tween()
	tween.tween_property(_material, "albedo_color:a", 0.0, fade_time)
