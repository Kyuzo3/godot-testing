## The real level with every part: the spawner fills the hotel, the director places monsters, the player
## walks out of the truck, activates the extraction point, loot is brought in until the goal is met,
## the chute takes it, the blackout starts, the truck calls, the player returns and the level is won.
## Loot is moved by the scenario (carrying is proven in core_chain); this checks the parts together.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/full_run.gd -Seconds 180
extends Scenario


func run() -> void:
	var p := player()
	var director := main().get_node_or_null(^"Director") as MonsterDirector
	var hud := main().get_node_or_null(^"HUD")
	check(director != null and hud != null, "director and HUD are in main")
	check(Haul.points.size() == 1, "one extraction point (level 1)")
	await seconds(1.0)
	check(Haul.valuables.size() >= 20, "the spawner filled the hotel: %d valuables worth %d" % [Haul.valuables.size(), Haul.value_left()])
	check(Haul.value_left() >= Haul.rules.quota, "enough loot for the quota (%d of %d)" % [Haul.value_left(), Haul.rules.quota])

	step("walk out of the truck")
	var start := p.global_position
	await walk_to(start + Vector3(0, 0, -6), 0.6, 8.0)
	check(p.global_position.distance_to(start) > 4.0 and p.is_on_floor(), "walked out onto the forecourt at %s" % p.global_position)

	step("monsters")
	var spawned := await wait_until(func() -> bool: return not director.monsters().is_empty(), 20.0)
	check(spawned, "the director placed %d monsters" % director.monsters().size())
	# Monsters griefing the zone is real play (Nibblers chip loot); this run checks the extraction itself.
	director.enabled = false
	for m in director.monsters():
		director.despawn(m, "scenario: clear the way for the extraction check")
	await frames(2)

	step("extraction")
	var point := Haul.points[0] as ExtractionPoint
	point.interact(p)
	check(point.state == ExtractionPoint.State.ACTIVE and point.goal == Haul.rules.quota, "activated with goal %d" % point.goal)
	var heard_alarm := [false]
	Hearing.made.connect(func(_pos: Vector3, _r: float, source: Node, _why: String) -> void:
		if source == point:
			heard_alarm[0] = true)
	var sorted := Haul.valuables.filter(func(v: Valuable) -> bool: return is_instance_valid(v))
	sorted.sort_custom(func(a: Valuable, b: Valuable) -> bool: return a.value() > b.value())
	var placed := 0
	var total := 0
	for v: Valuable in sorted:
		if total >= point.goal:
			break
		v.global_position = point.global_position + Vector3(randf_range(-1.0, 1.0), 0.6 + placed * 0.05, randf_range(-1.0, 1.0))
		v.linear_velocity = Vector3.ZERO
		total += v.value()
		placed += 1
		await frames(3)
	Log.info("scenario", "moved %d valuables worth %d into the zone" % [placed, total])
	check(await wait_until(func() -> bool: return Haul.state == Haul.State.ALL_EXTRACTED, 12.0), "extracted %d, all done" % Haul.extracted)
	check(heard_alarm[0], "the countdown alarm made noise")
	check(Haul.extracted >= Haul.rules.quota, "the quota is met (%d / %d)" % [Haul.extracted, Haul.rules.quota])

	step("blackout and return")
	await seconds(0.5)
	var lit := 0
	for l in level().find_children("*", "Light3D", true, false):
		if (l as Light3D).visible and (l as Light3D).light_energy > 0.05:
			lit += 1
	Log.info("scenario", "%d lights still on after the blackout" % lit)
	var truck := level().truck()
	p.global_position = truck.player_spawn().global_position
	p.health.hurt(30, self, "scenario: hurt before the truck heal")
	var hp := p.health.current
	await seconds(0.5)
	check(p.health.current > hp, "the truck healed the returning player (%.0f -> %.0f)" % [hp, p.health.current])
	truck.interact(p)
	check(Haul.state == Haul.State.WON, "left in the truck: level won with %d" % Haul.extracted)
	await seconds(1.0)
