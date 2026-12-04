class_name Zap
extends Node3D
## A thin glowing bolt between two points that flickers out: the look of chain lightning. No damage.

## Seconds from spawn to gone.
@export_range(0.05, 2.0, 0.05) var lifetime: float = 0.2

## Shown for another machine's item (Net.show_copy). A zap never deals damage either way.
var is_copy: bool = false

@onready var bolt: MeshInstance3D = $Bolt


## Shows a zap here and on the other machines. Only the item owner's machine calls this.
static func spawn(scene: PackedScene, parent: Node, from: Vector3, to: Vector3, color: Color) -> void:
	if scene == null or parent == null or from.is_equal_approx(to):
		return
	var zap := scene.instantiate() as Zap
	parent.add_child(zap)
	zap.play(from, to, color)
	Net.show_copy(scene.resource_path, Transform3D(Basis(), from), &"play", [from, to, color])


func play(from: Vector3, to: Vector3, color: Color) -> void:
	global_position = (from + to) / 2.0
	look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	bolt.scale = Vector3(1, 1, from.distance_to(to))
	var mat := (bolt.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.emission = color
	mat.albedo_color = color
	bolt.material_override = mat
	get_tree().create_timer(lifetime).timeout.connect(queue_free)
