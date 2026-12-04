class_name Cairnguard
extends Monster
## Cairnguard: a heavy stone golem. Up close it claps both hands; at range it tracks the hero with a thin
## red line, then fires a laser that blasts where the line points.
## Role: the stage-1 stone golem miniboss (REFERENCE.md §5).

var _aim_dir: Vector3 = Vector3.FORWARD

@onready var eye: Marker3D = $Model/Head/Eye
@onready var aim_line: Node3D = $AimLine
@onready var clap_area: Area3D = $Model/Clap
@onready var arm_l: Node3D = $Model/ArmL
@onready var arm_r: Node3D = $Model/ArmR


func _tuning() -> CairnguardTuning:
	return tuning as CairnguardTuning


func _ready() -> void:
	super()
	aim_line.visible = false


func _attacks() -> Array[MonsterAttack]:
	return [_tuning().clap, _tuning().laser]


func _windup_start(a: MonsterAttack) -> void:
	if a == _tuning().clap:
		_arms(-160.0, _scaled(a, a.windup))
	else:
		_aim_dir = (target.center() - eye.global_position).normalized()
		aim_line.visible = true
		_update_line()


func _windup_tick(a: MonsterAttack, delta: float) -> void:
	super(a, delta)
	if a != _tuning().laser or target == null:
		return
	# The line stops turning just before it fires, so a late sidestep dodges it.
	if _phase_left > _scaled(a, _tuning().laser_lock_time):
		var wanted := (target.center() - eye.global_position).normalized()
		var angle := _aim_dir.angle_to(wanted)
		if angle > 0.0001:
			_aim_dir = _aim_dir.slerp(wanted, minf(deg_to_rad(_tuning().laser_turn_speed) * delta / angle, 1.0)).normalized()
	_update_line()


func _fire(a: MonsterAttack) -> void:
	if a == _tuning().clap:
		for arm: Node3D in [arm_l, arm_r]:
			var tween := create_tween()
			tween.tween_property(arm, "rotation_degrees:x", -60.0, 0.08)
			tween.tween_property(arm, "rotation_degrees:x", 0.0, _scaled(a, a.end_lag))
		hit_area(clap_area, a)
		return
	aim_line.visible = false
	var point := _laser_end()
	Log.info("monster", "%s laser fires at (%.0f, %.0f, %.0f), %.1f m from %s" % [
		display_name, point.x, point.y, point.z, point.distance_to(target.center()) if target != null else 0.0, target.display_name if target != null else "nobody"])
	blast(point, a)


func _attack_cancelled(_a: MonsterAttack) -> void:
	aim_line.visible = false
	_arms(0.0, 0.2)


## Where the laser hits: the first world surface or hero along the aim, or its far end.
func _laser_end() -> Vector3:
	var from := eye.global_position
	var to := from + _aim_dir * _tuning().laser.range_max * 1.25
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD | Layers.HERO, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else to


func _update_line() -> void:
	var end := _laser_end()
	var width := _tuning().laser_width
	aim_line.global_position = eye.global_position
	aim_line.look_at(end, Vector3.UP if absf(_aim_dir.y) < 0.99 else Vector3.RIGHT)
	aim_line.scale = Vector3(width, width, maxf(eye.global_position.distance_to(end), 0.1))


func _arms(degrees: float, time: float) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(arm_l, "rotation_degrees:x", degrees, maxf(time, 0.05))
	tween.tween_property(arm_r, "rotation_degrees:x", degrees, maxf(time, 0.05))


## Online, snapshots also carry the aim line (the dodge telegraph) and the arms, which only the host animates.
func net_state() -> Array:
	return super() + [aim_line.visible, _aim_dir, arm_l.rotation.x]


func net_apply(state: Array) -> void:
	super(state)
	if state.size() < 5:
		return
	if bool(state[2]) != aim_line.visible:
		Log.info("monster", "%s aim line %s (copy)" % [display_name, "shows" if state[2] else "hides"])
	aim_line.visible = state[2]
	if aim_line.visible:
		_aim_dir = state[3]
		_update_line()
	arm_l.rotation.x = state[4]
	arm_r.rotation.x = state[4]
