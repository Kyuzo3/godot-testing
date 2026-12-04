class_name Monster
extends Actor
## Base of every monster. It targets the hero, walks to it on the navigation mesh (or flies), and runs
## its attacks as wind-up (the model glows: the telegraph) -> active -> end lag.
## A monster script lists its attacks in _attacks(), in the order it prefers them, and fills in _fire()
## (plus _active_tick() and _active_end() for attacks that last).
## Logs target changes, every attack start, fire, miss and cancel, and death. Movement is not logged per frame.
## Reads the move_speed stat every frame, so slows apply at once.

enum Phase { NONE, WINDUP, ACTIVE, RECOVER }

const BLAST_FX := preload("res://enemies/fx/blast_flash.tscn")

@export var tuning: MonsterTuning
## Overlay put on every mesh of the model while an attack winds up.
@export var telegraph_overlay: Material
## Overlay put on every mesh of the model while it dies.
@export var death_overlay: Material
## Flies: no gravity and no navigation mesh. _move_intent() then returns a full 3D velocity.
@export var flying: bool = false

var target: Actor
## False until it notices the hero (stage-start spawns). An unaware monster stands still.
var aware: bool = true
## The attack running now, or null.
var attack: MonsterAttack
var phase: Phase = Phase.NONE
var _phase_left: float = 0.0
## MonsterAttack -> seconds until it can be used again.
var _cooldowns: Dictionary = {}
var _think_left: float = 0.0
var _repath_left: float = 0.0
## Projectiles it fired. When it is removed they are cut loose so a late hit never names a freed attacker.
var _fired: Array[Projectile] = []
## Set by net_setup() when the host spawned it: applied in _ready once stats exist.
var _spawn_data: Dictionary = {}

@onready var model: Node3D = $Model
@onready var nav: NavigationAgent3D = get_node_or_null(^"NavigationAgent") as NavigationAgent3D


func _ready() -> void:
	team = Team.MONSTER
	add_to_group(&"monsters")
	tree_exiting.connect(_release_fired)
	health_changed.connect(_on_health_changed)
	if tuning == null:
		push_error("[monster] %s has no tuning resource" % name)
	if not flying and nav == null:
		push_error("[monster] %s walks but has no NavigationAgent node" % name)
	if _spawn_data.has("level"):
		stats.level = int(_spawn_data.level)
		model.rotation.y = float(_spawn_data.get("yaw", 0.0))


func _physics_process(delta: float) -> void:
	if not alive or tuning == null:
		return
	if Net.online() and not is_multiplayer_authority():
		# The host runs every monster; this copy is moved by NetSync.
		return
	_update_target()
	for a: MonsterAttack in _cooldowns:
		_cooldowns[a] = maxf(float(_cooldowns[a]) - delta, 0.0)
	var want := Vector3.ZERO
	if attack != null:
		_tick_attack(delta)
		if attack != null:
			want = _attack_move_intent(attack, delta)
	else:
		_think_left -= delta
		if _think_left <= 0.0:
			_think_left = tuning.think_interval
			_try_start_attack()
		if attack == null:
			want = _move_intent(delta)
	_apply_movement(want, delta)


# --- Overridable ------------------------------------------------------------

## Attacks in the order the monster prefers them. The first one that can be used starts.
func _attacks() -> Array[MonsterAttack]:
	return []


## Extra condition for an attack, on top of cooldown, range, sight and health.
func _extra_can_use(_a: MonsterAttack) -> bool:
	return true


## Called once when the attack starts winding up.
func _windup_start(_a: MonsterAttack) -> void:
	pass


## Called every frame of the wind-up. The default turns toward the target.
func _windup_tick(a: MonsterAttack, delta: float) -> void:
	if target != null and a.turn_speed > 0.0:
		face_direction(target.global_position - global_position, a.turn_speed, delta)


## The attack lands or fires, at the end of the wind-up.
func _fire(_a: MonsterAttack) -> void:
	pass


## Called every frame while a lasting attack is active.
func _active_tick(_a: MonsterAttack, _delta: float) -> void:
	pass


## Called when a lasting attack's active time is over.
func _active_end(_a: MonsterAttack) -> void:
	pass


## Called when an attack stops early (death). Clean up beams and markers here.
func _attack_cancelled(_a: MonsterAttack) -> void:
	pass


## Velocity the monster wants when not attacking. Ground monsters only use x and z.
func _move_intent(delta: float) -> Vector3:
	return chase_intent(delta)


## Velocity the monster wants while attacking. It stands still by default.
func _attack_move_intent(_a: MonsterAttack, _delta: float) -> Vector3:
	return Vector3.ZERO


# --- Target and movement ----------------------------------------------------

func _update_target() -> void:
	var found: Actor = Run.nearest_target(global_position)
	if not aware:
		# Looking is a ray cast: spread it over frames instead of every monster every frame.
		if found == null or (Engine.get_physics_frames() + get_instance_id()) % 10 != 0:
			return
		var distance := center().distance_to(found.center())
		if distance > tuning.awareness_range or not Targeting.has_line_of_sight(self, center(), found.center()):
			return
		notice("sees %s %.0f m away" % [found.display_name, distance])
	if found != target:
		target = found
		Log.info("monster", "%s %s" % [display_name, "targets %s" % target.display_name if target != null else "lost its target"])


## Makes an unaware monster start hunting, and logs why.
func notice(reason: String) -> void:
	if aware:
		return
	aware = true
	Log.info("monster", "%s notices the hero: %s" % [display_name, reason])


func _on_health_changed(current: float, maximum: float) -> void:
	if current < maximum and alive:
		notice("it was hit")


func move_speed() -> float:
	return stats.value(Stats.MOVE_SPEED)


func distance_to_target() -> float:
	return center().distance_to(target.center()) if target != null else INF


## Walks toward the target along the navigation mesh, and stops at tuning.stop_distance.
func chase_intent(delta: float) -> Vector3:
	if target == null:
		return Vector3.ZERO
	var to_target := target.global_position - global_position
	if distance_to_target() <= tuning.stop_distance:
		face_direction(to_target, tuning.turn_speed, delta)
		return Vector3.ZERO
	return path_intent(target.global_position, delta)


## Velocity along the navigation path toward `goal`, facing the way it walks.
func path_intent(goal: Vector3, delta: float) -> Vector3:
	var dir := goal - global_position
	if nav != null:
		_repath_left -= delta
		if _repath_left <= 0.0:
			_repath_left = tuning.repath_interval
			nav.target_position = goal
		if not nav.is_navigation_finished():
			dir = nav.get_next_path_position() - global_position
	dir.y = 0.0
	if dir.length() < 0.05:
		return Vector3.ZERO
	face_direction(dir, tuning.turn_speed, delta)
	return dir.normalized() * move_speed()


## Turns the model toward `direction` (only its horizontal part) at `turn_speed` degrees per second.
func face_direction(direction: Vector3, turn_speed: float, delta: float) -> void:
	if Vector2(direction.x, direction.z).length() < 0.01:
		return
	var goal := atan2(-direction.x, -direction.z)
	model.rotation.y = rotate_toward(model.rotation.y, goal, deg_to_rad(turn_speed) * delta)


## The way the model faces, flat.
func facing() -> Vector3:
	var f := -model.global_basis.z
	f.y = 0.0
	return f.normalized()


func _apply_movement(want: Vector3, delta: float) -> void:
	var step := tuning.acceleration * delta
	if flying:
		velocity = velocity.move_toward(want, step)
	else:
		var flat := Vector3(velocity.x, 0.0, velocity.z).move_toward(Vector3(want.x, 0.0, want.z), step)
		velocity.x = flat.x
		velocity.z = flat.z
		velocity.y -= tuning.gravity * delta
	move_and_slide()


# --- Attacks ----------------------------------------------------------------

func _try_start_attack() -> void:
	if target == null:
		return
	for a in _attacks():
		if can_use(a):
			_start_attack(a)
			return


func can_use(a: MonsterAttack) -> bool:
	if a == null or float(_cooldowns.get(a, 0.0)) > 0.0:
		return false
	if a.below_health_fraction < 1.0 and health > max_health() * a.below_health_fraction:
		return false
	var distance := distance_to_target()
	if distance < a.range_min or distance > a.range_max:
		return false
	if a.needs_line_of_sight and not Targeting.has_line_of_sight(self, center(), target.center()):
		return false
	return _extra_can_use(a)


func _start_attack(a: MonsterAttack) -> void:
	attack = a
	phase = Phase.WINDUP
	_cooldowns[a] = a.cooldown
	_phase_left = _scaled(a, a.windup)
	_set_overlay(telegraph_overlay)
	Log.info("monster", "%s winds up %s at %s (%.1f m, fires in %.2f s)" % [display_name, a.id, target.display_name, distance_to_target(), _phase_left])
	_windup_start(a)


func _tick_attack(delta: float) -> void:
	var a := attack
	match phase:
		Phase.WINDUP:
			_windup_tick(a, delta)
			_phase_left -= delta
			if _phase_left <= 0.0:
				_set_overlay(null)
				_fire(a)
				if attack != a:
					return
				if a.active_time > 0.0:
					phase = Phase.ACTIVE
					_phase_left = _scaled(a, a.active_time)
				else:
					_recover(a)
		Phase.ACTIVE:
			_active_tick(a, delta)
			_phase_left -= delta
			if _phase_left <= 0.0 and attack == a:
				_active_end(a)
				_recover(a)
		Phase.RECOVER:
			_phase_left -= delta
			if _phase_left <= 0.0:
				attack = null
				phase = Phase.NONE
				_think_left = 0.0


func _recover(a: MonsterAttack) -> void:
	phase = Phase.RECOVER
	_phase_left = _scaled(a, a.end_lag)


## Stops the running attack, if any, and logs why.
func cancel_attack(reason: String) -> void:
	if attack == null:
		return
	Log.info("monster", "%s %s cancelled: %s" % [display_name, attack.id, reason])
	var a := attack
	attack = null
	phase = Phase.NONE
	_set_overlay(null)
	_attack_cancelled(a)


func _scaled(a: MonsterAttack, seconds: float) -> float:
	if not a.scales_with_attack_speed:
		return seconds
	return seconds / maxf(stats.value(Stats.ATTACK_SPEED), 0.01)


## A hit from attack `a`, rolled from this monster's damage stat.
func make_damage(a: MonsterAttack) -> DamageInfo:
	return DamageInfo.from_attacker(self, a.damage_coefficient, a.id, a.proc_coefficient)


## Deals attack `a` to `victim`, pushed away from `from_point` by the attack's knockback.
func deal_to(victim: Actor, a: MonsterAttack, from_point: Vector3) -> float:
	var info := make_damage(a)
	info.position = victim.center()
	if a.knockback > 0.0:
		var away := victim.global_position - from_point
		away.y = 0.0
		info.force = away.normalized() * a.knockback + Vector3.UP * a.knockback * 0.35
	return Combat.deal(info, victim)


## Deals attack `a` to every enemy body inside `area` (a hitbox in the monster's scene). Returns the number hit.
func hit_area(area: Area3D, a: MonsterAttack) -> int:
	var count := 0
	for body in area.get_overlapping_bodies():
		var victim := body as Actor
		if victim != null and victim.alive and is_enemy_of(victim):
			deal_to(victim, a, global_position)
			count += 1
	if count == 0:
		Log.info("monster", "%s %s missed" % [display_name, a.id])
	return count


## Deals attack `a` to every enemy within its blast_radius of `point`, with a flash. Returns the number hit.
func blast(point: Vector3, a: MonsterAttack) -> int:
	if Net.online():
		_blast_fx.rpc(point, a.blast_radius)
	else:
		_blast_fx(point, a.blast_radius)
	var victims := Targeting.enemies_near(self, point, a.blast_radius)
	for victim in victims:
		deal_to(victim, a, point)
	if victims.is_empty():
		Log.info("monster", "%s %s blast missed" % [display_name, a.id])
	return victims.size()


@rpc("authority", "call_local", "unreliable")
func _blast_fx(point: Vector3, radius: float) -> void:
	var fx := BLAST_FX.instantiate() as BlastFlash
	get_tree().current_scene.add_child(fx)
	fx.play(point, radius)


## Fires the attack's projectile scene from `from` toward `toward`. Returns it, or null if the scene is missing.
func fire_projectile(a: MonsterAttack, from: Vector3, toward: Vector3, homing: Actor = null) -> Projectile:
	if a.scene == null:
		push_error("[monster] %s %s has no projectile scene" % [display_name, a.id])
		return null
	var shot := a.scene.instantiate() as Projectile
	if shot == null:
		push_error("[monster] %s %s scene is not a Projectile" % [display_name, a.id])
		return null
	shot.speed = a.projectile_speed
	shot.lifetime = a.projectile_lifetime
	get_tree().current_scene.add_child(shot)
	shot.launch(from, toward, make_damage(a), homing)
	_fired.append(shot)
	shot.tree_exiting.connect(func() -> void: _fired.erase(shot))
	return shot


## Projectiles it fired that are still flying.
func shots_in_flight() -> int:
	return _fired.size()


## Puts `overlay` on every mesh of the model (null clears it).
func _set_overlay(overlay: Material) -> void:
	for node in model.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).material_overlay = overlay


func _release_fired() -> void:
	for shot in _fired:
		if is_instance_valid(shot) and shot.info != null:
			shot.info.attacker = null
	_fired.clear()


# --- Network -----------------------------------------------------------------

## The host spawned it through Net.spawn: rewards, awareness, level and facing.
func net_setup(data: Dictionary) -> void:
	_spawn_data = data
	aware = data.get("aware", true)
	gold_reward = data.get("gold", gold_reward)
	xp_reward = data.get("xp", xp_reward)


## Facing and attack phase (copies glow while it winds up).
func net_state() -> Array:
	return [model.rotation.y, phase]


func net_apply(state: Array) -> void:
	if state.size() < 2:
		return
	model.rotation.y = state[0]
	var p := int(state[1]) as Phase
	if p != phase:
		phase = p
		_set_overlay(telegraph_overlay if phase == Phase.WINDUP else null)


# --- Death ------------------------------------------------------------------

func _on_death(info: DamageInfo) -> void:
	cancel_attack("died")
	collision_layer = 0
	velocity = Vector3.ZERO
	Log.info("monster", "%s died (level %d, killed by %s)" % [display_name, stats.level, info.source if info != null else "unknown"])
	_set_overlay(death_overlay)
	var time := tuning.death_time if tuning != null else 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(model, "scale", Vector3.ONE * 0.05, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(model, "position", model.position + Vector3.DOWN * 0.5, time)
	tween.chain().tween_callback(queue_free)
