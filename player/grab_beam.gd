class_name GrabBeam
extends Node3D
## The player's beam. Hold `grab` while aiming at a Grabbable to hold it in front of the camera.
## The wheel moves it nearer or farther, R + mouse turns it, letting go keeps its speed (a throw).
## It lets go by itself when the item is stuck far from where it should be, or breaks.
## Lives under the camera, so its -Z is where the player looks.

signal grabbed(item: Grabbable)
signal released(item: Grabbable)

@export var tuning: PlayerTuning

var held: Grabbable = null
var hold_distance: float = 2.0
var rotating: bool = false
var _wait_for_button_up: bool = false
## Held orientation relative to the camera.
var _relative_basis: Basis


func player() -> Node:
	return owner


func _physics_process(_delta: float) -> void:
	if held != null and not is_instance_valid(held):
		held = null
	if not Input.is_action_pressed(&"grab"):
		_wait_for_button_up = false
	if Input.is_action_pressed(&"grab"):
		if held == null and not _wait_for_button_up:
			try_grab()
	elif held != null:
		release()
	if held != null:
		_update_hold()


## What the beam would grab now, or null.
func aimed_item() -> Grabbable:
	var hit := _ray(tuning.grab_range, Layers.WORLD | Layers.ITEM)
	if hit.is_empty():
		return null
	return hit.collider as Grabbable


func try_grab() -> bool:
	var hit := _ray(tuning.grab_range, Layers.WORLD | Layers.ITEM)
	if hit.is_empty() or not hit.collider is Grabbable:
		return false
	var item := hit.collider as Grabbable
	if item.holder != null:
		Log.info("grab", "refused %s: already held by %s" % [item.display_name, item.holder.name])
		return false
	held = item
	hold_distance = clampf(global_position.distance_to(hit.position), tuning.hold_min, tuning.hold_max)
	_relative_basis = global_basis.inverse() * item.global_basis
	item.hold_gain = tuning.hold_gain
	item.hold_turn_gain = tuning.hold_turn_gain
	item.start_hold(player(), hit.position, tuning.lift_capacity)
	grabbed.emit(item)
	return true


func release() -> void:
	if held == null:
		return
	var item := held
	held = null
	rotating = false
	# Let go by force (a break, a monster) while the button is down: no instant re-grab.
	_wait_for_button_up = Input.is_action_pressed(&"grab")
	if is_instance_valid(item):
		item.end_hold(tuning.throw_speed_cap / maxf(item.mass, 1.0))
	released.emit(item)


func _update_hold() -> void:
	if held.holder != player():
		held = null
		return
	if Input.is_action_just_pressed(&"grab_farther"):
		hold_distance = minf(hold_distance + tuning.hold_step, tuning.hold_max)
	if Input.is_action_just_pressed(&"grab_nearer"):
		hold_distance = maxf(hold_distance - tuning.hold_step, tuning.hold_min)
	rotating = Input.is_action_pressed(&"rotate_item")
	held.hold_target = global_position - global_basis.z * hold_distance
	held.hold_basis = global_basis * _relative_basis
	var off := held.held_point().distance_to(held.hold_target)
	if off > tuning.break_distance:
		Log.info("grab", "beam let go of %s: %.1f m from the hold point" % [held.display_name, off])
		release()


## Turns the held item by a mouse move (pixels) while rotating.
func turn_item(motion: Vector2) -> void:
	var yaw := Basis(Vector3.UP, deg_to_rad(motion.x * tuning.rotate_sensitivity))
	var pitch := Basis(Vector3.RIGHT, deg_to_rad(motion.y * tuning.rotate_sensitivity))
	_relative_basis = (yaw * pitch * _relative_basis).orthonormalized()


## 0 when empty, up to 1 at the strength limit: how much the held weight slows the player.
func load_fraction() -> float:
	if held == null:
		return 0.0
	return clampf(held.carry_mass() / tuning.lift_capacity, 0.0, 1.0)


func _ray(length: float, mask: int) -> Dictionary:
	var from := global_position
	var to := from - global_basis.z * length
	var query := PhysicsRayQueryParameters3D.create(from, to, mask)
	query.exclude = [player().get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)
