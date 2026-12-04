class_name Hero
extends Actor
## The player's archer: third-person movement with sprint and jumps, the shoulder camera,
## auto-aim tracking, the interact key and the four skill slots.
## Stats are in hero_stats.tres, movement and camera in hero_tuning.tres, skills in their own .tres files.

signal target_changed(target: Actor)
signal focus_changed(interactable: Interactable)
signal sprint_changed(sprinting: bool)

const SLOTS := { &"primary": ^"Skills/Primary", &"secondary": ^"Skills/Secondary", &"utility": ^"Skills/Utility", &"special": ^"Skills/Special" }

@export var tuning: HeroTuning

## Turned off by cutscenes, menus and death. Scenarios leave it on and press actions.
var input_enabled: bool = true
## While true the hero hangs in place: no gravity and no walking (a skill's aiming hop uses this).
## Skills and camera still work.
var hovering: bool = false
## The enemy auto-aim locked on to, or null.
var target: Actor
## The interactable the interact key would use, or null.
var focused: Interactable
var sprinting: bool = false
var skills: Dictionary = {}

var _sprint_wanted: bool = false
var _jumps_used: int = 0
var _yaw: float = 0.0
var _pitch: float = -10.0
var _face_aim_left: float = 0.0
var _last_ground: Vector3
var _was_on_floor: bool = true

@onready var model: Node3D = $Model
@onready var muzzle: Marker3D = $Model/Muzzle
@onready var camera_yaw: Node3D = $CameraYaw
@onready var camera_pitch: Node3D = $CameraYaw/CameraPitch
@onready var spring_arm: SpringArm3D = $CameraYaw/CameraPitch/SpringArm3D
@onready var camera: Camera3D = $CameraYaw/CameraPitch/SpringArm3D/Camera3D
@onready var interact_reach: Area3D = $InteractReach


func _ready() -> void:
	team = Team.HERO
	_yaw = rotation_degrees.y
	rotation = Vector3.ZERO
	_last_ground = global_position
	camera_yaw.position.y = tuning.pivot_height
	spring_arm.spring_length = tuning.camera_distance
	spring_arm.position.x = tuning.shoulder_offset
	spring_arm.add_excluded_object(get_rid())
	camera.fov = tuning.field_of_view
	if is_local():
		camera.make_current()
	else:
		camera.current = false
		input_enabled = false
	for slot: StringName in SLOTS:
		var ability := get_node_or_null(SLOTS[slot]) as Ability
		if ability == null:
			push_error("[hero] missing skill slot %s" % slot)
			continue
		ability.user = self
		skills[slot] = ability
	_apply_camera()
	if DisplayServer.get_name() != "headless" and is_local():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Run.register_hero(self)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and input_enabled:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * Controls.mouse_sensitivity
		_pitch = clampf(_pitch - motion.relative.y * Controls.mouse_sensitivity, tuning.pitch_min, tuning.pitch_max)
		_apply_camera()
	elif event.is_action_pressed(&"pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_local():
		# A copy of another player's hero: NetSync moves it, net_apply() turns it.
		return
	if not alive:
		velocity.y -= _gravity() * delta
		move_and_slide()
		return
	_pad_look(delta)
	var wish := _wish_direction() if input_enabled else Vector3.ZERO
	_update_sprint(wish)
	_move(wish, delta)
	_update_target()
	_update_focus()
	if input_enabled:
		_skill_input()
		if Input.is_action_just_pressed(&"interact"):
			_interact()
	_face(wish, delta)
	_check_fall()
	_face_aim_left = maxf(_face_aim_left - delta, 0.0)


# --- Network -----------------------------------------------------------------

## True offline, or when this machine is the player of this hero.
func is_local() -> bool:
	return not Net.online() or is_multiplayer_authority()


## Facing, camera yaw and pitch (radians), sprinting.
func net_state() -> Array:
	return [model.rotation.y, deg_to_rad(_yaw), deg_to_rad(_pitch), sprinting]


func net_apply(state: Array) -> void:
	if state.size() < 4:
		return
	model.rotation.y = state[0]
	_yaw = rad_to_deg(state[1])
	_pitch = rad_to_deg(state[2])
	_apply_camera()
	if bool(state[3]) != sprinting:
		sprinting = state[3]
		sprint_changed.emit(sprinting)


# --- Camera and aim ---------------------------------------------------------

## Sets where the camera looks, in degrees. Scenarios use this to aim.
func look_at_angles(yaw_degrees: float, pitch_degrees: float) -> void:
	_yaw = yaw_degrees
	_pitch = clampf(pitch_degrees, tuning.pitch_min, tuning.pitch_max)
	_apply_camera()


## Turns the camera to look at a point. Scenarios use this to aim.
func look_toward(point: Vector3) -> void:
	var to := point - camera.global_position
	look_at_angles(rad_to_deg(atan2(-to.x, -to.z)), rad_to_deg(atan2(to.y, Vector2(to.x, to.z).length())))


func _apply_camera() -> void:
	camera_yaw.rotation_degrees.y = _yaw
	camera_pitch.rotation_degrees.x = _pitch


func _pad_look(delta: float) -> void:
	var stick := Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
	if stick != Vector2.ZERO and input_enabled:
		_yaw -= stick.x * Controls.pad_look_speed * delta
		_pitch = clampf(_pitch - stick.y * Controls.pad_look_speed * delta, tuning.pitch_min, tuning.pitch_max)
		_apply_camera()


## Direction the crosshair points, from the camera.
func aim_direction() -> Vector3:
	return -camera.global_basis.z


## What the crosshair is on: world, an enemy, or a far point.
func crosshair_point() -> Vector3:
	return Targeting.aim_point(self, camera.global_position, aim_direction(), 1000.0)


## Where the hero's shots start.
func muzzle_position() -> Vector3:
	return muzzle.global_position


func _update_target() -> void:
	var found := Targeting.best_in_cone(self, camera.global_position, aim_direction(), tuning.track_range + tuning.camera_distance, tuning.track_angle)
	if found != target:
		target = found
		Log.info("hero", "tracking %s" % (target.display_name if target != null else "nothing"))
		target_changed.emit(target)


# --- Movement ---------------------------------------------------------------

func _wish_direction() -> Vector3:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var basis := Basis(Vector3.UP, deg_to_rad(_yaw))
	return (basis * Vector3(input.x, 0.0, input.y)).limit_length(1.0)


func _update_sprint(wish: Vector3) -> void:
	if input_enabled and Input.is_action_just_pressed(&"sprint"):
		_sprint_wanted = not sprinting
		Log.info("hero", "sprint %s (sprint key)" % ("wanted" if _sprint_wanted else "stopped"))
	var forward := Basis(Vector3.UP, deg_to_rad(_yaw)) * Vector3.FORWARD
	var angle_ok := wish.length() > 0.1 and rad_to_deg(forward.angle_to(wish)) <= tuning.sprint_max_angle
	if _sprint_wanted and wish.length() <= 0.1:
		_sprint_wanted = false
	_set_sprinting(_sprint_wanted and angle_ok, "standing still" if wish.length() <= 0.1 else "moving away from the camera direction")


func _set_sprinting(value: bool, reason_off: String) -> void:
	if value == sprinting:
		return
	sprinting = value
	Log.info("hero", "sprinting" if sprinting else "sprint ended: %s" % reason_off)
	sprint_changed.emit(sprinting)


func is_sprinting() -> bool:
	return sprinting


func _gravity() -> float:
	return 2.0 * tuning.jump_height / (tuning.time_to_apex * tuning.time_to_apex)


func _move(wish: Vector3, delta: float) -> void:
	if hovering:
		velocity = Vector3.ZERO
		return
	var speed := stats.value(Stats.MOVE_SPEED) * (tuning.sprint_multiplier if sprinting else 1.0)
	var target_velocity := wish * speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var accel_time := tuning.time_to_full_speed if is_on_floor() else tuning.air_time_to_full_speed
	if wish.length() <= 0.01 and is_on_floor():
		accel_time = tuning.time_to_stop
	var rate := speed / maxf(accel_time, 0.001)
	horizontal = horizontal.move_toward(target_velocity, rate * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	var gravity := _gravity() * (tuning.fall_gravity_multiplier if velocity.y < 0.0 else 1.0)
	velocity.y = maxf(velocity.y - gravity * delta, -tuning.max_fall_speed)
	if is_on_floor():
		_jumps_used = 0
		_last_ground = global_position
	elif _was_on_floor and _jumps_used == 0:
		_jumps_used = 1  # walking off a ledge spends the ground jump
	if input_enabled and Input.is_action_just_pressed(&"jump"):
		_try_jump()
	_was_on_floor = is_on_floor()
	move_and_slide()


func _try_jump() -> void:
	var allowed := int(stats.value(Stats.JUMP_COUNT))
	var on_floor := is_on_floor()
	if not on_floor and _jumps_used >= allowed:
		Log.info("hero", "jump refused: %d/%d jumps used" % [_jumps_used, allowed])
		return
	_jumps_used = 1 if on_floor else _jumps_used + 1
	velocity.y = 2.0 * tuning.jump_height / tuning.time_to_apex
	Log.info("hero", "jump %d/%d (%s)" % [_jumps_used, allowed, "ground" if on_floor else "air"])


func _face(wish: Vector3, delta: float) -> void:
	var want := Vector3.ZERO
	# Face the crosshair for a moment after a skill (so shots leave the bow), otherwise the move direction.
	if _face_aim_left > 0.0 and not sprinting:
		want = aim_direction()
	elif wish.length() > 0.1:
		want = wish
	want.y = 0.0
	if want.length() < 0.01:
		return
	var goal := atan2(-want.x, -want.z)
	model.rotation.y = rotate_toward(model.rotation.y, goal, deg_to_rad(tuning.turn_speed) * delta)


func _check_fall() -> void:
	if global_position.y < tuning.kill_height:
		Log.info("hero", "fell below %.0f m: put back at the last ground (%.0f, %.0f, %.0f)" % [tuning.kill_height, _last_ground.x, _last_ground.y, _last_ground.z])
		global_position = _last_ground + Vector3.UP
		velocity = Vector3.ZERO


# --- Skills and interacting -------------------------------------------------

func _skill_input() -> void:
	for slot: StringName in skills:
		var ability: Ability = skills[slot]
		if Input.is_action_just_pressed(slot):
			ability.press()
		elif Input.is_action_just_released(slot):
			ability.release()


## True while a running skill forbids attacking (a blink, an aim mode). Skills say so with blocks_attacks().
func attacks_blocked() -> bool:
	for ability: Ability in skills.values():
		if ability.has_method(&"blocks_attacks") and ability.call(&"blocks_attacks"):
			return true
	return false


## Called by Ability when one of the hero's skills fires.
func on_skill_used(ability: Ability) -> void:
	_face_aim_left = tuning.face_aim_after_skill
	if ability.def.cancels_sprint and sprinting:
		_sprint_wanted = false
		_set_sprinting(false, "%s cancels sprint" % ability.def.display_name)


func _update_focus() -> void:
	var best: Interactable = null
	var best_distance := INF
	for area in interact_reach.get_overlapping_areas():
		var it := area as Interactable
		if it == null:
			continue
		var distance := it.global_position.distance_squared_to(global_position)
		if distance < best_distance:
			best = it
			best_distance = distance
	if best != focused:
		focused = best
		focus_changed.emit(focused)


func _interact() -> void:
	if focused == null:
		Log.info("hero", "interact pressed: nothing in reach")
		return
	focused.interact(self)


func _on_death(info: DamageInfo) -> void:
	input_enabled = false
	_set_sprinting(false, "died")
	for ability: Ability in skills.values():
		ability.held = false
	model.rotation.x = deg_to_rad(-80.0)
	Log.info("hero", "%s died to %s" % [display_name, info.source if info != null else "unknown"])
	if Run.living_heroes().is_empty():
		Run.end_run(false, "every hero died" if Run.heroes.size() > 1 else "the hero died")
	else:
		Log.info("hero", "%d heroes still alive: the run goes on" % Run.living_heroes().size())
