## Checks the Ranger's secondary, utility and special skills: Laser Glaive damage and bounces,
## Blink distance and walls, Arrow Rain hits and slow, auto-cast, and logged refusals.
## Runs on the flat test arena, whose layout it relies on:
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/skills_check.gd -Seconds 120
extends Scenario

## Where the hero stands for open-ground checks (the stage's spawn).
const OPEN_GROUND := Vector3(0, 0.1, 30)
## In front of the stage's Rock (a box from x -24..-16, z -24..-16, 4 m high).
const BEFORE_ROCK := Vector3(-20, 0.1, -4)
## Dummy move speed the slow check halves (dummies don't walk, so they start at 0).
const DUMMY_SPEED := 10.0

## Every hit seen through Combat: { source, victim, amount }.
var _hits: Array[Dictionary] = []
var _dummies: Array[TargetDummy] = []


func run() -> void:
	var h := hero()
	var director := main().get_node_or_null(^"Director")
	if director != null:
		director.process_mode = Node.PROCESS_MODE_DISABLED
		Log.info("scenario", "director paused so only test dummies are around")
	# No crits, so every hit can be checked against its percentage.
	h.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, -100.0)
	Combat.hit_landed.connect(_on_hit)

	await _check_glaive(h)
	await _check_glaive_refusal(h)
	await _check_blink(h)
	await _check_blink_wall(h)
	await _check_arrow_rain(h)
	await _check_arrow_rain_casts(h)

	Combat.hit_landed.disconnect(_on_hit)
	h.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, 0.0)


# --- Laser Glaive -------------------------------------------------------------

func _check_glaive(h: Hero) -> void:
	step("laser glaive: 250% first hit, x1.1 per bounce, 6 bounces across 3 dummies")
	await _place_hero(h, OPEN_GROUND)
	# In a line so the chain visits all three: d1 -> d2 (6 m) -> d3 (4 m) -> d2 -> d3 ...
	var d1 := _dummy(Vector3(0, 0, 12))
	var d2 := _dummy(Vector3(6, 0, 12))
	var d3 := _dummy(Vector3(10, 0, 12))
	await frames(3)
	h.look_toward(d1.center())
	await frames(3)
	check(h.target == d1, "the hero tracks the first dummy")
	var glaive: LaserGlaive = h.skills[&"secondary"]
	var gdef := glaive.def as GlaiveDef
	_hits.clear()
	await _tap(&"secondary")
	var expected_hits := gdef.max_bounces + 1
	await wait_until(func() -> bool: return _hits_from(&"laser_glaive").size() >= expected_hits, 5.0)
	await seconds(0.5)
	var hits := _hits_from(&"laser_glaive")
	check(hits.size() == expected_hits, "glaive hit %d times (expected %d)" % [hits.size(), expected_hits])
	if hits.is_empty():
		_clear_dummies()
		return
	var base := h.stats.value(Stats.DAMAGE)
	check(hits[0].victim == d1, "the first hit is on the tracked dummy")
	check(absf(hits[0].amount - base * gdef.damage_coefficient) < 0.01,
		"first hit %.2f = %.0f%% of %.1f" % [hits[0].amount, gdef.damage_coefficient * 100.0, base])
	var growth_ok := true
	var never_same_twice := true
	var victims: Array = []
	for i in hits.size():
		if not victims.has(hits[i].victim):
			victims.append(hits[i].victim)
		if i == 0:
			continue
		if absf(hits[i].amount - hits[i - 1].amount * gdef.bounce_damage_multiplier) > 0.01:
			growth_ok = false
		if hits[i].victim == hits[i - 1].victim:
			never_same_twice = false
	check(growth_ok, "each bounce deals x%.2f the previous hit (last %.2f = %.0f%%)" % [gdef.bounce_damage_multiplier, hits[-1].amount, hits[-1].amount / base * 100.0])
	check(never_same_twice, "the glaive never hits the same dummy twice in a row")
	check(victims.size() == 3, "the glaive reached all 3 dummies (%d)" % victims.size())
	_clear_dummies()


func _check_glaive_refusal(h: Hero) -> void:
	step("laser glaive: refuses on cooldown, and with no target")
	await frames(3)
	var glaive: LaserGlaive = h.skills[&"secondary"]
	check(not glaive.try_activate("scenario"), "glaive refuses on cooldown: %s" % glaive._refusal())
	await _ready_again(glaive)
	h.look_at_angles(0.0, 40.0)
	await frames(3)
	check(h.target == null, "nothing is tracked when looking at the sky")
	check(glaive._refusal().contains("no target"), "the refusal names its reason: '%s'" % glaive._refusal())
	check(not glaive.try_activate("scenario"), "glaive refuses with no target")


# --- Blink --------------------------------------------------------------------

func _check_blink(h: Hero) -> void:
	step("blink: about 20 m along the camera, model hidden, vertical speed reset")
	await _place_hero(h, OPEN_GROUND)
	var blink: Blink = h.skills[&"utility"]
	var bdef := blink.def as BlinkDef
	var expected := h.stats.value(Stats.MOVE_SPEED) * bdef.speed_multiplier * bdef.duration
	h.look_at_angles(0.0, 0.0)
	await frames(2)
	var start := h.global_position
	await _tap(&"utility")
	check(blink.is_busy() and not h.model.visible, "the hero is hidden while blinking")
	while blink.is_busy():
		await frames(1)
	check(h.model.visible, "the hero shows again after the blink")
	check(absf(h.velocity.y) < 1.0, "vertical speed reset after the blink (%.2f)" % h.velocity.y)
	var flat := Vector2(h.global_position.x - start.x, h.global_position.z - start.z).length()
	check(absf(flat - expected) < 1.0, "level blink went %.1f m (expected %.1f)" % [flat, expected])
	check(not blink.try_activate("scenario"), "blink refuses on cooldown: %s" % blink._refusal())

	step("blink: up and down follow the camera")
	await _ready_again(blink)
	await _place_hero(h, OPEN_GROUND)
	h.look_at_angles(0.0, 45.0)
	await frames(2)
	start = h.global_position
	await _tap(&"utility")
	while blink.is_busy():
		await frames(1)
	var rise := h.global_position.y - start.y
	check(rise > expected * 0.6, "blink looking 45 degrees up rose %.1f m" % rise)
	await wait_until(func() -> bool: return h.is_on_floor(), 4.0)


func _check_blink_wall(h: Hero) -> void:
	step("blink: stops at a wall, never inside it")
	var blink: Blink = h.skills[&"utility"]
	await _ready_again(blink)
	await _place_hero(h, BEFORE_ROCK)
	h.look_toward(Vector3(BEFORE_ROCK.x, h.camera.global_position.y, -40.0))
	await frames(2)
	var start := h.global_position
	await _tap(&"utility")
	while blink.is_busy():
		await frames(1)
	var travelled := start.distance_to(h.global_position)
	check(h.global_position.z > -16.0, "blink stopped before the rock face at z -16 (z %.2f, %.1f m)" % [h.global_position.z, travelled])
	check(not _inside_world(h), "the hero is not inside geometry after the blink")
	await seconds(0.3)


# --- Arrow Rain ---------------------------------------------------------------

func _check_arrow_rain(h: Hero) -> void:
	step("arrow rain: hop, aim, confirm with primary, 19 hits and the slow")
	await _place_hero(h, OPEN_GROUND)
	var rain: ArrowRain = h.skills[&"special"]
	var rdef := rain.def as ArrowRainDef
	var stays := _dummy(Vector3(3, 0, 15))
	var leaves := _dummy(Vector3(-2, 0, 15))
	for d: TargetDummy in [stays, leaves]:
		d.stats.set_modifier(&"scenario_speed", Stats.MOVE_SPEED, DUMMY_SPEED)
	await frames(3)
	var ground_y := h.global_position.y
	await _tap(&"special")
	await seconds(rdef.hop_time + 0.15)
	check(rain.is_busy() and h.hovering, "the hero hovers in aim mode")
	check(h.global_position.y - ground_y > rdef.hop_height * 0.9, "the hop rose %.1f m" % (h.global_position.y - ground_y))
	h.look_toward(Vector3(0, 0, 15))
	await frames(3)
	check(rain._aim_valid and rain._reticle != null and rain._reticle.visible, "the reticle is on the ground under the crosshair")
	# Where the crosshair ray meets the flat ground (y 0); the camera orbits, so this is not exactly the look point.
	var eye := h.camera.global_position
	var ray := h.aim_direction()
	var on_ground := eye + ray * (-eye.y / ray.y)
	check(rain._aim_point.distance_to(on_ground) < 0.5,
		"the reticle is where the crosshair meets the ground (%.1f, %.1f), expected (%.1f, %.1f)" % [rain._aim_point.x, rain._aim_point.z, on_ground.x, on_ground.z])
	_hits.clear()
	await _tap(&"primary")
	check(not rain.is_busy() and not h.hovering, "primary confirmed the cast and the hover ended")
	check(not rain.try_activate("scenario"), "arrow rain refuses on cooldown: %s" % rain._refusal())
	await frames(4)
	var slowed := DUMMY_SPEED * (1.0 - rdef.slow_percent / 100.0)
	check(is_equal_approx(stays.stats.value(Stats.MOVE_SPEED), slowed),
		"a dummy inside is slowed (speed %.1f of %.1f)" % [stays.stats.value(Stats.MOVE_SPEED), DUMMY_SPEED])
	await seconds(1.5)
	leaves.global_position = Vector3(-2, 0, -20)
	await frames(4)
	check(is_equal_approx(leaves.stats.value(Stats.MOVE_SPEED), DUMMY_SPEED), "the slow is removed when a dummy leaves (speed %.1f)" % leaves.stats.value(Stats.MOVE_SPEED))
	leaves.global_position = Vector3(-2, 0, 15)
	await frames(4)
	check(is_equal_approx(leaves.stats.value(Stats.MOVE_SPEED), slowed), "the slow comes back when it walks in again (speed %.1f)" % leaves.stats.value(Stats.MOVE_SPEED))
	await wait_until(func() -> bool: return h.is_on_floor(), 4.0)
	check(h.is_on_floor(), "the hero dropped back to the ground")
	await seconds(rdef.zone_duration)
	var on_stays := _hits_from(&"arrow_rain").filter(func(hit: Dictionary) -> bool: return hit.victim == stays)
	var base := h.stats.value(Stats.DAMAGE)
	var total := 0.0
	var each_ok := true
	for hit: Dictionary in on_stays:
		total += hit.amount
		if absf(hit.amount - base * rdef.damage_coefficient) > 0.01:
			each_ok = false
	check(on_stays.size() == rdef.hit_count, "a dummy inside the whole time took %d hits (expected %d)" % [on_stays.size(), rdef.hit_count])
	check(each_ok, "each hit is %.0f%% (%.2f), %.1f in total" % [rdef.damage_coefficient * 100.0, base * rdef.damage_coefficient, total])
	check(is_equal_approx(stays.stats.value(Stats.MOVE_SPEED), DUMMY_SPEED) and is_equal_approx(leaves.stats.value(Stats.MOVE_SPEED), DUMMY_SPEED),
		"the slow is removed from everyone when the zone ends")
	_clear_dummies()


func _check_arrow_rain_casts(h: Hero) -> void:
	var rain: ArrowRain = h.skills[&"special"]
	var rdef := rain.def as ArrowRainDef

	step("arrow rain: the special button also confirms")
	await _ready_again(rain)
	await _place_hero(h, OPEN_GROUND)
	await _tap(&"special")
	await seconds(rdef.hop_time + 0.15)
	h.look_toward(Vector3(-10, 0, 10))
	await frames(3)
	var zones_before := _zone_count()
	await _tap(&"special")
	check(not rain.is_busy() and _zone_count() == zones_before + 1, "a second special press cast the zone")

	step("arrow rain: casts by itself after the aim time")
	await wait_until(func() -> bool: return h.is_on_floor(), 4.0)
	await _ready_again(rain)
	await _tap(&"special")
	await seconds(rdef.hop_time + 0.15)
	h.look_toward(Vector3(10, 0, 10))
	zones_before = _zone_count()
	await seconds(rdef.auto_cast_time - 0.5)
	check(rain.is_busy(), "still aiming before the auto-cast time")
	await seconds(0.8)
	check(not rain.is_busy() and _zone_count() == zones_before + 1, "the zone was cast by itself after %.1f s" % rdef.auto_cast_time)
	await wait_until(func() -> bool: return h.is_on_floor(), 4.0)


# --- Helpers ------------------------------------------------------------------

func _on_hit(info: DamageInfo, victim: Actor, _dealt: float) -> void:
	_hits.append({ "source": info.source, "victim": victim, "amount": info.amount })


func _hits_from(source: StringName) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for hit in _hits:
		if hit.source == source:
			found.append(hit)
	return found


func _dummy(at: Vector3) -> TargetDummy:
	var d := spawn_dummy(at, 5000.0)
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


func _ready_again(ability: Ability) -> void:
	ability.stock = ability.max_stock()
	ability.recharge_left = 0.0
	await frames(1)


func _zone_count() -> int:
	var count := 0
	for child in main().get_children():
		if child is ArrowRainZone and not child.is_queued_for_deletion():
			count += 1
	return count


## True if the hero's body, slightly shrunk and lifted off the floor, overlaps world geometry.
func _inside_world(h: Hero) -> bool:
	var body := h.get_node(^"BodyShape") as CollisionShape3D
	var capsule := (body.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.radius -= 0.02
	capsule.height -= 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = body.global_transform.translated(Vector3.UP * 0.05)
	query.collision_mask = Layers.WORLD
	query.exclude = [h.get_rid()]
	return not h.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
