extends Monster
## Nibbler: a small pack monster after the reference's Gnome (REFERENCE §6.5). Comes in packs, 20 HP.
## It prefers loot to players: while roaming it walks to unheld valuables nearby and chips them with
## its pick (a knock, so the item loses value and makes noise). One that spots the player alerts the pack.
## Numbers: NibblerTuning (monsters/nibbler.tres).

var _loot: Valuable = null
var _loot_look: float = 0.0
var _swing_timer: float = 0.0


func _nt() -> NibblerTuning:
	return tuning as NibblerTuning


func _process_wander(delta: float) -> void:
	if not _go_for_loot(delta):
		super._process_wander(delta)


func _process_investigate(delta: float) -> void:
	if not _go_for_loot(delta):
		super._process_investigate(delta)


## Handles loot this frame; returns false when there is none to go for.
func _go_for_loot(delta: float) -> bool:
	var t := _nt()
	if t == null:
		return false
	if _loot != null and (not is_instance_valid(_loot) or _loot.broken or _loot.holder != null):
		var why := "someone holds it" if is_instance_valid(_loot) and not _loot.broken else "it is gone"
		Log.info("monster", "%s stops going for loot: %s" % [name, why])
		_set_loot(null)
		_has_target = false
	if _loot == null:
		_loot_look -= delta
		if _loot_look > 0.0:
			return false
		_loot_look = t.loot_look_interval
		_set_loot(_find_loot(t))
		if _loot == null:
			return false
		Log.info("monster", "%s spots %s %.1f m away: goes to chip it" % [name, _loot.display_name, _ground_distance(_loot.global_position)])
		_swing_timer = 0.0
	if _ground_distance(_loot.global_position) > t.swing_reach:
		_set_target(_loot.global_position)
		_walk(tuning.wander_speed, delta)
		return true
	_face(_loot.global_position - global_position, delta)
	_swing_timer -= delta
	if _swing_timer <= 0.0:
		_swing_timer = t.swing_interval
		var dir := _loot.global_position - global_position
		dir.y = 0.0
		Log.info("monster", "%s swings its %s at %s" % [name, tuning.attack_name, _loot.display_name])
		_loot.sleeping = false
		_loot.linear_velocity += (dir.normalized() * 0.6 + Vector3.UP * 0.8).normalized() * t.swing_speed
	return true


func _find_loot(t: NibblerTuning) -> Valuable:
	var best: Valuable = null
	var best_d := t.loot_sense_range
	for node in get_tree().get_nodes_in_group(&"valuables"):
		var v := node as Valuable
		if v == null or v.broken or v.holder != null or v is MonsterOrb:
			continue
		var d := _ground_distance(v.global_position)
		if d < best_d and _clear_line(eye.global_position, v.global_position):
			best = v
			best_d = d
	return best


## Its own swings must not hurt it: the item it chips passes through it (core knock damage
## would hurt a Nibbler touching a heavy item it knocks).
func _set_loot(v: Valuable) -> void:
	if _loot != null and is_instance_valid(_loot):
		remove_collision_exception_with(_loot)
	_loot = v
	if _loot != null:
		add_collision_exception_with(_loot)


## Busy chipping loot, it ignores noise (its own pack's knocks among them).
func _heard(pos: Vector3, distance: float, reason: String) -> void:
	if _loot != null and is_instance_valid(_loot):
		return
	super._heard(pos, distance, reason)


func _exit_state(s: State) -> void:
	super._exit_state(s)
	if s in [State.WANDER, State.INVESTIGATE]:
		_set_loot(null)


func _on_spotted(p: Player) -> void:
	var t := _nt()
	if t == null:
		return
	for node in get_tree().get_nodes_in_group(&"monsters"):
		var m := node as Monster
		if m == null or m == self or m.tuning != tuning or not m.is_alive():
			continue
		if m.global_position.distance_to(global_position) <= t.pack_alert_radius:
			m.alert(p.global_position, "alerted by %s" % name)
