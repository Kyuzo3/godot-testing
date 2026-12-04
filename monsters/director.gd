class_name MonsterDirector
extends Node
## Places the level's monsters and brings them back (REFERENCE §4.1, §6.1, §6.2).
## After Haul.level_started and a short delay it picks one kind per slot from the tuning's pools and
## spawns it (a whole pack for pack kinds) at the monster_spot marker farthest from the player, idle
## for a while. Killed monsters come back after a long delay, despawned ones after a shorter one,
## at a spot a fair distance from the player. Breaking loot cuts the timers; the final extraction
## drops them to a second. Add it under Main. Numbers: tuning (monsters/director_tuning.tres).

signal monster_spawned(monster: Monster)
signal monster_gone(monster: Monster, why: String)

## Switch off to run a level with no monsters (scenarios, tests).
@export var enabled: bool = true
## The director's numbers.
@export var tuning: MonsterDirectorTuning

var _active: bool = false
var _final: bool = false
var _spawn_countdown: float = -1.0
var _live: Array[Monster] = []
## Monster -> { scene, age, min_age, despawn_left }
var _life: Dictionary = {}
## Each: { scene: PackedScene, left: float, why: String }
var _pending: Array[Dictionary] = []
## Kind (scene path) -> orbs dropped this level.
var _orbs: Dictionary = {}
## Spot node -> how many monsters were placed there.
var _spot_uses: Dictionary = {}


func _ready() -> void:
	if tuning == null:
		push_error("[director] no MonsterDirectorTuning set; using defaults")
		tuning = MonsterDirectorTuning.new()
	Haul.level_started.connect(_on_level_started)
	Haul.level_lost.connect(func(reason: String) -> void: _stop("level lost (%s)" % reason))
	Haul.level_won.connect(func() -> void: _stop("level won"))
	Haul.all_extracted.connect(_on_final_extraction)
	Haul.valuable_destroyed.connect(_on_valuable_destroyed)


# --- public -------------------------------------------------------------------------------------

## The monsters alive now.
func monsters() -> Array[Monster]:
	_live = _live.filter(func(m: Monster) -> bool: return is_instance_valid(m))
	return _live


## Respawns waiting, as { scene, left, why }.
func pending_respawns() -> Array[Dictionary]:
	return _pending


## Spawns one monster of `scene` at `at` (snapped to the navigation mesh). It is tracked like any
## other: killed or despawned, it comes back. `dormant` > 0 makes it idle that long first.
func spawn_monster(scene: PackedScene, at: Vector3, dormant: float, reason: String) -> Monster:
	var m := scene.instantiate() as Monster
	if m == null:
		push_error("[director] %s is not a Monster scene" % scene.resource_path)
		return null
	_add(m, scene, _snap(at), dormant, reason)
	return m


## Spawns a whole group of `scene` (its tuning's group_size) around `at`.
func spawn_group(scene: PackedScene, at: Vector3, dormant: float, reason: String) -> Array[Monster]:
	var list: Array[Monster] = []
	var first := scene.instantiate() as Monster
	if first == null:
		push_error("[director] %s is not a Monster scene" % scene.resource_path)
		return list
	var size := first.tuning.group_size if first.tuning != null else 1
	for i in size:
		var m := first if i == 0 else scene.instantiate() as Monster
		var offset := Vector3.ZERO
		if size > 1:
			var angle := TAU * i / size
			offset = Vector3(cos(angle), 0.0, sin(angle)) * tuning.group_spread
		_add(m, scene, _snap(at + offset), dormant, reason)
		list.append(m)
	return list


## Removes a monster without killing it; it comes back after the despawn respawn time.
func despawn(m: Monster, reason: String) -> void:
	if not _life.has(m):
		return
	var scene: PackedScene = _life[m].scene
	_forget(m)
	var seconds := _respawn_time(false)
	Log.info("director", "despawns %s (%s): its kind comes back in %.0f s" % [m.name, reason, seconds])
	_queue_respawn(scene, seconds, "despawned")
	monster_gone.emit(m, "despawned")
	m.queue_free()


# --- level flow ---------------------------------------------------------------------------------

func _on_level_started(_rules: LevelRules) -> void:
	_final = false
	_orbs.clear()
	_spot_uses.clear()
	_pending.clear()
	if not enabled:
		Log.info("director", "disabled: no monsters this level")
		return
	_active = true
	_spawn_countdown = tuning.spawn_delay
	Log.info("director", "level started: places %d danger-1 (from %d kinds) and %d danger-3 (from %d kinds) in %.1f s" % [
		tuning.tier_one_slots, tuning.tier_one_pool.size(), tuning.tier_three_slots, tuning.tier_three_pool.size(), tuning.spawn_delay])


func _stop(reason: String) -> void:
	if not _active:
		return
	_active = false
	Log.info("director", "stops spawning: %s" % reason)


func _on_final_extraction() -> void:
	_final = true
	for p in _pending:
		p.left = minf(p.left, tuning.final_respawn_seconds)
	Log.info("director", "final extraction: respawns now take %.0f s (%d waiting)" % [tuning.final_respawn_seconds, _pending.size()])


func _on_valuable_destroyed(v: Valuable, _reason: String) -> void:
	if _pending.is_empty() or tuning.break_respawn_cut <= 0.0:
		return
	for p in _pending:
		p.left = maxf(p.left - tuning.break_respawn_cut, 0.0)
	Log.info("director", "%s broke: respawn timers cut by %.0f s" % [v.display_name, tuning.break_respawn_cut])


func _process(delta: float) -> void:
	if not _active or not enabled:
		return
	if _spawn_countdown >= 0.0:
		_spawn_countdown -= delta
		if _spawn_countdown < 0.0:
			_spawn_roster()
	_tick_respawns(delta)
	_tick_despawns(delta)


func _spawn_roster() -> void:
	_fill_slots(tuning.tier_one_pool, tuning.tier_one_slots, "danger-1")
	_fill_slots(tuning.tier_three_pool, tuning.tier_three_slots, "danger-3")


func _fill_slots(pool: Array[PackedScene], slots: int, label: String) -> void:
	for i in slots:
		if pool.is_empty():
			Log.info("director", "%s slot left empty: no kinds in its pool" % label)
			return
		var scene: PackedScene = pool.pick_random()
		var idle := _roll_idle()
		Log.info("director", "picks %s for a %s slot (1 of %d kinds), idle %.0f s" % [scene.resource_path.get_file().get_basename(), label, pool.size(), idle])
		spawn_group(scene, _start_spot(), idle, "level start, %s slot" % label)


func _roll_idle() -> float:
	var s := randf_range(tuning.idle_seconds.x, tuning.idle_seconds.y)
	if s > 0.0 and randf() < tuning.quick_wake_chance:
		var f := randf_range(tuning.quick_wake_factor.x, tuning.quick_wake_factor.y)
		Log.info("director", "quick-wake roll: idle cut from %.0f to %.0f s" % [s, s * f])
		s *= f
	return s


# --- respawn and despawn ------------------------------------------------------------------------

func _respawn_time(killed: bool) -> float:
	if _final:
		return tuning.final_respawn_seconds
	var s := randf_range(tuning.respawn_seconds.x, tuning.respawn_seconds.y)
	return s * tuning.killed_respawn_factor if killed else s


func _queue_respawn(scene: PackedScene, seconds: float, why: String) -> void:
	_pending.append({"scene": scene, "left": seconds, "why": why})


func _tick_respawns(delta: float) -> void:
	for p in _pending.duplicate():
		p.left -= delta
		if p.left > 0.0:
			continue
		_pending.erase(p)
		var scene: PackedScene = p.scene
		spawn_monster(scene, _respawn_spot(), 0.0, "respawn after it was %s" % p.why)


func _tick_despawns(delta: float) -> void:
	var player := _player()
	for m in monsters().duplicate():
		if not m.is_alive() or not _life.has(m):
			continue
		var info: Dictionary = _life[m]
		info.age += delta
		if info.age < info.min_age:
			continue
		if player != null and player.global_position.distance_to(m.global_position) <= tuning.despawn_freeze_distance:
			continue
		info.despawn_left -= delta
		if info.despawn_left <= 0.0:
			despawn(m, "alive %.0f s and the player is away" % info.age)


func _on_killed(m: Monster, reason: String, scene: PackedScene) -> void:
	if not _life.has(m):
		return
	_forget(m)
	var seconds := _respawn_time(true)
	Log.info("director", "%s killed (%s): its kind comes back in %.0f s" % [m.name, reason, seconds])
	if _active:
		_queue_respawn(scene, seconds, "killed")
	monster_gone.emit(m, "killed")


func _on_orb_dropped(m: Monster, _orb: Valuable, kind: String) -> void:
	_orbs[kind] = int(_orbs.get(kind, 0)) + 1
	Log.info("director", "%s dropped orb %d/%d for its kind this level" % [m.name, _orbs[kind], tuning.max_orbs_per_kind])


func _forget(m: Monster) -> void:
	_live.erase(m)
	_life.erase(m)


func _add(m: Monster, scene: PackedScene, pos: Vector3, dormant: float, reason: String) -> void:
	var kind := scene.resource_path
	m.dormant_seconds = dormant
	m.wake_distance = tuning.wake_distance if dormant > 0.0 else 0.0
	m.may_drop_orb = int(_orbs.get(kind, 0)) < tuning.max_orbs_per_kind
	if m.tuning != null:
		m.name = m.tuning.display_name
	m.position = pos
	add_child(m, true)
	m.killed.connect(_on_killed.bind(scene))
	m.orb_dropped.connect(_on_orb_dropped.bind(kind))
	_live.append(m)
	_life[m] = {
		"scene": scene,
		"age": 0.0,
		"min_age": randf_range(tuning.despawn_after.x, tuning.despawn_after.y),
		"despawn_left": randf_range(tuning.despawn_timer.x, tuning.despawn_timer.y),
	}
	var player := _player()
	var d := player.global_position.distance_to(pos) if player != null else -1.0
	Log.info("director", "spawned %s (%s) %.1f m from the player" % [m.name, reason, d])
	monster_spawned.emit(m)


# --- spots --------------------------------------------------------------------------------------

func _spots() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group(&"monster_spot"):
		if n is Node3D:
			list.append(n as Node3D)
	if list.is_empty():
		push_error("[director] the level has no monster_spot markers")
	return list


## Level start: the least used spot, farthest from the player (who starts at the truck).
func _start_spot() -> Vector3:
	var spots := _spots()
	if spots.is_empty():
		return Vector3.ZERO
	var player := _player()
	var best: Node3D = null
	var best_score := -INF
	for s in spots:
		var d := player.global_position.distance_to(s.global_position) if player != null else 0.0
		var score := d - 1000.0 * int(_spot_uses.get(s, 0))
		if score > best_score:
			best = s
			best_score = score
	var uses := int(_spot_uses.get(best, 0))
	_spot_uses[best] = uses + 1
	var pos := best.global_position
	if uses > 0:
		var angle := TAU * 0.37 * uses
		pos += Vector3(cos(angle), 0.0, sin(angle)) * tuning.shared_spot_spread
	Log.info("director", "start spot %s%s (%d spots in the level)" % [best.name, ", shared: placed %.1f m aside" % tuning.shared_spot_spread if uses > 0 else "", spots.size()])
	return pos


## Respawn: a random spot within the distance band from the player, else the farthest one.
func _respawn_spot() -> Vector3:
	var spots := _spots()
	if spots.is_empty():
		return Vector3.ZERO
	var player := _player()
	if player == null:
		return (spots.pick_random() as Node3D).global_position
	var band: Array[Node3D] = []
	var farthest: Node3D = spots[0]
	for s in spots:
		var d := player.global_position.distance_to(s.global_position)
		if d >= tuning.respawn_distance.x and d <= tuning.respawn_distance.y:
			band.append(s)
		if d > player.global_position.distance_to(farthest.global_position):
			farthest = s
	var chosen: Node3D = band.pick_random() if not band.is_empty() else farthest
	Log.info("director", "respawn spot %s, %.1f m from the player (%s)" % [chosen.name, player.global_position.distance_to(chosen.global_position),
		"in the %.0f-%.0f m band" % [tuning.respawn_distance.x, tuning.respawn_distance.y] if not band.is_empty() else "none in the band: farthest"])
	return chosen.global_position


func _snap(p: Vector3) -> Vector3:
	var world := get_tree().root.find_world_3d()
	if world == null:
		return p
	var map := world.navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		push_warning("[director] navigation not ready: spawning at the raw spot")
		return p
	var snapped := NavigationServer3D.map_get_closest_point(map, p)
	# The mesh sits a little above the floor; keep the spot's height so bodies don't start in the air.
	snapped.y = p.y
	return snapped


func _player() -> Node3D:
	return get_tree().get_first_node_in_group(&"player") as Node3D
