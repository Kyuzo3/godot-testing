## Checks the Fabricator (heroes/engineer/): a full grenade charge kills a dummy, a mine arms and
## goes off when a dummy is moved in, the dome destroys a monster fireball aimed through it (and the
## same shot hits without the dome), a sentry shoots a dummy and carries a copy of the hero's items,
## and a third sentry removes the oldest.
## Runs on the Fabricator's test arena, whose layout it relies on:
##   powershell -File .claude/scripts/play.ps1 -Scene res://heroes/engineer/test_main.tscn -Scenario res://tools/scenarios/engineer_check.gd -Seconds 120
extends Scenario

## Where the hero stands, facing -Z (the stage's spawn).
const OPEN_GROUND := Vector3(0, 0.1, 30)
## Where scenario dummies wait until a check moves them in.
const PARKING := Vector3(-40, 0, 40)
const FIREBALL_SCENE := preload("res://enemies/scalefang/fireball.tscn")
const ITEM: ItemDef = preload("res://items/data/taut_bowstring.tres")

## Every hit seen through Combat: { source, attacker_id, victim_id, amount }.
var _hits: Array[Dictionary] = []
var _dummies: Array[TargetDummy] = []
## Grenades that went off during the bounce check: { bounces, why }.
var _bounce_results: Array[Dictionary] = []


func run() -> void:
	var h := hero()
	check(h != null and h.display_name == "Fabricator", "the test scene's hero is the Fabricator")
	if h == null:
		return
	var director := main().get_node_or_null(^"Director")
	if director != null:
		director.process_mode = Node.PROCESS_MODE_DISABLED
		Log.info("scenario", "director paused so only test dummies are around")
	h.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, -100.0)
	Combat.hit_landed.connect(_on_hit)

	await _check_grenades(h)
	await _check_grenade_bounce(h)
	await _check_mine(h)
	await _check_dome(h)
	await _check_sentry(h)
	await _check_sentry_limit(h)

	Combat.hit_landed.disconnect(_on_hit)
	h.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, 0.0)


# --- Grenades -------------------------------------------------------------------

func _check_grenades(h: Hero) -> void:
	step("ricochet grenades: a full charge loads 8, and 8 grenades kill a dummy 7 can't")
	await _place_hero(h, OPEN_GROUND)
	var skill: EngiGrenades = h.skills[&"primary"]
	var g := skill.def as EngiGrenadeDef
	var per_grenade := h.stats.value(Stats.DAMAGE) * g.damage_coefficient
	# Health between 7 and 8 grenades, so only the full charge kills it.
	var health := per_grenade * (g.max_grenades - 0.5)
	var d := _dummy(Vector3(0, 0, 24), health)
	await frames(3)
	h.look_toward(d.center())
	await frames(2)
	_hits.clear()
	# No random spread for this count check: a grenade grazing the dummy's edge made it flaky.
	var spread := g.spread_degrees
	g.spread_degrees = 0.0
	Input.action_press(&"primary")
	await seconds(g.charge_time + 0.2)
	check(skill.is_charging(), "still charging after %.1f s of holding" % (g.charge_time + 0.2))
	check(skill.loaded() == g.max_grenades, "%d grenades loaded (expected %d)" % [skill.loaded(), g.max_grenades])
	Input.action_release(&"primary")
	var dummy_id := d.get_instance_id()
	await wait_until(func() -> bool: return _gone_or_dead(dummy_id), 4.0)
	await seconds(0.3)
	g.spread_degrees = spread
	var hits := _hits_by(&"ricochet_grenades", h)
	check(hits.size() == g.max_grenades, "%d grenade hits from the hero (expected %d)" % [hits.size(), g.max_grenades])
	var amounts_ok := true
	for hit in hits:
		if absf(hit.amount - per_grenade) > 0.01:
			amounts_ok = false
	check(amounts_ok, "each grenade hit is %.1f (%.0f%% of the damage stat when thrown)" % [per_grenade, g.damage_coefficient * 100.0])
	check(_gone_or_dead(dummy_id), "the dummy (%.0f health) is dead" % health)
	_clear_dummies()


func _check_grenade_bounce(h: Hero) -> void:
	step("ricochet grenades: a tap fires one grenade that bounces off open ground before it blows up")
	await _place_hero(h, OPEN_GROUND)
	var skill: EngiGrenades = h.skills[&"primary"]
	var g := skill.def as EngiGrenadeDef
	h.look_toward(Vector3(0, 0, 22))
	await frames(2)
	_bounce_results.clear()
	var scene := get_tree().current_scene
	scene.child_entered_tree.connect(_on_scene_child)
	await _tap(&"primary")
	await wait_until(func() -> bool: return not _bounce_results.is_empty(), g.fuse + 1.0)
	scene.child_entered_tree.disconnect(_on_scene_child)
	var results := _bounce_results
	check(results.size() == 1, "one grenade went off (got %d)" % results.size())
	if results.is_empty():
		return
	check(results[0].bounces == g.max_bounces and String(results[0].why).begins_with("landed"),
		"it bounced %d times and went off on landing (%s; expected %d bounces)" % [results[0].bounces, results[0].why, g.max_bounces])


func _on_scene_child(node: Node) -> void:
	var grenade := node as EngiGrenade
	if grenade != null:
		grenade.exploded.connect(_on_grenade_exploded)


func _on_grenade_exploded(made: int, why: String) -> void:
	_bounce_results.append({ "bounces": made, "why": why })


# --- Mines ----------------------------------------------------------------------

func _check_mine(h: Hero) -> void:
	step("tripwire mine: thrown, sticks, arms fully, goes off at 900% when a dummy is moved in")
	await _place_hero(h, OPEN_GROUND)
	var skill: EngiMines = h.skills[&"secondary"]
	var m := skill.def as EngiMineDef
	var d := _dummy(PARKING, 5000.0)
	h.look_toward(Vector3(0, 0, 22))
	await frames(2)
	_hits.clear()
	await _tap(&"secondary")
	check(skill.mines.size() == 1, "one mine out")
	if skill.mines.is_empty():
		_clear_dummies()
		return
	var mine := skill.mines[0] as EngiMine
	var mine_id := mine.get_instance_id()
	await wait_until(func() -> bool: return _mine_state(mine_id) == EngiMine.State.FULL, m.full_arm_time + 3.0)
	check(is_instance_valid(mine) and mine.state == EngiMine.State.FULL, "the mine is fully armed")
	if not is_instance_valid(mine):
		_clear_dummies()
		return
	check(mine.global_position.y < 0.5, "the mine stuck to the ground (y %.2f)" % mine.global_position.y)
	check(_hits_by(&"tripwire_mines", h).is_empty(), "no blast before an enemy comes near")
	d.global_position = mine.global_position + Vector3(2, 0, 0)
	d.velocity = Vector3.ZERO
	Log.info("scenario", "dummy moved 2 m from the mine")
	await wait_until(func() -> bool: return not _hits_by(&"tripwire_mines", h).is_empty(), 2.0)
	var hits := _hits_by(&"tripwire_mines", h)
	var expected := h.stats.value(Stats.DAMAGE) * m.damage_coefficient
	check(hits.size() == 1, "the mine hit once (got %d)" % hits.size())
	if not hits.is_empty():
		check(hits[0].victim_id == d.get_instance_id(), "the mine hit the dummy")
		check(absf(hits[0].amount - expected) < 0.01, "mine hit %.1f = %.0f%% (expected %.1f)" % [hits[0].amount, m.damage_coefficient * 100.0, expected])
	await frames(2)
	check(not is_instance_valid(mine) or mine.state == EngiMine.State.SPENT, "the mine is spent")
	skill.clear_all("scenario cleanup")
	_clear_dummies()


# --- Dome -----------------------------------------------------------------------

func _check_dome(h: Hero) -> void:
	step("ward dome: a monster fireball aimed through it is destroyed; without it the same shot hits")
	await _place_hero(h, OPEN_GROUND)
	var skill: EngiDomeSkill = h.skills[&"utility"]
	var shooter := _dummy(Vector3(0, 0, -5), 5000.0)
	h.look_toward(Vector3(0, 0, 25))
	await frames(2)
	await _tap(&"utility")
	check(skill.domes.size() == 1, "one dome out")
	if skill.domes.is_empty():
		_clear_dummies()
		return
	var dome := skill.domes[0] as EngiDome
	check(dome.is_inside(h.center()), "the hero stands inside the dome (%.1f m from its center)" % dome.global_position.distance_to(h.center()))
	check(not dome.is_inside(shooter.center()), "the shooter stands outside")
	_hits.clear()
	var shot := _fire_at(shooter, h)
	var shot_id := shot.get_instance_id()
	await wait_until(func() -> bool: return not is_instance_id_valid(shot_id), 3.0)
	await frames(2)
	check(dome.blocked_shots == 1, "the dome destroyed the fireball (%d stopped)" % dome.blocked_shots)
	check(_hits_on(&"scenario_fireball", h).is_empty(), "the fireball never hit the hero")
	var dealt := Combat.deal(DamageInfo.fixed(10.0, &"scenario_blast", shooter), h)
	check(is_zero_approx(dealt) and dome.blocked_hits == 1, "a direct hit from the shooter outside is canceled (dealt %.1f, %d hits stopped)" % [dealt, dome.blocked_hits])

	skill.clear_all("scenario: control shot without the dome")
	await frames(2)
	_hits.clear()
	shot = _fire_at(shooter, h)
	var control_id := shot.get_instance_id()
	await wait_until(func() -> bool: return not is_instance_id_valid(control_id), 3.0)
	await frames(2)
	check(_hits_on(&"scenario_fireball", h).size() == 1, "without the dome the same fireball hits the hero")
	_clear_dummies()


func _fire_at(shooter: Actor, victim: Actor) -> Projectile:
	var shot := FIREBALL_SCENE.instantiate() as Projectile
	get_tree().current_scene.add_child(shot)
	var from := shooter.center() + Vector3(0, 0, 1.0)
	shot.launch(from, victim.center(), DamageInfo.fixed(10.0, &"scenario_fireball", shooter))
	Log.info("scenario", "fireball fired from (%.1f, %.1f, %.1f) at %s" % [from.x, from.y, from.z, victim.display_name])
	return shot


# --- Sentry ---------------------------------------------------------------------

func _check_sentry(h: Hero) -> void:
	step("bolt sentry: copies the hero's items, shoots a nearby dummy for 70%")
	await _place_hero(h, OPEN_GROUND)
	var inventory := h.get_node(^"Inventory") as Inventory
	inventory.add_item(ITEM, 1)
	var skill: EngiSentrySkill = h.skills[&"special"]
	var s := skill.def as EngiSentryDef
	var d := _dummy(Vector3(4, 0, 12), 5000.0)
	h.look_toward(Vector3(4, 0, 24))
	await frames(2)
	_hits.clear()
	await _tap(&"special")
	var list := skill.active()
	check(list.size() == 1, "one sentry out")
	if list.is_empty():
		_clear_dummies()
		return
	var sentry := list[0] as EngiSentry
	check(sentry.team == Actor.Team.HERO, "the sentry is on the hero team")
	check(sentry.builder == h, "the sentry knows its builder")
	check(sentry.inventory.count_of(ITEM.id) == inventory.count_of(ITEM.id), "the sentry carries %d %s (hero has %d)" % [
		sentry.inventory.count_of(ITEM.id), ITEM.display_name, inventory.count_of(ITEM.id)])
	var expected_speed := 1.0 + ITEM.stacked(1) / 100.0
	check(absf(sentry.stats.value(Stats.ATTACK_SPEED) - expected_speed) < 0.001, "the item works on the sentry: attack speed %.2f (expected %.2f)" % [
		sentry.stats.value(Stats.ATTACK_SPEED), expected_speed])
	check(h.get_node_or_null(^"Inventory") == inventory and inventory.count_of(ITEM.id) == 1, "the hero keeps its own item")
	sentry.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, -100.0)
	await seconds(2.0)
	var hits := _hits_by(&"bolt_sentry", sentry)
	check(hits.size() >= 3, "the sentry hit %d times in 2 s" % hits.size())
	if not hits.is_empty():
		var expected := sentry.stats.value(Stats.DAMAGE) * s.damage_coefficient
		check(hits[0].victim_id == d.get_instance_id(), "the sentry hit the dummy")
		check(absf(hits[0].amount - expected) < 0.01, "bolt hit %.2f = %.0f%% of the sentry's %.1f damage" % [hits[0].amount, s.damage_coefficient * 100.0, sentry.stats.value(Stats.DAMAGE)])
	check(d.health < d.max_health(), "the dummy lost health (%.0f/%.0f)" % [d.health, d.max_health()])
	_clear_dummies()


func _check_sentry_limit(h: Hero) -> void:
	step("bolt sentry: a third sentry removes the oldest")
	var skill: EngiSentrySkill = h.skills[&"special"]
	var list := skill.active()
	# An id, not the node: a freed node compares equal to null.
	var first_id := list[0].get_instance_id() if not list.is_empty() else 0
	for i in 2:
		skill.stock = skill.max_stock()
		skill.recharge_left = 0.0
		h.look_toward(Vector3(-4 + 8 * i, 0, 22))
		await frames(2)
		await _tap(&"special")
	await frames(2)
	check(skill.active().size() == (skill.def as EngiSentryDef).max_active, "%d sentries out (limit %d)" % [skill.active().size(), (skill.def as EngiSentryDef).max_active])
	check(first_id != 0 and not is_instance_id_valid(first_id), "the oldest sentry was removed")
	skill.clear_all("scenario cleanup")
	await frames(2)


# --- Helpers --------------------------------------------------------------------

func _gone_or_dead(id: int) -> bool:
	if not is_instance_id_valid(id):
		return true
	var actor := instance_from_id(id) as Actor
	return actor == null or not actor.alive


## The mine's state, or SPENT once it is freed.
func _mine_state(id: int) -> EngiMine.State:
	if not is_instance_id_valid(id):
		return EngiMine.State.SPENT
	return (instance_from_id(id) as EngiMine).state


func _on_hit(info: DamageInfo, victim: Actor, _dealt: float) -> void:
	_hits.append({
		"source": info.source,
		"attacker_id": info.attacker.get_instance_id() if info.attacker != null else 0,
		"victim_id": victim.get_instance_id(),
		"amount": info.amount,
	})


## Hits with `source` dealt by `attacker`.
func _hits_by(source: StringName, attacker: Actor) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for hit in _hits:
		if hit.source == source and hit.attacker_id == attacker.get_instance_id():
			found.append(hit)
	return found


## Hits with `source` taken by `victim`.
func _hits_on(source: StringName, victim: Actor) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for hit in _hits:
		if hit.source == source and hit.victim_id == victim.get_instance_id():
			found.append(hit)
	return found


func _dummy(at: Vector3, health: float) -> TargetDummy:
	var d := spawn_dummy(at, health)
	_dummies.append(d)
	return d


func _clear_dummies() -> void:
	for d in _dummies:
		if is_instance_valid(d):
			d.queue_free()
	_dummies.clear()


func _place_hero(h: Hero, at: Vector3) -> void:
	h.global_position = at
	h.velocity = Vector3.ZERO
	await seconds(0.3)


## Presses an action for two physics frames, so the hero's input check sees it once.
func _tap(action: StringName) -> void:
	await frames(1)
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)
