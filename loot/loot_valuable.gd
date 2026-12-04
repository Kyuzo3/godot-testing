class_name LootValuable
extends Valuable
## A valuable placed by the spawner or by hand. Its value rolls in [value_min, value_max] when it
## enters the level, rounded to `value_step`, and it bursts into debris when it breaks.
## Durability (REFERENCE §3.5) is `impact_rules`: core/impact_rules.tres (Default) or
## core/durability/weak_plus_plus.tres, weak.tres, strong.tres.

@export_group("Value")
## Lowest value it can roll.
@export_range(0, 100000, 50) var value_min: int = 500
## Highest value it can roll.
@export_range(0, 100000, 50) var value_max: int = 600
## The rolled value is rounded to this step.
@export_range(1, 1000, 1) var value_step: int = 100

@export_group("Break")
## The debris scene thrown out when it breaks.
@export var debris_scene: PackedScene = preload("res://loot/debris_shard.tscn")
## How many pieces fly out.
@export_range(0, 40, 1) var debris_count: int = 10
## Launch speed of the pieces in m/s.
@export_range(0.0, 15.0, 0.1) var debris_speed: float = 3.5

var _rolled: bool = false


func _ready() -> void:
	if not _rolled:
		roll_value(null)
	super._ready()
	broke.connect(_burst)


## Picks the starting value (REFERENCE §3.1: uniform in the range, rounded to $100).
## The spawner calls it before the valuable enters the tree; otherwise _ready does. `rng` may be null.
func roll_value(rng: RandomNumberGenerator) -> int:
	var lo := mini(value_min, value_max)
	var hi := maxi(value_min, value_max)
	var raw := rng.randi_range(lo, hi) if rng != null else randi_range(lo, hi)
	set_base_value(clampi(roundi(float(raw) / value_step) * value_step, lo, hi))
	_rolled = true
	return base_value


func _burst() -> void:
	if debris_scene == null or debris_count <= 0:
		return
	var parent := get_parent()
	if parent == null:
		return
	var color := _main_color()
	var extent := _rough_radius()
	for i in debris_count:
		var piece := debris_scene.instantiate() as Node3D
		var dir := Vector3(randf_range(-1, 1), randf_range(0.3, 1.2), randf_range(-1, 1)).normalized()
		piece.position = parent.to_local(global_position + dir * extent * 0.5) if parent is Node3D else global_position
		parent.add_child(piece)
		if piece.has_method(&"launch"):
			piece.call(&"launch", dir * debris_speed * randf_range(0.6, 1.2), color, extent)
	Log.info("loot", "%s shattered into %d pieces" % [display_name, debris_count])


## The albedo of the first mesh, so the debris looks like what broke.
func _main_color() -> Color:
	for child in get_children():
		var mesh := child as MeshInstance3D
		if mesh == null:
			continue
		var mat := mesh.get_active_material(0) as StandardMaterial3D
		if mat != null:
			return mat.albedo_color
	return Color(0.7, 0.7, 0.7)


func _rough_radius() -> float:
	var shape_node := get_node_or_null(^"BodyShape") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return 0.3
	var aabb := shape_node.shape.get_debug_mesh().get_aabb()
	return clampf(aabb.size.length() * 0.5, 0.05, 1.5)
