class_name Player
extends CharacterBody3D
## The first-person hauler: walk, sprint on stamina, crouch, jump, the grab beam and the interact key.
## Health is the child "Health"; dying ends the level (solo play).
## Footsteps make noise monsters can hear; valuables in view get discovered.

signal stamina_changed(value: float, max_value: float)

@export var tuning: PlayerTuning

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var beam: GrabBeam = $Head/Camera3D/GrabBeam
@onready var health: Health = $Health
@onready var body_shape: CollisionShape3D = $BodyShape
@onready var flashlight: SpotLight3D = $Head/Camera3D/Flashlight

var stamina: float
var crouching: bool = false
var sprinting: bool = false
var controls_enabled: bool = true
var _pitch: float = 0.0
var _since_sprint: float = 10.0
var _stride: float = 0.0
var _discover_timer: float = 0.0
var _fall_top: float = 0.0
var _was_exhausted: bool = false


func _ready() -> void:
	add_to_group(&"player")
	collision_layer = Layers.PLAYER
	collision_mask = Layers.WORLD | Layers.ITEM | Layers.MONSTER
	stamina = tuning.stamina_max
	health.died.connect(_on_died)
	_set_height(tuning.stand_height)
	if not _headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := (event as InputEventMouseMotion).relative
		if beam.rotating:
			beam.turn_item(motion)
		else:
			look(-motion.x * Controls.mouse_sensitivity, -motion.y * Controls.mouse_sensitivity)
	elif event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _headless():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"interact"):
		interact()


## Turns the view by degrees (yaw left positive, pitch up positive).
func look(yaw_degrees: float, pitch_degrees: float) -> void:
	rotate_y(deg_to_rad(yaw_degrees))
	_pitch = clampf(_pitch + pitch_degrees, -89.0, 89.0)
	head.rotation_degrees.x = _pitch


## Points the view at a world point (used by scenarios and cutscenes).
func look_toward(point: Vector3) -> void:
	var dir := point - camera.global_position
	if dir.length() < 0.001:
		return
	rotation.y = atan2(-dir.x, -dir.z)
	_pitch = rad_to_deg(atan2(dir.y, Vector2(dir.x, dir.z).length()))
	head.rotation_degrees.x = _pitch


func eye_position() -> Vector3:
	return camera.global_position


func _physics_process(delta: float) -> void:
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_update_crouch()
	_update_sprint(delta, input)
	var speed := tuning.crouch_speed if crouching else (tuning.sprint_speed if sprinting else tuning.walk_speed)
	speed *= lerpf(1.0, tuning.heavy_slowdown, beam.load_fraction())
	var wanted := (global_basis * Vector3(input.x, 0, input.y)) * speed
	var accel := tuning.acceleration if is_on_floor() else tuning.air_acceleration
	velocity.x = move_toward(velocity.x, wanted.x, accel * delta)
	velocity.z = move_toward(velocity.z, wanted.z, accel * delta)
	if is_on_floor():
		if controls_enabled and Input.is_action_just_pressed(&"jump") and not crouching:
			velocity.y = tuning.jump_velocity
			_spend(tuning.jump_cost)
			Log.info("player", "jump")
	else:
		velocity.y -= tuning.gravity * delta
		_fall_top = maxf(_fall_top, global_position.y)
	var was_on_floor := is_on_floor()
	if was_on_floor:
		_fall_top = global_position.y
	move_and_slide()
	if is_on_floor() and not was_on_floor:
		_land()
	_footsteps(delta)
	_discover(delta)


func _update_sprint(delta: float, input: Vector2) -> void:
	var wants := controls_enabled and Input.is_action_pressed(&"sprint") and input.length() > 0.1 and not crouching
	var can := stamina > 0.0 and not _was_exhausted
	var now := wants and can
	if now != sprinting:
		sprinting = now
		Log.info("player", "sprint %s (stamina %.0f)" % ["start" if now else "stop", stamina])
	if sprinting:
		_spend(tuning.sprint_drain * delta)
		_since_sprint = 0.0
		if stamina <= 0.0:
			_was_exhausted = true
			Log.info("player", "out of stamina")
	else:
		_since_sprint += delta
		if _since_sprint >= tuning.stamina_regen_delay and stamina < tuning.stamina_max:
			stamina = minf(stamina + tuning.stamina_regen * delta, tuning.stamina_max)
			stamina_changed.emit(stamina, tuning.stamina_max)
	# Out of breath lasts until stamina refills to the recover share (REFERENCE §1.2).
	if _was_exhausted and stamina >= tuning.stamina_max * tuning.stamina_recover_share:
		_was_exhausted = false
		Log.info("player", "caught breath at %.0f stamina" % stamina)


func _spend(amount: float) -> void:
	if amount <= 0.0:
		return
	stamina = maxf(stamina - amount, 0.0)
	stamina_changed.emit(stamina, tuning.stamina_max)


func _update_crouch() -> void:
	var wants := controls_enabled and Input.is_action_pressed(&"crouch")
	if wants == crouching:
		return
	if not wants and _ceiling_blocks_standing():
		return
	crouching = wants
	_set_height(tuning.crouch_height if crouching else tuning.stand_height)
	# The flashlight is stowed while crouched (REFERENCE §1.3).
	flashlight.visible = not crouching
	Log.info("player", "crouch %s" % ["on" if crouching else "off"])


func _ceiling_blocks_standing() -> bool:
	var from := global_position + Vector3.UP * tuning.crouch_height
	var to := global_position + Vector3.UP * (tuning.stand_height + 0.05)
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _set_height(h: float) -> void:
	var capsule := body_shape.shape as CapsuleShape3D
	capsule.height = h
	body_shape.position.y = h / 2.0
	head.position.y = h - tuning.eye_below_top


func _land() -> void:
	var height := _fall_top - global_position.y
	_fall_top = global_position.y
	if height > 0.5:
		Hearing.make(global_position, tuning.landing_noise, self, "landing after %.1f m" % height, height < 1.5)
	if height > tuning.fall_safe_height:
		health.hurt((height - tuning.fall_safe_height) * tuning.fall_damage_per_metre, self, "fall of %.1f m" % height)


## Lets go of whatever the beam holds (called by items that break or get extracted).
func release() -> void:
	beam.release()


func _footsteps(delta: float) -> void:
	if not is_on_floor() or crouching:
		return
	_stride += Vector2(velocity.x, velocity.z).length() * delta
	if _stride < tuning.step_length:
		return
	_stride = 0.0
	var radius := tuning.sprint_step_noise if sprinting else tuning.walk_step_noise
	Hearing.make(global_position, radius, self, "footstep", true)


func _discover(delta: float) -> void:
	_discover_timer -= delta
	if _discover_timer > 0.0:
		return
	_discover_timer = 0.25
	var eye := eye_position()
	var space := get_world_3d().direct_space_state
	for node in get_tree().get_nodes_in_group(&"valuables"):
		var v := node as Valuable
		if v.discovered or eye.distance_to(v.global_position) > tuning.discover_range:
			continue
		if not camera.is_position_in_frustum(v.global_position):
			continue
		var query := PhysicsRayQueryParameters3D.create(eye, v.global_position, Layers.WORLD | Layers.ITEM)
		query.exclude = [get_rid()]
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.collider == v:
			v.discover()


## What the interact key would use now: the first thing with interact() the camera points at.
func aimed_interactable() -> Node:
	var from := eye_position()
	var to := from - camera.global_basis.z * tuning.interact_range
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.ITEM)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var n := hit.collider as Node
	for i in 3:
		if n == null:
			break
		if n.has_method(&"interact"):
			return n
		n = n.get_parent()
	return null


func interact() -> void:
	var target := aimed_interactable()
	if target == null:
		Log.info("player", "interact: nothing in reach")
		return
	Log.info("player", "interact with %s" % target.name)
	target.call(&"interact", self)


func _on_died(_source: Node, reason: String) -> void:
	controls_enabled = false
	beam.release()
	Haul.lose("the player died: %s" % reason)
