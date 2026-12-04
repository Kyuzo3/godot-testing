class_name Tracer
extends Node3D
## A thin streak from a shot's start to where it landed. Visual only. The streak is 1 m long along -Z
## and is stretched to the shot's length.

## Seconds the streak takes to fade.
@export_range(0.02, 1.0, 0.01) var fade_time: float = 0.15

## Shown for another machine's shot (Net.show_copy). A tracer never deals damage either way.
var is_copy: bool = false

@onready var stretch: Node3D = $Stretch
@onready var streak: MeshInstance3D = $Stretch/Streak


func play(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.01:
		queue_free()
		return
	global_position = from
	look_at(to, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT)
	stretch.scale = Vector3(1.0, 1.0, length)
	var tween := create_tween()
	tween.tween_property(streak, "transparency", 1.0, fade_time)
	tween.tween_callback(queue_free)
