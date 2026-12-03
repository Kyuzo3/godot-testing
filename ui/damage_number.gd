class_name DamageNumber
extends Label
## A number that floats up from where a hit landed and fades. Follows its 3D point on screen.

var world_position: Vector3
var camera: Camera3D
var lifetime: float = 1.0
var rise_speed: float = 60.0
var offset: Vector2 = Vector2.ZERO
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age >= lifetime or not is_instance_valid(camera):
		queue_free()
		return
	if camera.is_position_behind(world_position):
		visible = false
		return
	visible = true
	offset.y -= rise_speed * delta
	position = camera.unproject_position(world_position) + offset - size / 2.0
	# Fully visible for the first 60% of its life, then fades out.
	modulate.a = clampf(1.0 - (_age / lifetime - 0.6) / 0.4, 0.0, 1.0)
