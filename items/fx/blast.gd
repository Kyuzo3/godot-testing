class_name Blast
extends Node3D
## A glowing sphere that grows to a radius and fades: the look of an item explosion. No damage.

## Seconds from spawn to gone.
@export_range(0.05, 3.0, 0.05) var lifetime: float = 0.35

## Shown for another machine's item (Net.show_copy). A blast never deals damage either way.
var is_copy: bool = false

@onready var sphere: MeshInstance3D = $Sphere


## Shows a blast of `radius` meters at `at` in `color`, under `parent`, and on the other machines.
## Only the item owner's machine calls this (items run there), so every machine sees it once.
static func spawn(scene: PackedScene, parent: Node, at: Vector3, radius: float, color: Color) -> void:
	if scene == null or parent == null:
		return
	var blast := scene.instantiate() as Blast
	parent.add_child(blast)
	blast.global_position = at
	blast.play(radius, color)
	Net.show_copy(scene.resource_path, Transform3D(Basis(), at), &"play", [radius, color])


func play(radius: float, color: Color) -> void:
	var mat := (sphere.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color, 0.45)
	mat.emission = color
	sphere.material_override = mat
	scale = Vector3.ONE * 0.1
	var tween := create_tween().set_parallel()
	tween.tween_property(self, ^"scale", Vector3.ONE * radius, lifetime).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, ^"albedo_color:a", 0.0, lifetime)
	tween.chain().tween_callback(queue_free)
