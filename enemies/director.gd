class_name Director
extends Node3D
## Spawns the stage's monsters and the teleporter boss (REFERENCE.md §4 and §6). Numbers are in director_tuning.tres.
##   Stage start   spends scene_monster_credits x difficulty on monsters spread over the navigation mesh.
##   Continuous    a fast and a slow director earn credits every second and spend them in waves near the hero.
##   Teleporter    on Run.teleporter_event_started: after a short delay, spends boss credits on bosses near the
##                 teleporter (emits Run.boss_spawned for each), and adds a third, richer continuous director.
##                 When every boss is dead it emits Run.bosses_defeated, once. Run.teleporter_charged stops all
##                 natural spawning.
## Spawned monsters get level Run.monster_level() and rewards from their card cost. Elites are not built.
## Every spend and every skip is logged with its reason, tagged [director].
##
## Monster names (ours) and the roles they fill:
##   Shellback      slow melee bug               enemies/shellback/
##   Scalefang      lizard: bite and fireball    enemies/scalefang/
##   Ashwisp        small flying ranged wisp     enemies/ashwisp/
##   Cairnguard     stone miniboss: laser, clap  enemies/cairnguard/
##   Tor Colossus   stage-1 boss: fist, beam, shard turret   enemies/colossus/

## `source` is who paid: stage start, fast, slow, teleporter, boss, or a test.
signal monster_spawned(monster: Monster, source: String)

@export var tuning: DirectorTuning
## Off: nothing spawns on its own. Spawning by call still works (scenarios, test scenes).
@export var enabled: bool = true:
	set(value):
		if value != enabled:
			Log.info("director", "spawning %s" % ("on" if value else "off"))
		enabled = value

var navigation_ready: bool = false
var bosses: Array[Monster] = []
var _combat: Array[CombatDirector] = []
var _teleporter_combat: CombatDirector
var _event_started: bool = false
var _bosses_defeated: bool = false
var _natural_spawning: bool = true


static func card_name(card: SpawnCard) -> String:
	return card.scene.resource_path.get_file().get_basename().capitalize() if card != null and card.scene != null else "?"


func _ready() -> void:
	if tuning == null:
		push_error("[director] no DirectorTuning set")
		return
	if not Net.is_host():
		# Monsters are the host's: it spawns them on every machine through Net.spawn.
		enabled = false
		set_physics_process(false)
		Log.info("director", "off on this client: the host spawns monsters")
		return
	if tuning.cards.is_empty():
		push_error("[director] no monster cards in the tuning")
	if tuning.boss_cards.is_empty():
		push_error("[director] no boss cards in the tuning")
	for def in [tuning.fast_director, tuning.slow_director]:
		if def == null:
			push_error("[director] a continuous director def is missing")
		else:
			_combat.append(CombatDirector.new(def, self))
	Run.teleporter_event_started.connect(_on_teleporter_event_started)
	Run.teleporter_charged.connect(_on_teleporter_charged)
	Log.info("director", "ready: %d monster cards, %d boss cards, cap %d, %s" % [
		tuning.cards.size(), tuning.boss_cards.size(), tuning.monster_cap, "spawning on" if enabled else "spawning off"])
	await Net.wait_for_everyone()
	await _wait_for_navigation()
	if enabled:
		_spawn_stage_start()


func _physics_process(delta: float) -> void:
	if not enabled or not navigation_ready or not Run.running or not _natural_spawning or not Net.ready_to_play():
		return
	for combat in _combat:
		combat.tick(delta)
	if _teleporter_combat != null:
		_teleporter_combat.tick(delta)


func _wait_for_navigation() -> void:
	var map := get_world_3d().navigation_map
	for i in 120:
		await get_tree().physics_frame
		# The map can sync once before the stage's mesh is baked in; a real random point means polygons are there.
		if NavigationServer3D.map_get_iteration_id(map) > 0 and NavigationServer3D.map_get_random_point(map, 1, true) != Vector3.ZERO:
			navigation_ready = true
			Log.info("director", "navigation ready after %d frames" % (i + 1))
			return
	push_error("[director] the navigation map never became ready: no monsters can spawn")


# --- Credits and cards ------------------------------------------------------

func credits_per_second(multiplier: float) -> float:
	return multiplier * (1.0 + tuning.credit_difficulty_factor * Run.difficulty) * (Run.player_count + 1) / 2.0


## A weighted random card from `from` that costs at most `credits`. With `skip_too_cheap`, cards whose
## cost x too_cheap_multiple is below the credits are left out, unless they are the priciest affordable one.
func pick_card(from: Array[SpawnCard], credits: float, skip_too_cheap: bool) -> SpawnCard:
	var affordable: Array[SpawnCard] = []
	var priciest := 0
	for card in from:
		if card != null and card.scene != null and card.cost <= credits and card.min_stage <= Run.stages_completed + 1:
			affordable.append(card)
			priciest = maxi(priciest, card.cost)
	if skip_too_cheap:
		var kept: Array[SpawnCard] = []
		for card in affordable:
			if card.cost == priciest or card.cost * tuning.too_cheap_multiple >= credits:
				kept.append(card)
		affordable = kept
	var total := 0.0
	for card in affordable:
		total += card.weight
	var roll := randf() * total
	for card in affordable:
		roll -= card.weight
		if roll <= 0.0:
			return card
	return affordable.back() if not affordable.is_empty() else null


func alive_monsters() -> int:
	var count := 0
	for node in get_tree().get_nodes_in_group(&"monsters"):
		if (node as Actor).alive:
			count += 1
	return count


# --- Placement --------------------------------------------------------------

## Where continuous spawns gather around: a random living hero, or this node if there is none.
func spawn_center() -> Vector3:
	var alive := Run.living_heroes()
	return alive.pick_random().global_position if not alive.is_empty() else global_position


## A point on the navigation mesh between `min_distance` and `max_distance` from `around` (flat distance),
## lifted into the air for flyers. Vector3.INF when no point is found.
func find_spawn_point(around: Vector3, min_distance: float, max_distance: float, flying: bool) -> Vector3:
	var map := get_world_3d().navigation_map
	for i in tuning.spawn_attempts:
		var angle := randf() * TAU
		var distance := randf_range(min_distance, max_distance)
		var candidate := around + Vector3(cos(angle), 0.0, sin(angle)) * distance
		var point := NavigationServer3D.map_get_closest_point(map, candidate)
		var flat := Vector2(point.x - around.x, point.z - around.z).length()
		if flat < min_distance * 0.75 or flat > max_distance * 1.25:
			continue
		return _lift(point, flying)
	return Vector3.INF


## A random point anywhere on the navigation mesh, at least `min_distance` from `away_from`. Vector3.INF if none.
func find_random_point(away_from: Vector3, min_distance: float, flying: bool) -> Vector3:
	var map := get_world_3d().navigation_map
	for i in tuning.spawn_attempts:
		var point := NavigationServer3D.map_get_random_point(map, 1, true)
		if point.distance_to(away_from) >= min_distance:
			return _lift(point, flying)
	return Vector3.INF


func _lift(point: Vector3, flying: bool) -> Vector3:
	var height := randf_range(tuning.flying_height_min, tuning.flying_height_max) if flying else 0.1
	return point + Vector3.UP * height


# --- Spawning ---------------------------------------------------------------

## Spawns `card` at `point`, at the current monster level, with rewards from its cost and `reward_multiplier`.
## `source` is who paid and `note` the details, for the log. An unaware monster idles until it sees the hero or is hit.
func spawn(card: SpawnCard, point: Vector3, reward_multiplier: float, source: String, note: String = "", aware: bool = true) -> Monster:
	var xp := Run.difficulty * card.cost * reward_multiplier
	var yaw := 0.0
	var near := Run.nearest_hero(point)
	if near != null:
		var to_hero := near.global_position - point
		yaw = atan2(-to_hero.x, -to_hero.z)
	var data := {"aware": aware, "level": Run.monster_level(), "xp": roundi(xp), "gold": roundi(xp * tuning.gold_per_xp), "yaw": yaw}
	var monster := Net.spawn(card.scene.resource_path, self, Net.unique_name(card_name(card).replace(" ", "")), Transform3D(Basis(), point), 1, data) as Monster
	if monster == null:
		push_error("[director] %s did not spawn a Monster" % card.scene.resource_path)
		return null
	Log.info("director", "spawned %s lvl %d at (%.0f, %.0f, %.0f), %.0f m from the hero, reward %d gold %d xp, %d alive: %s %s" % [
		monster.display_name, monster.stats.level, point.x, point.y, point.z,
		point.distance_to(spawn_center()), monster.gold_reward, monster.xp_reward, alive_monsters(), source, note])
	monster_spawned.emit(monster, source)
	return monster


func _spawn_stage_start() -> void:
	var credits := tuning.scene_monster_credits * Run.difficulty
	Log.info("director", "stage start: %.0f credits for monsters" % credits)
	var failures := 0
	while failures < 3:
		if alive_monsters() >= tuning.monster_cap:
			Log.info("director", "stage start: stop, monster cap reached (%d)" % tuning.monster_cap)
			return
		var card := pick_card(tuning.cards, credits, false)
		if card == null:
			Log.info("director", "stage start: done, %.0f credits left buys nothing" % credits)
			return
		var point := find_random_point(spawn_center(), tuning.scene_min_distance, card.flying)
		if not point.is_finite():
			failures += 1
			Log.info("director", "stage start: skip %s, no point %.0f m from the hero (nothing spent)" % [card_name(card), tuning.scene_min_distance])
			continue
		credits -= card.cost
		spawn(card, point, tuning.scene_reward_multiplier, "stage start", "unaware (spent %d, %.0f left)" % [card.cost, credits], false)
	Log.info("director", "stage start: gave up after %d failed placements, %.0f credits unspent" % [failures, credits])


# --- Teleporter event -------------------------------------------------------

func _on_teleporter_event_started(teleporter: Node3D) -> void:
	if _event_started:
		push_warning("[director] teleporter event started twice: ignored")
		return
	_event_started = true
	var origin := teleporter.global_position if teleporter != null and teleporter.is_inside_tree() else spawn_center()
	Log.info("director", "teleporter event at (%.0f, %.0f, %.0f): boss in %.1f s, %s director joins" % [
		origin.x, origin.y, origin.z, tuning.boss_spawn_delay, tuning.teleporter_director.display_name if tuning.teleporter_director != null else "no"])
	if tuning.teleporter_director != null:
		_teleporter_combat = CombatDirector.new(tuning.teleporter_director, self)
	await get_tree().create_timer(tuning.boss_spawn_delay, false, true).timeout
	_spawn_bosses(origin)


func _spawn_bosses(origin: Vector3) -> void:
	var credits := tuning.boss_credits * sqrt(Run.difficulty)
	var card := pick_card(tuning.boss_cards, credits, false)
	if card == null:
		if tuning.boss_cards.is_empty():
			push_error("[director] no boss cards: the teleporter event has no boss")
			return
		card = tuning.boss_cards[0]
		push_warning("[director] no boss affordable with %.0f credits: spawning %s anyway" % [credits, card_name(card)])
	var count := clampi(int(credits / card.cost), 1, tuning.boss_max_spawns)
	Log.info("director", "boss: %.0f credits (%.0f x sqrt %.2f) buy %d %s at %d each, cap ignored" % [
		credits, tuning.boss_credits, Run.difficulty, count, card_name(card), card.cost])
	for i in count:
		var point := find_spawn_point(origin, tuning.boss_distance_min, tuning.boss_distance_max, card.flying)
		if not point.is_finite():
			push_warning("[director] no boss spawn point near the teleporter: spawning on it")
			point = origin + Vector3.UP * 0.1
		var boss := spawn(card, point, tuning.boss_reward_multiplier, "boss", "%d/%d" % [i + 1, count])
		if boss == null:
			continue
		_make_boss(boss)
		bosses.append(boss)
		boss.died.connect(_on_boss_died.bind(boss))
		Run.boss_spawned.emit(boss)
		if Net.online():
			_boss_announced.rpc(boss.get_path())
	if bosses.is_empty():
		push_error("[director] the teleporter event spawned no boss")


func _on_boss_died(_info: DamageInfo, boss: Monster) -> void:
	var left := bosses.filter(func(b: Monster) -> bool: return is_instance_valid(b) and b.alive).size()
	Log.info("director", "boss %s died, %d left" % [boss.display_name, left])
	if left == 0 and not _bosses_defeated:
		_bosses_defeated = true
		Log.info("director", "all bosses defeated")
		Run.bosses_defeated.emit()
		if Net.online():
			_bosses_defeated_remote.rpc()


## Boss health grows with the players (REFERENCE §6), on every machine so health bars agree.
func _make_boss(boss: Monster) -> void:
	boss.is_boss = true
	if Run.player_count > 1:
		boss.stats.set_modifier(&"players", Stats.MAX_HEALTH, 0.0, 100.0 * (Run.player_count - 1))


@rpc("authority", "reliable")
func _boss_announced(path: NodePath) -> void:
	var boss := Net.find(path) as Monster
	if boss == null:
		push_warning("[director] the host announced a boss that is not here: %s" % path)
		return
	_make_boss(boss)
	Log.info("director", "boss %s announced by the host" % boss.display_name)
	Run.boss_spawned.emit(boss)


@rpc("authority", "reliable")
func _bosses_defeated_remote() -> void:
	Log.info("director", "all bosses defeated (on the host)")
	Run.bosses_defeated.emit()


func _on_teleporter_charged() -> void:
	if _natural_spawning:
		_natural_spawning = false
		Log.info("director", "teleporter charged: natural spawning stops for the stage")
