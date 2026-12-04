class_name Monster
extends CharacterBody3D
## Base of every monster: a body that walks the navigation mesh, listens to Hearing, looks for the
## player, chases, attacks, gets stunned by hard hits, dies and drops an orb (REFERENCE §6).
## States: dormant -> wander -> investigate (heard a noise) -> chase (saw the player) -> attack
## -> search (lost track) -> wander. Stunned and dead can come from any state.
## Every state change is logged with its reason. Kinds override the _hooks for their own behaviour.
## The scene holds: BodyShape, NavigationAgent3D, Health, Eye (Marker3D, where it sees from), Visual.

enum State { DORMANT, WANDER, INVESTIGATE, CHASE, SEARCH, ATTACK, STUNNED, DEAD }

signal state_changed(monster: Monster, from: State, to: State, reason: String)
signal killed(monster: Monster, reason: String)
signal orb_dropped(monster: Monster, orb: Valuable)

## This kind's numbers (monsters/<name>.tres).
@export var tuning: MonsterTuning

@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var health: Health = $Health
@onready var eye: Node3D = $Eye

var state: State = State.WANDER
## Set by the director before the monster enters the tree.
var dormant_seconds: float = 0.0
## While dormant, the player this close wakes it (0: only the timer or a noise wakes it).
var wake_distance: float = 0.0
## False once this kind has dropped its orb limit this level (the director decides).
var may_drop_orb: bool = true

var _timer: float = 0.0
var _state_time: float = 0.0
var _move_target: Vector3
var _has_target: bool = false
var _arrived: bool = false
var _walk_time: float = 0.0
var _want: Vector3 = Vector3.ZERO
var _detect: float = 0.0
var _sees_player: bool = false
var _player_dist: float = INF
var _since_seen: float = 0.0
var _last_seen: Vector3
var _sense_timer: float = 0.0
var _attack_landed: bool = false
var _home: Vector3


func _ready() -> void:
	if tuning == null:
		push_error("[monster] %s has no MonsterTuning; using defaults" % name)
		tuning = MonsterTuning.new()
	collision_layer = Layers.MONSTER
	collision_mask = Layers.WORLD | Layers.PLAYER | Layers.ITEM
	add_to_group(&"monsters")
	health.max_health = tuning.max_health
	health.current = tuning.max_health
	health.invulnerable_seconds = tuning.hit_cooldown
	health.hurt_taken.connect(_on_hurt)
	health.died.connect(_on_died)
	Hearing.made.connect(_on_noise)
	_home = global_position
	_timer = 0.0
	if dormant_seconds > 0.0:
		state = State.DORMANT
		_timer = dormant_seconds
	Log.info("monster", "%s spawned at (%.1f, %.1f, %.1f): %s, %.0f HP%s" % [name, global_position.x, global_position.y, global_position.z,
		"dormant %.0f s (wakes within %.0f m)" % [dormant_seconds, wake_distance] if state == State.DORMANT else "awake", tuning.max_health,
		"" if may_drop_orb else ", orb limit reached"])


# --- public -------------------------------------------------------------------------------------

func is_alive() -> bool:
	return state != State.DEAD


## True when it has no walk target or has reached it.
func arrived() -> bool:
	return _arrived or not _has_target


func state_name() -> String:
	return (State.keys()[state] as String).to_lower()


## Puts it to sleep where it stands (director spawns, scenarios).
func sleep(seconds: float, wake_within: float, reason: String) -> void:
	dormant_seconds = seconds
	wake_distance = wake_within
	_change_state(State.DORMANT, reason)


## Another monster (a pack mate) or the director points it at the player.
func alert(at: Vector3, reason: String) -> void:
	if state in [State.DEAD, State.STUNNED, State.ATTACK, State.CHASE] or tuning.blind:
		return
	_last_seen = at
	_since_seen = 0.0
	_change_state(State.CHASE, reason)


# --- frame --------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		return
	_state_time += delta
	_want = Vector3.ZERO
	_sense(delta)
	match state:
		State.DORMANT: _process_dormant(delta)
		State.WANDER: _process_wander(delta)
		State.INVESTIGATE: _process_investigate(delta)
		State.CHASE: _process_chase(delta)
		State.SEARCH: _process_search(delta)
		State.ATTACK:
			if _attack_process(delta):
				_after_attack()
		State.STUNNED: _process_stunned(delta)
	_move(delta)


func _move(delta: float) -> void:
	velocity.x = _want.x
	velocity.z = _want.z
	if tuning.floats:
		velocity.y = 0.0
	elif is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= tuning.gravity * delta
	move_and_slide()
	# A floater keeps the height it spawned at; bumps and push-outs must not sink or lift it.
	# (Attacks may place it elsewhere, such as a face it latches onto.)
	if tuning.floats and state != State.ATTACK:
		global_position.y = _home.y


# --- senses -------------------------------------------------------------------------------------

func player() -> Player:
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null or p.health.dead:
		return null
	return p


func _sense(delta: float) -> void:
	var p := player()
	if p == null or Haul.state == Haul.State.LOST:
		_sees_player = false
		_player_dist = INF
		return
	_player_dist = _ground_distance(p.global_position)
	_sense_timer -= delta
	if _sense_timer <= 0.0:
		_sense_timer = tuning.sense_interval
		_sees_player = can_see(p)
	if _sees_player:
		_detect += delta
		_since_seen = 0.0
		_last_seen = p.global_position
	else:
		_detect = maxf(_detect - tuning.detect_decay * delta, 0.0)
		_since_seen += delta
	if state in [State.WANDER, State.INVESTIGATE, State.SEARCH]:
		_check_detection(p)


func _check_detection(p: Player) -> void:
	if tuning.blind:
		return
	var near := tuning.proximity_radius_crouched if p.crouching else tuning.proximity_radius
	if _player_dist <= near and _clear_line(eye.global_position, p.eye_position()):
		_spot(p, "noticed the player %.1f m away" % _player_dist)
		return
	var needed := tuning.detect_seconds_crouched if p.crouching else tuning.detect_seconds
	if _sees_player and _detect >= needed:
		_spot(p, "saw the player%s for %.1f s at %.1f m" % [" (crouched)" if p.crouching else "", _detect, _player_dist])


func _spot(p: Player, reason: String) -> void:
	_last_seen = p.global_position
	_since_seen = 0.0
	_change_state(State.CHASE, reason)
	_on_spotted(p)


## Whether it sees `p` now: in range, inside the view cone and a clear line from the eye.
## Crouching shrinks range and cone (REFERENCE §6.3).
func can_see(p: Player) -> bool:
	return sight_blocker(p).is_empty()


## Why it does not see `p` now ("" when it does): blind, out of range, outside the cone, or what blocks the line.
func sight_blocker(p: Player) -> String:
	if tuning.blind:
		return "blind"
	var from := eye.global_position
	var target := p.eye_position()
	var factor := tuning.crouch_sight_factor if p.crouching else 1.0
	var to := target - from
	if to.length() > tuning.sight_range * factor:
		return "out of range (%.1f > %.1f m)" % [to.length(), tuning.sight_range * factor]
	var flat := Vector3(to.x, 0.0, to.z)
	var forward := -global_basis.z
	forward.y = 0.0
	var angle := rad_to_deg(forward.angle_to(flat))
	if flat.length() > 0.1 and angle > tuning.sight_cone_degrees * factor * 0.5:
		return "outside the view cone (%.0f deg off)" % angle
	var hit := _ray(from, target)
	if not hit.is_empty():
		return "line blocked by %s" % (hit.collider as Node).name
	return ""


func _clear_line(from: Vector3, to: Vector3) -> bool:
	return _ray(from, to).is_empty()


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func _on_noise(pos: Vector3, radius: float, source: Node, reason: String) -> void:
	if state in [State.DEAD, State.STUNNED, State.ATTACK, State.CHASE]:
		return
	if source == self or source is Monster:
		return
	var d := global_position.distance_to(pos)
	if d > radius * tuning.hearing_factor:
		return
	_heard(pos, d, reason)


## A noise it can hear. Default: walk to it (REFERENCE §6.3: noise alone never attacks).
func _heard(pos: Vector3, distance: float, reason: String) -> void:
	if state == State.INVESTIGATE:
		if pos.distance_to(_move_target) >= tuning.retarget_distance:
			Log.info("monster", "%s heard %s %.1f m away: walks there instead" % [name, reason, distance])
			_set_target(pos)
		return
	_set_target(pos)
	_change_state(State.INVESTIGATE, "heard %s %.1f m away" % [reason, distance])


# --- states -------------------------------------------------------------------------------------

func _change_state(to: State, reason: String) -> void:
	if to == state and to != State.DORMANT:
		return
	var from := state
	_exit_state(from)
	state = to
	_state_time = 0.0
	Log.info("monster", "%s %s -> %s" % [name, reason, state_name()])
	_enter_state(to)
	state_changed.emit(self, from, to, reason)


func _enter_state(s: State) -> void:
	match s:
		State.DORMANT:
			_timer = dormant_seconds
			_has_target = false
		State.WANDER:
			_has_target = false
			_timer = 0.0
		State.INVESTIGATE:
			_timer = randf_range(tuning.investigate_wait.x, tuning.investigate_wait.y)
		State.CHASE:
			_detect = 0.0
		State.SEARCH:
			_set_target(_last_seen)
			_timer = tuning.search_seconds
		State.ATTACK:
			_attack_landed = false
			_start_attack()
		State.STUNNED:
			_timer = tuning.stun_seconds


func _exit_state(s: State) -> void:
	if s == State.ATTACK:
		_end_attack()


func _process_dormant(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_change_state(State.WANDER, "idle time over")
	elif wake_distance > 0.0 and _player_dist <= wake_distance:
		_change_state(State.WANDER, "woken: player %.1f m away" % _player_dist)


func _process_wander(delta: float) -> void:
	if not _has_target:
		_timer -= delta
		if _timer <= 0.0:
			_set_target(_random_nav_point(global_position, tuning.wander_radius))
			Log.info("monster", "%s wanders to (%.1f, %.1f)" % [name, _move_target.x, _move_target.z])
		return
	if _walk(tuning.wander_speed, delta):
		_has_target = false
		_timer = randf_range(tuning.wander_pause.x, tuning.wander_pause.y)


func _process_investigate(delta: float) -> void:
	if not _arrived:
		_walk(tuning.investigate_speed, delta)
		return
	_timer -= delta
	if _timer <= 0.0:
		_change_state(State.WANDER, "nothing found at the noise")


func _process_chase(delta: float) -> void:
	var p := player()
	if p == null:
		_change_state(State.WANDER, "the player is gone")
		return
	if _since_seen >= tuning.lose_track_seconds:
		_change_state(State.SEARCH, "lost sight of the player for %.1f s" % _since_seen)
		return
	if _sees_player:
		_face(p.global_position - global_position, delta)
	if _player_dist <= tuning.attack_range and _attack_ready(p):
		_change_state(State.ATTACK, "player %.1f m away" % _player_dist)
		return
	_set_target(_last_seen)
	_walk(tuning.chase_speed, delta)


func _process_search(delta: float) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_change_state(State.WANDER, "gave up the search after %.0f s" % tuning.search_seconds)
		return
	if not _has_target or _walk(tuning.investigate_speed, delta):
		_set_target(_random_nav_point(_last_seen, tuning.search_radius))


func _process_stunned(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	var p := player()
	if p != null and not tuning.blind:
		# Whoever hit it is the player: it comes for them (REFERENCE §6.4, hits aggro).
		_last_seen = p.global_position
		_since_seen = 0.0
		_change_state(State.CHASE, "recovered from the stun, angry")
	else:
		_change_state(State.WANDER, "recovered from the stun")


func _after_attack() -> void:
	var p := player()
	if p == null:
		_change_state(State.WANDER, "the player is dead")
	elif tuning.blind:
		_set_target(_last_seen)
		_change_state(State.INVESTIGATE, "attack over, goes to listen")
	else:
		_change_state(State.CHASE, "attack over")


# --- attack hooks (kinds override) --------------------------------------------------------------

## Whether it may start an attack on `p` now.
func _attack_ready(p: Player) -> bool:
	return _sees_player or _player_dist <= tuning.proximity_radius


## Called on entering ATTACK.
func _start_attack() -> void:
	_timer = tuning.attack_windup


## Runs the attack each frame; returns true when it is over. Default: wind up, hit, recover.
func _attack_process(delta: float) -> bool:
	var p := player()
	if p != null:
		_face(p.global_position - global_position, delta)
	_timer -= delta
	if _timer > 0.0:
		return false
	if _attack_landed:
		return true
	_attack_landed = true
	_timer = tuning.attack_cooldown
	_perform_attack(p)
	return false


## The blow itself. Default: melee on the player if still within reach.
func _perform_attack(p: Player) -> void:
	if p == null:
		return
	var d := _ground_distance(p.global_position)
	if d > tuning.attack_range + tuning.attack_reach_slack:
		Log.info("monster", "%s %s missed: player stepped away to %.1f m" % [name, tuning.attack_name, d])
		return
	Log.info("monster", "%s %s hits the player for %.0f" % [name, tuning.attack_name, tuning.attack_damage])
	Health.of(p).hurt(tuning.attack_damage, self, "%s %s" % [tuning.display_name, tuning.attack_name])


## Called when leaving ATTACK (also when a stun cuts it short).
func _end_attack() -> void:
	pass


## Called when it spots the player (packs alert each other here).
func _on_spotted(_p: Player) -> void:
	pass


# --- damage and death ---------------------------------------------------------------------------

func _on_hurt(amount: float, _source: Node, reason: String) -> void:
	# A killing blow: died() follows this signal, so no stun first.
	if state == State.DEAD or health.dead or health.current <= 0.0:
		return
	if amount >= tuning.stun_min_damage:
		_change_state(State.STUNNED, "stunned %.1f s by %s (%.0f damage)" % [tuning.stun_seconds, reason, amount])
		return
	Log.info("monster", "%s shrugs off %.0f from %s: below its stun threshold %.0f" % [name, amount, reason, tuning.stun_min_damage])
	var p := player()
	if p != null and state in [State.DORMANT, State.WANDER, State.INVESTIGATE, State.SEARCH] and not tuning.blind:
		_last_seen = p.global_position
		_since_seen = 0.0
		_change_state(State.CHASE, "hurt by %s" % reason)


func _on_died(_source: Node, reason: String) -> void:
	_change_state(State.DEAD, "killed by %s" % reason)
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = Layers.WORLD
	_drop_orb()
	killed.emit(self, reason)
	await get_tree().create_timer(tuning.corpse_seconds).timeout
	queue_free()


func _drop_orb() -> void:
	if tuning.orb_scene == null or tuning.orb_value.y <= 0:
		Log.info("monster", "%s drops no orb: its kind has none" % name)
		return
	if not may_drop_orb:
		Log.info("monster", "%s drops no orb: its kind dropped its limit this level" % name)
		return
	var orb := tuning.orb_scene.instantiate() as Valuable
	if orb == null:
		push_error("[monster] %s orb_scene is not a Valuable" % name)
		return
	var value := randi_range(tuning.orb_value.x, tuning.orb_value.y)
	orb.base_value = value
	orb.display_name = "%s Orb" % tuning.display_name
	var parent := get_tree().current_scene if get_tree().current_scene != null else get_parent()
	parent.add_child(orb)
	orb.global_position = eye.global_position
	Log.info("monster", "%s drops %s worth %d" % [name, orb.display_name, value])
	orb_dropped.emit(self, orb)


# --- movement helpers ---------------------------------------------------------------------------

func _set_target(point: Vector3) -> void:
	if _has_target and point.distance_to(_move_target) < 0.3:
		return
	_move_target = point
	_has_target = true
	_arrived = false
	_walk_time = 0.0
	agent.target_position = point


## Steps toward the target along the navigation path. Returns true once arrived (or given up).
func _walk(speed: float, delta: float) -> bool:
	if not _has_target or _arrived:
		return true
	if _ground_distance(_move_target) <= tuning.arrive_distance:
		_arrived = true
		return true
	_walk_time += delta
	if _walk_time > tuning.give_up_seconds and state != State.CHASE:
		Log.info("monster", "%s gives up walking to (%.1f, %.1f): not there after %.0f s" % [name, _move_target.x, _move_target.z, _walk_time])
		_arrived = true
		return true
	var next := agent.get_next_path_position()
	var to := next - global_position
	to.y = 0.0
	if to.length() < 0.05:
		# No path (navigation not ready, or off the mesh): head straight for it.
		to = _move_target - global_position
		to.y = 0.0
	if to.length() < 0.01:
		return false
	var dir := to.normalized()
	_want = dir * speed
	_face(dir, delta)
	return false


func _face(dir: Vector3, delta: float) -> void:
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 0.01:
		return
	var wanted := atan2(-dir.x, -dir.z)
	rotation.y = rotate_toward(rotation.y, wanted, deg_to_rad(tuning.turn_speed) * delta)


func _ground_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


## A random point on the navigation mesh around `center`, or `center` if there is no mesh yet.
func _random_nav_point(center: Vector3, radius: float) -> Vector3:
	var map := get_world_3d().navigation_map
	var angle := randf() * TAU
	var r := randf_range(radius * 0.3, radius)
	var p := center + Vector3(cos(angle) * r, 0.0, sin(angle) * r)
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return p
	return NavigationServer3D.map_get_closest_point(map, p)
