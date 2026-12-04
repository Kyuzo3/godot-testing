class_name Colossus
extends Monster
## Tor Colossus: a towering stone giant, the teleporter boss. It walks slowly toward the hero and:
##   fist   a ring tracks the hero, locks, then a stone fist bursts up inside it
##   beam   (under 95% health) charges an aiming line, then sweeps a ticking beam that turns slowly
##   shard  (under 60% health) raises a floating shard that fires homing bolts for a while
## Role: the stage-1 stone-titan boss (REFERENCE.md §6).
## Online the host runs it. Other machines see its fist and shard as copies (Net.show_copy), the fist
## driven by _fist_event(); the beam and the arms come with its snapshots (net_state()).

## What the host's fist does next, sent to the copies.
enum FistEvent { LOCK, STRIKE, CANCEL }
## Beam look in snapshots.
enum BeamLook { HIDDEN, CHARGING, FIRING }

## The fist ring in play: the real one on the host, the copy elsewhere.
var _fist: ColossusFist
var _beam_dir: Vector3 = Vector3.FORWARD
var _ticks_left: int = 0
var _tick_timer: float = 0.0
var _shards: Array[ColossusShard] = []

@onready var eye: Marker3D = $Model/Head/Eye
@onready var beam_node: Node3D = $Beam
@onready var arm_l: Node3D = $Model/ArmL
@onready var arm_r: Node3D = $Model/ArmR


func _tuning() -> ColossusTuning:
	return tuning as ColossusTuning


func _ready() -> void:
	super()
	beam_node.visible = false


func _attacks() -> Array[MonsterAttack]:
	return [_tuning().shard, _tuning().beam, _tuning().fist]


# --- Wind-up ----------------------------------------------------------------

func _windup_start(a: MonsterAttack) -> void:
	var t := _tuning()
	if a == t.fist:
		_raise_arms(-150.0, _scaled(a, a.windup))
		if a.scene == null:
			push_error("[monster] %s fist has no scene" % display_name)
			return
		_fist = a.scene.instantiate() as ColossusFist
		get_tree().current_scene.add_child(_fist)
		_fist.setup(target.global_position, a.blast_radius)
		Net.show_copy(a.scene.resource_path, _fist.global_transform, &"setup_copy", [get_path(), target.get_path(), target.global_position, a.blast_radius])
	elif a == t.beam:
		_beam_dir = (target.center() - eye.global_position).normalized()
		beam_node.visible = true
		_update_beam(t.beam_width * 0.1)
	elif a == t.shard:
		_raise_arms(-90.0, _scaled(a, a.windup))


func _windup_tick(a: MonsterAttack, delta: float) -> void:
	super(a, delta)
	var t := _tuning()
	if a == t.fist and _fist != null and target != null:
		_fist.follow(target.global_position)
	elif a == t.beam:
		_turn_beam(t.beam_charge_turn_speed, delta)
		_update_beam(t.beam_width * 0.1)


# --- Firing -----------------------------------------------------------------

func _fire(a: MonsterAttack) -> void:
	var t := _tuning()
	if a == t.fist:
		if _fist != null:
			_fist.lock()
			_send_fist(FistEvent.LOCK, _fist.global_position)
			Log.info("monster", "%s fist locked at (%.0f, %.0f, %.0f), %.1f m from %s" % [
				display_name, _fist.global_position.x, _fist.global_position.y, _fist.global_position.z,
				_fist.global_position.distance_to(target.global_position) if target != null else 0.0, target.display_name if target != null else "nobody"])
	elif a == t.beam:
		_ticks_left = a.shots
		_tick_timer = 0.0
		Log.info("monster", "%s beam fires: %d ticks over %.1f s" % [display_name, a.shots, _scaled(a, a.active_time)])
	elif a == t.shard:
		_raise_arms(0.0, 0.4)
		_spawn_shard(a)


func _active_tick(a: MonsterAttack, delta: float) -> void:
	var t := _tuning()
	if a != t.beam:
		return
	_turn_beam(t.beam_fire_turn_speed, delta)
	_update_beam(t.beam_width)
	_tick_timer -= delta
	while _ticks_left > 0 and _tick_timer <= 0.0:
		_beam_tick(a)
		_ticks_left -= 1
		_tick_timer += _scaled(a, a.shot_interval)


func _active_end(a: MonsterAttack) -> void:
	var t := _tuning()
	if a == t.fist:
		_raise_arms(0.0, 0.3)
		if _fist != null:
			var hit := blast(_fist.global_position + Vector3.UP * 1.0, a)
			Log.info("monster", "%s fist burst up, %d hit" % [display_name, hit])
			_fist.strike()
			_send_fist(FistEvent.STRIKE, _fist.global_position)
			_fist = null
	elif a == t.beam:
		beam_node.visible = false
		Log.info("monster", "%s beam ends" % display_name)


func _attack_cancelled(_a: MonsterAttack) -> void:
	beam_node.visible = false
	_raise_arms(0.0, 0.2)
	if _fist != null:
		_send_fist(FistEvent.CANCEL, _fist.global_position)
		_fist.queue_free()
		_fist = null


# --- Beam -------------------------------------------------------------------

func _turn_beam(turn_speed: float, delta: float) -> void:
	if target == null:
		return
	var wanted := (target.center() - eye.global_position).normalized()
	var angle := _beam_dir.angle_to(wanted)
	if angle > 0.0001:
		_beam_dir = _beam_dir.slerp(wanted, minf(deg_to_rad(turn_speed) * delta / angle, 1.0)).normalized()
	face_direction(_beam_dir, tuning.turn_speed, delta)


## Points the beam mesh from the eye along the beam direction, to the first world surface or the hero.
func _update_beam(width: float) -> void:
	var hit := _beam_ray()
	var end: Vector3 = hit.position if not hit.is_empty() else eye.global_position + _beam_dir * _beam_length()
	beam_node.global_position = eye.global_position
	beam_node.look_at(end, Vector3.UP if absf(_beam_dir.y) < 0.99 else Vector3.RIGHT)
	beam_node.scale = Vector3(width, width, maxf(eye.global_position.distance_to(end), 0.1))


func _beam_tick(a: MonsterAttack) -> void:
	var hit := _beam_ray()
	var victim := hit.get("collider") as Actor
	if victim != null and victim.alive and is_enemy_of(victim):
		deal_to(victim, a, eye.global_position)


func _beam_ray() -> Dictionary:
	var from := eye.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + _beam_dir * _beam_length(), Layers.WORLD | Layers.HERO, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)


func _beam_length() -> float:
	return _tuning().beam.range_max * 1.25


# --- Shard ------------------------------------------------------------------

func _spawn_shard(a: MonsterAttack) -> void:
	var t := _tuning()
	if t.shard_scene == null:
		push_error("[monster] %s has no shard scene" % display_name)
		return
	var shard := t.shard_scene.instantiate() as ColossusShard
	get_tree().current_scene.add_child(shard)
	shard.global_position = model.global_transform * t.shard_offset
	shard.start(self, a, t.shard_lifetime, t.shard_bolt_turn_rate)
	# The copy only floats and crumbles: the bolts it fires here are shown by Projectile itself.
	Net.show_copy(t.shard_scene.resource_path, shard.global_transform, &"start_copy", [get_path(), t.shard_lifetime])
	_shards.append(shard)
	shard.tree_exiting.connect(func() -> void: _shards.erase(shard))
	Log.info("monster", "%s raises a shard: %d bolts, one per %.1f s, for %.0f s" % [display_name, a.shots, a.shot_interval, t.shard_lifetime])


# --- Look and death ---------------------------------------------------------

func _raise_arms(degrees: float, time: float) -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(arm_l, "rotation_degrees:x", degrees, maxf(time, 0.05))
	tween.tween_property(arm_r, "rotation_degrees:x", degrees, maxf(time, 0.05))


func _on_death(info: DamageInfo) -> void:
	for shard in _shards.duplicate():
		if is_instance_valid(shard):
			shard.crumble("its colossus died")
	super(info)


# --- Network ----------------------------------------------------------------

## Host: tells the fist copies on the other machines what the real fist just did.
func _send_fist(event: FistEvent, point: Vector3) -> void:
	if Net.online() and is_multiplayer_authority():
		_fist_event.rpc(event, point)


@rpc("authority", "call_remote", "reliable")
func _fist_event(event: int, point: Vector3) -> void:
	if not is_instance_valid(_fist):
		Log.info("monster", "%s fist %s: no fist copy here" % [display_name, FistEvent.keys()[event]])
		return
	match event:
		FistEvent.LOCK:
			_fist.lock_at(point)
		FistEvent.STRIKE:
			_fist.global_position = point
			_fist.strike()
			_fist = null
		FistEvent.CANCEL:
			_fist.queue_free()
			_fist = null


## A fist copy made by Net.show_copy registers here, so the host's _fist_event() reaches it.
func adopt_fist_copy(fist: ColossusFist) -> void:
	if is_instance_valid(_fist) and _fist != fist:
		_fist.queue_free()
	_fist = fist


## Snapshots also carry the beam (look and direction) and the arms, which only the host animates.
func net_state() -> Array:
	var look := BeamLook.HIDDEN
	if beam_node.visible:
		look = BeamLook.FIRING if phase == Phase.ACTIVE else BeamLook.CHARGING
	return super() + [look, _beam_dir, arm_l.rotation.x]


func net_apply(state: Array) -> void:
	super(state)
	if state.size() < 5:
		return
	var look := int(state[2]) as BeamLook
	if (look != BeamLook.HIDDEN) != beam_node.visible:
		Log.info("monster", "%s beam %s (copy)" % [display_name, "shows" if look != BeamLook.HIDDEN else "ends"])
	beam_node.visible = look != BeamLook.HIDDEN
	if beam_node.visible:
		_beam_dir = state[3]
		_update_beam(_tuning().beam_width * (1.0 if look == BeamLook.FIRING else 0.1))
	arm_l.rotation.x = state[4]
	arm_r.rotation.x = state[4]
