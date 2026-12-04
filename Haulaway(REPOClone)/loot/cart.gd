class_name Cart
extends Grabbable
## The hauling cart (REFERENCE §4.6). Grab it by the handle and it is driven like a shopping cart:
## it stays on the floor, turns only around Y and follows the beam's hold point at walking pace.
## Grabbed anywhere else it is an ordinary (heavy) Grabbable. It never tips (angular X/Z locked).
## Valuables in its Bed are padded (knocks cost nothing) and ride along; Display shows their value.

signal contents_changed(count: int, value: int)

@export_group("Handle drive")
## Fastest the cart rolls when pushed by the handle, in m/s.
@export_range(0.5, 10.0, 0.1) var push_max_speed: float = 3.5
## How fast it gets up to speed (m/s²).
@export_range(1.0, 60.0, 0.5) var push_accel: float = 8.0
## How eagerly the handle follows the hold point (1/s).
@export_range(0.5, 20.0, 0.5) var push_gain: float = 6.0
## How eagerly it turns to face where the player looks (1/s).
@export_range(0.5, 20.0, 0.5) var turn_gain: float = 5.0
## A grab within this distance (metres) of the handle bar drives the cart; elsewhere it is a plain grab.
@export_range(0.05, 1.0, 0.01) var handle_grab_reach: float = 0.2

@onready var handle: Marker3D = $Handle
@onready var bed: Area3D = $Bed
@onready var display: Label3D = $Display

var driving: bool = false
var _inside: Array[Valuable] = []
var _shown_value: int = -1


func _ready() -> void:
	super._ready()
	add_to_group(&"cart")
	axis_lock_angular_x = true
	axis_lock_angular_z = true
	bed.collision_layer = Layers.TRIGGER
	bed.collision_mask = Layers.ITEM
	bed.body_entered.connect(_on_bed_entered)
	bed.body_exited.connect(_on_bed_exited)
	_update_display()


func _exit_tree() -> void:
	for v in _inside:
		if is_instance_valid(v):
			v.unpad()
	_inside.clear()


func start_hold(by: Node, world_point: Vector3, capacity: float) -> void:
	super.start_hold(by, world_point, capacity)
	driving = _near_handle(to_local(world_point))
	if driving:
		# Hold the handle itself, so the cart sits where the bar is.
		hold_local_point = handle.position
	Log.info("cart", "grabbed %s" % ("by the handle: driving (yaw only, max %.1f m/s)" % push_max_speed if driving else "off the handle: plain physics grab"))


func end_hold(speed_cap: float = 0.0) -> void:
	if driving:
		Log.info("cart", "handle let go at %.1f m/s" % linear_velocity.length())
	driving = false
	super.end_hold(speed_cap)


## Driven by the handle it rolls: no load on the player (REFERENCE §4.6, max speed = walk speed).
func carry_mass() -> float:
	return 0.0 if driving else mass


func _near_handle(local_point: Vector3) -> bool:
	var d := local_point - handle.position
	var half_bar := handle_half_length()
	return absf(d.x) <= half_bar + handle_grab_reach and Vector2(d.y, d.z).length() <= handle_grab_reach


func handle_half_length() -> float:
	var shape := ($HandleShape as CollisionShape3D).shape as BoxShape3D
	return shape.size.x * 0.5 if shape != null else 0.5


## Handle drive: horizontal push toward the hold point and a turn toward the player's facing.
## Other grabs use Grabbable's lift-and-sag hold.
func _apply_hold(state: PhysicsDirectBodyState3D, dt: float) -> void:
	if not driving:
		super._apply_hold(state, dt)
		return
	var point := state.transform * hold_local_point
	var to := hold_target - point
	to.y = 0.0
	var wanted := (to * push_gain).limit_length(push_max_speed)
	var v := state.linear_velocity
	var flat := Vector3(v.x, 0.0, v.z)
	state.linear_velocity += (wanted - flat).limit_length(push_accel * dt)
	# Face like a shopping cart: the handle (+X) toward the player, the front (-X) where they look.
	var facing := _holder_forward()
	if Vector2(facing.x, facing.z).length() > 0.01:
		var want_yaw := atan2(facing.z, -facing.x)
		var yaw := state.transform.basis.get_euler().y
		var diff := wrapf(want_yaw - yaw, -PI, PI)
		state.angular_velocity = Vector3(0.0, diff * turn_gain, 0.0)


func _holder_forward() -> Vector3:
	var cam := holder.get(&"camera") as Camera3D if holder != null else null
	if cam != null:
		return -cam.global_basis.z
	return hold_basis * Vector3.FORWARD


## Valuables in the bed now, and their total value.
func contents() -> Array[Valuable]:
	var list: Array[Valuable] = []
	for v in _inside:
		if is_instance_valid(v) and not v.broken:
			list.append(v)
	return list


func contents_value() -> int:
	var total := 0
	for v in contents():
		total += v.value()
	return total


func _physics_process(_delta: float) -> void:
	if contents_value() != _shown_value:
		_update_display()


func _on_bed_entered(body: Node3D) -> void:
	if not body is Valuable:
		return
	var v := body as Valuable
	if v in _inside:
		return
	_inside.append(v)
	v.pad()
	Log.info("cart", "%s put in the cart (padded): %d items worth %d" % [v.display_name, contents().size(), contents_value()])
	_update_display()


func _on_bed_exited(body: Node3D) -> void:
	if not body is Valuable:
		return
	var v := body as Valuable
	if not v in _inside:
		return
	_inside.erase(v)
	v.unpad()
	Log.info("cart", "%s left the cart: %d items worth %d" % [v.display_name, contents().size(), contents_value()])
	_update_display()


func _update_display() -> void:
	_shown_value = contents_value()
	display.text = "$%s" % Money.format(_shown_value)
	contents_changed.emit(contents().size(), _shown_value)
