class_name BlastFlash
extends Node3D
## A short flash that shows where an area hit landed and how big it was. Visual only: the hit itself is
## Monster.blast(). The mesh is authored at radius 1 and scaled to the blast radius.

## Seconds the flash takes to fade.
@export_range(0.05, 3.0, 0.05) var fade_time: float = 0.35

@onready var mesh: MeshInstance3D = $Mesh


func play(point: Vector3, radius: float) -> void:
	global_position = point
	scale = Vector3.ONE * maxf(radius, 0.3) * 0.6
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", Vector3.ONE * maxf(radius, 0.3), fade_time).set_ease(Tween.EASE_OUT)
	tween.tween_property(mesh, "transparency", 1.0, fade_time)
	tween.chain().tween_callback(queue_free)
