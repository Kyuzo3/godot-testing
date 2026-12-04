class_name DoorPanel
extends Prop
## The swinging leaf of a door (level/door.tscn). It hangs on the sibling HingeJoint3D, sits on the
## WORLD layer, and the grab beam can push or pull it. Walking into it pushes it open: the player
## is a CharacterBody3D that can't push rigid bodies, so the PushZone around the leaf turns the
## walker's speed into a force on the leaf. Knocks make noise (Prop); doors hurt nobody.

signal opened(by: Node)
signal closed

@export_group("Pushing")
## Force in newtons per m/s the walker is faster than the leaf where they meet.
@export_range(0.0, 5000.0, 10.0) var push_gain: float = 500.0
## Hinge angle in degrees past which the door counts as open (for the log and `opened`).
@export_range(1.0, 90.0, 1.0) var open_angle: float = 20.0
## Width of the leaf in metres: a sudden change of spin times this is the knock at its edge.
@export_range(0.3, 3.0, 0.01) var leaf_width: float = 1.42
## Hinge angle below which an open door counts as closed again.
@export_range(0.0, 45.0, 1.0) var closed_angle: float = 5.0

@onready var push_zone: Area3D = $PushZone

var is_open: bool = false
var _rest_x: Vector3
var _pushers: Dictionary = {}
var _last_pusher: Node = null
var _last_spin: float = 0.0


func _ready() -> void:
	super._ready()
	add_to_group(&"doors")
	# Grabbable puts itself on ITEM; a door is level geometry that moves.
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD | Layers.PLAYER | Layers.MONSTER | Layers.ITEM
	push_zone.collision_layer = 0
	push_zone.collision_mask = Layers.PLAYER | Layers.MONSTER
	_rest_x = global_basis.x


## Signed swing from the closed position in degrees (positive opens toward -Z of the door).
func angle() -> float:
	var x := global_basis.x
	return rad_to_deg(_rest_x.signed_angle_to(x, Vector3.UP))


func _physics_process(_delta: float) -> void:
	_push_from_walkers()
	_track_open()
	_slam_noise()


func _push_from_walkers() -> void:
	var n := global_basis.z
	var seen := {}
	for body in push_zone.get_overlapping_bodies():
		var walker := body as CharacterBody3D
		if walker == null:
			continue
		var rel := walker.global_position - global_position
		var side := signf(rel.dot(n))
		var vn := walker.velocity.dot(n)
		# Only a walker moving toward the leaf pushes it.
		if vn * side >= -0.05:
			continue
		var offset := rel - n * rel.dot(n)
		offset.y = 0.0
		var leaf_speed := (linear_velocity + angular_velocity.cross(offset)).dot(n)
		var diff := vn - leaf_speed
		if signf(diff) != signf(vn):
			continue
		seen[walker] = true
		_last_pusher = walker
		if not _pushers.has(walker):
			Log.info("door", "%s pushed by %s at %.1f m/s" % [_door_name(), walker.name, absf(vn)])
		sleeping = false
		apply_force(n * diff * push_gain, offset)
	_pushers = seen


func _track_open() -> void:
	var a := absf(angle())
	if not is_open and a >= open_angle:
		is_open = true
		var by: Node = holder if holder != null else _last_pusher
		Log.info("door", "%s opened (%.0f°) by %s" % [_door_name(), angle(), by.name if by != null else "a knock"])
		opened.emit(by)
	elif is_open and a <= closed_angle:
		is_open = false
		Log.info("door", "%s closed" % _door_name())
		closed.emit()


## The beam pulls the leaf by its handle but must not twist it against the hinge.
func _apply_hold(state: PhysicsDirectBodyState3D, dt: float) -> void:
	var point := state.transform * hold_local_point
	var wanted := (hold_target - point) * hold_gain
	var point_v := state.linear_velocity + state.angular_velocity.cross(point - state.transform.origin)
	# The hinge carries the weight, so a beam too weak to lift the door can still swing it.
	var limit := minf(state.total_gravity.length() * lift_ratio(hold_capacity), hold_max_accel)
	var accel := ((wanted - point_v) / dt).limit_length(limit)
	state.apply_force(accel * mass, point - state.transform.origin)


func _door_name() -> String:
	return get_parent().name if get_parent() != null else name


## The leaf hangs on its hinge and seldom touches anything, so Grabbable's contact knocks miss it.
## A sudden stop or kick of its swing (slamming into the hinge stop, a thrown item, a hard shove)
## is the knock instead.
func _slam_noise() -> void:
	var spin := angular_velocity.y
	var change := absf(spin - _last_spin) * leaf_width
	_last_spin = spin
	if change >= noise_min_speed:
		knock_noise(change, "its frame" if absf(angle()) > 85.0 else "something")
