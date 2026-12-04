class_name EngiBoltTracer
extends Node3D
## A sentry bolt's beam, shown on the machines that do not own the sentry (Net.show_copy).
## Its Beam is a unit-length mesh along -Z, stretched from the muzzle to the hit point. Show only.

## A copy of another machine's bolt. Set by Net.show_copy.
var is_copy: bool = false


func setup(from: Vector3, to: Vector3, seconds: float) -> void:
	var length := from.distance_to(to)
	if length < 0.05 or seconds <= 0.0:
		queue_free()
		return
	var direction := (to - from) / length
	global_transform = Transform3D(Basis.looking_at(direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT), from)
	scale = Vector3(1.0, 1.0, length)
	get_tree().create_timer(seconds, false, true).timeout.connect(queue_free)
