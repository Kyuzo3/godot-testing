class_name TargetDummy
extends Actor
## A monster that stands still. Scenarios spawn it to test attacks, items and rewards.

## Meters per second squared pulling it down.
@export_range(0, 100) var gravity: float = 20.0


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = move_toward(velocity.x, 0.0, gravity * delta)
	velocity.z = move_toward(velocity.z, 0.0, gravity * delta)
	move_and_slide()
