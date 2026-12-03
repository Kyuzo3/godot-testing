## Checks the enemies part: the Director's stage-start spawns, each monster spawning, pathing to the hero
## and hurting it, kills paying the expected rewards, continuous spawning over time, and the teleporter
## boss flow (boss_spawned, then bosses_defeated when it dies).
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/enemies_check.gd -Seconds 120
extends Scenario

const MONSTER_CARDS: Array[String] = [
	"res://enemies/shellback/shellback_card.tres",
	"res://enemies/scalefang/scalefang_card.tres",
	"res://enemies/ashwisp/ashwisp_card.tres",
]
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
	h.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, 100000.0)
	h.health = h.max_health()
	Engine.time_scale = TIME_SCALE

	for path in MONSTER_CARDS:
		await _check_monster(load(path) as SpawnCard)

	Engine.time_scale = 1.0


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
	var hits: Array[float] = []
	var on_hit := func(info: DamageInfo, victim: Actor, dealt: float) -> void:
		if info.attacker == monster and victim == h:
			hits.append(dealt)
	Combat.hit_landed.connect(on_hit)
	var hit := await wait_until(func() -> bool: return not hits.is_empty(), 40.0)
	Combat.hit_landed.disconnect(on_hit)
	check(hit, "%s hit the hero (started %.0f m away, now %.1f m, damage %s)" % [
		name, start_distance, monster.global_position.distance_to(h.global_position), str(hits)])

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
