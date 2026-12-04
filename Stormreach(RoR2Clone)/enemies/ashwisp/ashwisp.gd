class_name Ashwisp
extends Monster
## Ashwisp: a small burning wisp that flies at a distance and fires bursts of hitscan bolts.
## Backs off when the hero is close, circles at mid range, chases when far.
## Role: the stage-1 small flying ranged wisp (REFERENCE.md §5).

const TRACER := preload("res://enemies/fx/tracer.tscn")

var _strafe_sign: float = 1.0
var _strafe_left: float = 0.0
var _shots_left: int = 0
var _shot_timer: float = 0.0
var _mode: String = ""

@onready var muzzle: Marker3D = $Model/Muzzle
@onready var core: Node3D = $Model/Core


func _tuning() -> AshwispTuning:
	return tuning as AshwispTuning


func _attacks() -> Array[MonsterAttack]:
	return [_tuning().bolts]


func _windup_start(a: MonsterAttack) -> void:
	var tween := create_tween()
	tween.tween_property(core, "scale", Vector3.ONE * 1.5, _scaled(a, a.windup))


func _fire(a: MonsterAttack) -> void:
	core.scale = Vector3.ONE
	_shots_left = a.shots
	_shot_timer = 0.0
	_active_tick(a, 0.0)


func _active_tick(a: MonsterAttack, delta: float) -> void:
	_shot_timer -= delta
	while _shots_left > 0 and _shot_timer <= 0.0:
		_shoot_one(a)
		_shots_left -= 1
		_shot_timer += _scaled(a, a.shot_interval)


func _attack_cancelled(_a: MonsterAttack) -> void:
	core.scale = Vector3.ONE
	_shots_left = 0


## One hitscan bolt at the target, spread a little, stopped by the world.
func _shoot_one(a: MonsterAttack) -> void:
	if target == null:
		return
	var from := muzzle.global_position
	var spread := deg_to_rad(a.spread_degrees)
	var aim := (target.center() - from).normalized()
	aim = aim.rotated(Vector3.UP, randf_range(-spread, spread))
	var side := aim.cross(Vector3.UP)
	if side.length() > 0.01:
		aim = aim.rotated(side.normalized(), randf_range(-spread, spread))
	var to := from + aim * a.range_max * 1.5
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.HERO, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end := to
	if not hit.is_empty():
		end = hit.position
	var tracer := TRACER.instantiate() as Tracer
	get_tree().current_scene.add_child(tracer)
	tracer.play(from, end)
	# The streak is only a look; the hit below is routed by Combat to the victim's machine.
	Net.show_copy(TRACER.resource_path, Transform3D(Basis(), from), &"play", [from, end])
	var victim := hit.get("collider") as Actor
	if victim != null and victim.alive and is_enemy_of(victim):
		deal_to(victim, a, from)
	else:
		Log.info("monster", "%s bolt missed (%s)" % [display_name, "hit the world" if not hit.is_empty() else "hit nothing"])


func _move_intent(delta: float) -> Vector3:
	if target == null:
		return Vector3.ZERO
	var t := _tuning()
	var to := target.center() - center()
	var flat := Vector3(to.x, 0.0, to.z)
	var distance := flat.length()
	var toward := flat / distance if distance > 0.01 else facing()
	var horizontal := Vector3.ZERO
	if distance < t.flee_distance:
		_set_mode("backs off")
		horizontal = -toward
	elif distance <= t.strafe_distance:
		_set_mode("circles")
		_strafe_left -= delta
		if _strafe_left <= 0.0:
			_strafe_left = t.strafe_switch_time
			_strafe_sign = -_strafe_sign
		horizontal = toward.cross(Vector3.UP) * _strafe_sign
	else:
		_set_mode("chases")
		horizontal = toward
	face_direction(to, t.turn_speed, delta)
	var speed := move_speed()
	var want := horizontal * speed
	if _wall_ahead(horizontal):
		want.y = speed
	else:
		want.y = clampf(_wanted_height() - center().y, -1.0, 1.0) * speed * 0.6
	return want


## Hovers in place while it aims and fires, still facing the hero.
func _attack_move_intent(_a: MonsterAttack, delta: float) -> Vector3:
	if target != null:
		face_direction(target.center() - center(), tuning.turn_speed, delta)
	return Vector3.ZERO


func _wanted_height() -> float:
	var t := _tuning()
	var height := target.center().y + t.hover_height
	var query := PhysicsRayQueryParameters3D.create(center(), center() + Vector3.DOWN * 100.0, Layers.WORLD)
	var ground := get_world_3d().direct_space_state.intersect_ray(query)
	if not ground.is_empty():
		height = maxf(height, (ground.position as Vector3).y + t.ground_clearance)
	return height


func _wall_ahead(direction: Vector3) -> bool:
	if direction.length() < 0.01:
		return false
	var query := PhysicsRayQueryParameters3D.create(center(), center() + direction.normalized() * _tuning().look_ahead, Layers.WORLD)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _set_mode(mode: String) -> void:
	if mode != _mode:
		_mode = mode
		Log.info("monster", "%s %s (%.0f m from %s)" % [display_name, mode, distance_to_target(), target.display_name])


## Online, snapshots also carry the core swelling before a burst, which only the host animates.
func net_state() -> Array:
	return super() + [core.scale.x]


func net_apply(state: Array) -> void:
	super(state)
	if state.size() >= 3:
		core.scale = Vector3.ONE * float(state[2])
