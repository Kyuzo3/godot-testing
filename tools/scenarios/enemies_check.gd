## Checks the enemies part: the Director's stage-start spawns, each monster spawning, pathing to the hero
## and hurting it, kills paying the expected rewards, continuous spawning over time, and the teleporter
## boss flow (boss_spawned, then bosses_defeated when it dies).
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/enemies_check.gd -Seconds 120
extends Scenario

const MONSTER_CARDS: Array[String] = [
	"res://enemies/shellback/shellback_card.tres",
	"res://enemies/scalefang/scalefang_card.tres",
	"res://enemies/ashwisp/ashwisp_card.tres",
	"res://enemies/cairnguard/cairnguard_card.tres",
]
## Monsters whose first hit is usually ranged: after it, the hero is put next to them to check the close attack.
const CLOSE_ATTACKS: Dictionary = {
	"Scalefang": &"bite",
	"Cairnguard": &"clap",
}
## Game time runs this many times faster during the checks, so the run fits in its time limit.
const TIME_SCALE := 3.0

var director: Director


func run() -> void:
	director = main().get_node(^"Director") as Director
	var h := hero()
	check(director != null, "main has a Director")
	if director == null:
		return

	step("stage start spawns monsters")
	check(await wait_until(func() -> bool: return director.navigation_ready, 5.0), "the director found the navigation mesh")
	await frames(2)
	var at_start := director.alive_monsters()
	check(at_start > 0, "stage start spawned %d monsters" % at_start)

	director.enabled = false
	_clear_monsters()
	await frames(2)
	h.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, 1000000.0)
	h.health = h.max_health()
	Engine.time_scale = TIME_SCALE

	for path in MONSTER_CARDS:
		await _check_monster(load(path) as SpawnCard)

	await _check_orphan_shot()
	await _check_continuous()
	await _check_boss()
	Engine.time_scale = 1.0


## A projectile still in flight when its shooter is removed lands with no error (its attacker is cleared).
func _check_orphan_shot() -> void:
	var h := hero()
	step("a shot still lands after its shooter is gone")
	var card := load("res://enemies/scalefang/scalefang_card.tres") as SpawnCard
	var point := director.find_spawn_point(h.global_position, 20.0, 25.0, false)
	var monster := director.spawn(card, point, 0.2, "scenario")
	check(await wait_until(func() -> bool: return monster.shots_in_flight() > 0, 20.0), "the Scalefang fired a fireball")
	var landed: Array[bool] = [false]
	var on_hit := func(info: DamageInfo, victim: Actor, _dealt: float) -> void:
		if victim == h and info.source == &"fireball" and info.attacker == null:
			landed[0] = true
	Combat.hit_landed.connect(on_hit)
	monster.queue_free()
	check(await wait_until(func() -> bool: return landed[0], 5.0), "the fireball hit the hero after its Scalefang was removed")
	Combat.hit_landed.disconnect(on_hit)


## The fast and slow directors earn credits and spawn monsters near the hero, stop at the monster cap,
## and spawn at the run's monster level.
func _check_continuous() -> void:
	step("continuous directors spawn monsters over time, at rising level, under the cap")
	_clear_monsters()
	await frames(2)
	var tuning := director.tuning
	var count: Array[int] = [0]
	var top_level: Array[int] = [0]
	var most_alive: Array[int] = [0]
	var out_of_band: Array[String] = []
	var on_spawn := func(m: Monster, source: String) -> void:
		count[0] += 1
		top_level[0] = maxi(top_level[0], m.stats.level)
		most_alive[0] = maxi(most_alive[0], director.alive_monsters())
		var to := m.global_position - hero().global_position
		var flat := Vector2(to.x, to.z).length()
		if flat < tuning.spawn_distance_min * 0.75 - 1.0 or flat > tuning.spawn_distance_max * 1.25 + 1.0:
			out_of_band.append("%s from %s at %.0f m" % [m.display_name, source, flat])
	director.monster_spawned.connect(on_spawn)
	var started := Run.elapsed
	director.enabled = true
	check(await wait_until(func() -> bool: return count[0] >= 3, 40.0), "the directors spawned %d monsters in %.0f s of game time" % [count[0], Run.elapsed - started])

	# The cap: lowered for the test (in memory only) so it is reached in seconds, then restored.
	var real_cap := tuning.monster_cap
	tuning.monster_cap = director.alive_monsters() + 1
	most_alive[0] = director.alive_monsters()
	Log.info("scenario", "monster cap lowered to %d for the test" % tuning.monster_cap)
	var reached := await wait_until(func() -> bool: return director.alive_monsters() >= tuning.monster_cap, 40.0)
	await seconds(15.0)
	check(reached and most_alive[0] <= tuning.monster_cap, "the cap held: reached %s, most alive %d of %d" % [str(reached), most_alive[0], tuning.monster_cap])
	tuning.monster_cap = real_cap
	_clear_monsters()
	await frames(2)

	# Monster level: jump the run clock past 3.3 minutes instead of waiting for it.
	Run.elapsed += 200.0
	await frames(1)
	Log.info("scenario", "run clock moved to %.0f s: monster level now %d" % [Run.elapsed, Run.monster_level()])
	var leveled := await wait_until(func() -> bool: return top_level[0] >= 2, 40.0)
	director.enabled = false
	director.monster_spawned.disconnect(on_spawn)
	check(leveled and top_level[0] == Run.monster_level(), "monsters spawn at the run's monster level (%d, run says %d)" % [top_level[0], Run.monster_level()])
	check(out_of_band.is_empty(), "every continuous spawn was %.0f-%.0f m from the hero %s" % [tuning.spawn_distance_min, tuning.spawn_distance_max, str(out_of_band)])
	_clear_monsters()
	await frames(2)


## Emitting teleporter_event_started spawns the boss near the teleporter; it fights; killing it emits bosses_defeated once.
func _check_boss() -> void:
	var h := hero()
	step("teleporter event spawns the boss")
	var teleporter := Node3D.new()
	teleporter.name = "ScenarioTeleporter"
	main().add_child(teleporter)
	teleporter.global_position = director.find_spawn_point(h.global_position, 25.0, 35.0, false)
	var bosses: Array[Actor] = []
	var defeated: Array[int] = [0]
	var on_boss := func(b: Actor) -> void: bosses.append(b)
	var on_defeated := func() -> void: defeated[0] += 1
	var sources_paid: Dictionary = {}
	var on_spawn := func(_m: Monster, source: String) -> void: sources_paid[source] = int(sources_paid.get(source, 0)) + 1
	Run.boss_spawned.connect(on_boss)
	Run.bosses_defeated.connect(on_defeated)
	director.monster_spawned.connect(on_spawn)
	# Natural spawning stays on through the event, so the teleporter director can be seen joining in.
	director.enabled = true
	Run.teleporter_event_started.emit(teleporter)
	check(await wait_until(func() -> bool: return not bosses.is_empty(), 10.0), "boss_spawned fired (%d bosses)" % bosses.size())
	if bosses.is_empty():
		return
	var boss := bosses[0] as Monster
	check(boss.is_boss, "%s is a boss" % boss.display_name)
	check(boss.global_position.distance_to(teleporter.global_position) <= director.tuning.boss_distance_max + 2.0,
		"%s spawned %.0f m from the teleporter" % [boss.display_name, boss.global_position.distance_to(teleporter.global_position)])

	step("the boss attacks the hero")
	var sources: Dictionary = {}
	var on_hit := func(info: DamageInfo, victim: Actor, dealt: float) -> void:
		if victim == h and info.attacker == boss:
			sources[info.source] = float(sources.get(info.source, 0.0)) + dealt
	Combat.hit_landed.connect(on_hit)
	check(await wait_until(func() -> bool: return sources.has(&"fist"), 30.0), "the fist hit the hero (%s)" % str(sources))
	# Below 60% health the beam and the shard unlock; step back past the beam's minimum range.
	Combat.deal(DamageInfo.fixed(boss.max_health() * 0.5, &"scenario", h), boss)
	var away := director.find_spawn_point(boss.global_position, 35.0, 45.0, false)
	if away.is_finite():
		h.global_position = away
	check(await wait_until(func() -> bool: return sources.has(&"beam") and sources.has(&"shard"), 40.0),
		"the beam and the shard hit the hero (%s)" % str(sources))
	Combat.hit_landed.disconnect(on_hit)

	step("killing the boss ends the event")
	var gold_before := Run.gold
	var gold_reward := boss.gold_reward
	Combat.deal(DamageInfo.fixed(1000000.0, &"scenario", h), boss)
	check(await wait_until(func() -> bool: return defeated[0] > 0, 3.0), "bosses_defeated fired")
	check(Run.gold - gold_before == gold_reward, "the boss paid %d gold (expected %d)" % [Run.gold - gold_before, gold_reward])
	await seconds(1.0)
	check(defeated[0] == 1, "bosses_defeated fired once (%d)" % defeated[0])
	Run.boss_spawned.disconnect(on_boss)
	Run.bosses_defeated.disconnect(on_defeated)
	var boss_ref: WeakRef = weakref(boss)
	check(await wait_until(func() -> bool: return boss_ref.get_ref() == null, 5.0), "the boss is removed after its death visual")
	var shards := main().get_children().filter(func(n: Node) -> bool: return n is ColossusShard)
	check(shards.is_empty(), "no shard outlives the boss (%d left)" % shards.size())
	check(await wait_until(func() -> bool: return sources_paid.has("teleporter"), 30.0), "the teleporter director spawned monsters during the event %s" % str(sources_paid))

	step("a charged teleporter stops natural spawning")
	Run.teleporter_charged.emit()
	var before := sources_paid.duplicate()
	await seconds(30.0)
	check(sources_paid == before, "no monsters spawned in 30 s after the charge (%s -> %s)" % [str(before), str(sources_paid)])
	director.monster_spawned.disconnect(on_spawn)
	director.enabled = false
	_clear_monsters()


## Spawns one monster 30-40 m away, waits until it hurts the hero, then kills it and checks the rewards.
func _check_monster(card: SpawnCard) -> void:
	var h := hero()
	var name := Director.card_name(card)
	step("%s: spawns, reaches the hero and hurts it" % name)
	var point := director.find_spawn_point(h.global_position, 30.0, 40.0, card.flying)
	check(point.is_finite(), "%s found a spawn point" % name)
	if not point.is_finite():
		return
	var difficulty := Run.difficulty
	var monster := director.spawn(card, point, 0.2, "scenario")
	check(monster != null, "%s spawned" % name)
	if monster == null:
		return
	var start_distance := monster.global_position.distance_to(h.global_position)
	var hits: Dictionary = {}
	var on_hit := func(info: DamageInfo, victim: Actor, dealt: float) -> void:
		if info.attacker == monster and victim == h:
			hits[info.source] = float(hits.get(info.source, 0.0)) + dealt
	Combat.hit_landed.connect(on_hit)
	var hit := await wait_until(func() -> bool: return not hits.is_empty(), 40.0)
	check(hit, "%s hit the hero (started %.0f m away, now %.1f m, damage %s)" % [
		name, start_distance, monster.global_position.distance_to(h.global_position), str(hits)])
	if CLOSE_ATTACKS.has(name) and not hits.has(CLOSE_ATTACKS[name]):
		var close: StringName = CLOSE_ATTACKS[name]
		h.global_position = monster.global_position + monster.facing() * 2.0 + Vector3.UP * 0.2
		check(await wait_until(func() -> bool: return hits.has(close), 15.0), "%s %s hit the hero up close (%s)" % [name, close, str(hits)])
	Combat.hit_landed.disconnect(on_hit)

	step("%s: the kill pays its rewards" % name)
	# REFERENCE.md §4f: xp = difficulty x cost x reward multiplier, gold = 2 x that.
	var want_xp := roundi(difficulty * card.cost * 0.2)
	var want_gold := roundi(2.0 * difficulty * card.cost * 0.2)
	check(monster.xp_reward == want_xp and monster.gold_reward == want_gold,
		"%s rewards %d gold %d xp (formula: %d gold %d xp)" % [name, monster.gold_reward, monster.xp_reward, want_gold, want_xp])
	var gold_before := Run.gold
	var xp_before := _total_xp()
	var gold_reward := monster.gold_reward
	var xp_reward := monster.xp_reward
	Combat.deal(DamageInfo.fixed(1000000.0, &"scenario", h), monster)
	check(Run.gold - gold_before == gold_reward, "%s kill paid %d gold (expected %d)" % [name, Run.gold - gold_before, gold_reward])
	check(is_equal_approx(_total_xp() - xp_before, float(xp_reward)), "%s kill paid %.0f xp (expected %d)" % [name, _total_xp() - xp_before, xp_reward])
	var ref: WeakRef = weakref(monster)
	check(await wait_until(func() -> bool: return ref.get_ref() == null, 5.0), "%s is removed after its death visual" % name)


func _total_xp() -> float:
	var total := Run.xp
	for level in range(1, Run.level):
		total += Run.RULES.xp_first_level * pow(Run.RULES.xp_growth, level - 1)
	return total


func _clear_monsters() -> void:
	var count := 0
	for node in get_tree().get_nodes_in_group(&"monsters"):
		node.queue_free()
		count += 1
	Log.info("scenario", "cleared %d monsters" % count)
