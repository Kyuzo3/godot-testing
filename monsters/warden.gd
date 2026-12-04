extends Monster
## Warden: a big blind gunman after the reference's Huntsman (REFERENCE §6.5). 250 HP.
## It hears five times as far as others. A noise within shoot_range in a clear line: it aims, then
## fires one heavy shot at the spot. Farther noises it walks to and listens. After a few shots it
## leaves the area for a while. Crouch-walking is silent, so it never hears a crouched player.
## Numbers: WardenTuning (monsters/warden.tres).

var _aim_point: Vector3
var _shots: int = 0
var _deaf_until: float = 0.0


func _wt() -> WardenTuning:
	return tuning as WardenTuning


func _heard(pos: Vector3, distance: float, reason: String) -> void:
	var t := _wt()
	if t == null:
		super._heard(pos, distance, reason)
		return
	if Grabbable.now() < _deaf_until:
		return
	var aim := pos + Vector3.UP * t.aim_height
	if distance <= t.shoot_range and _clear_line(eye.global_position, aim):
		_aim_point = aim
		_last_seen = pos
		_change_state(State.ATTACK, "heard %s %.1f m away in a clear line: aims" % [reason, distance])
		return
	super._heard(pos, distance, reason)


func _start_attack() -> void:
	var t := _wt()
	_timer = randf_range(t.aim_seconds.x, t.aim_seconds.y) if t != null else tuning.attack_windup


func _attack_process(delta: float) -> bool:
	_face(_aim_point - global_position, delta)
	_timer -= delta
	if _timer > 0.0:
		return false
	if _attack_landed:
		return true
	_attack_landed = true
	_timer = tuning.attack_cooldown
	_fire()
	return false


func _fire() -> void:
	var t := _wt()
	var from := eye.global_position
	var dir := (_aim_point - from).normalized()
	var reach := (t.shoot_range if t != null else 12.0) + 2.0
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * reach, Layers.WORLD | Layers.PLAYER | Layers.MONSTER | Layers.ITEM)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	_shots += 1
	if hit.is_empty():
		Log.info("monster", "%s fires (shot %d): hits nothing" % [name, _shots])
		return
	var collider := hit.collider as Node
	var h := Health.of(collider)
	if h == null:
		Log.info("monster", "%s fires (shot %d): hits %s" % [name, _shots, collider.name])
		return
	Log.info("monster", "%s fires (shot %d): hits %s for %.0f" % [name, _shots, collider.name, tuning.attack_damage])
	h.hurt(tuning.attack_damage, self, "%s %s" % [tuning.display_name, tuning.attack_name])


func _after_attack() -> void:
	var t := _wt()
	if t != null and _shots >= t.shots_before_leave:
		_shots = 0
		_deaf_until = Grabbable.now() + t.leave_seconds
		_change_state(State.WANDER, "fired %d shots: leaves the area for %.0f s" % [t.shots_before_leave, t.leave_seconds])
		_set_target(_random_nav_point(global_position, t.leave_distance))
		return
	_set_target(_last_seen)
	_change_state(State.INVESTIGATE, "shot fired, goes to listen where it aimed")
