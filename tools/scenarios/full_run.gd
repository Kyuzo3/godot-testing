## The whole stage with every part together: monsters spawn and fight, the hero buys a chest, reaches
## the teleporter, charges it, the real boss spawns and dies, the hero leaves and the run is won.
## The hero is made very tough and the charge short, so the run checks the flow, not the balance.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/full_run.gd -Seconds 240
extends Scenario


func run() -> void:
	var h := hero()
	h.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, 100000.0)
	h.health = h.max_health()
	var stage := main().stage
	var teleporter := stage.teleporter
	check(teleporter != null, "a teleporter was placed")
	if teleporter == null:
		return

	step("monsters come while the hero fights")
	Input.action_press(&"primary")
	var spawned := await wait_until(func() -> bool: return not get_tree().get_nodes_in_group(&"monsters").is_empty(), 40.0)
	check(spawned, "the director spawned monsters (%d alive)" % get_tree().get_nodes_in_group(&"monsters").size())
	var kills := [0]
	Combat.actor_killed.connect(func(_info: DamageInfo, victim: Actor) -> void:
		if victim.team == Actor.Team.MONSTER:
			kills[0] += 1)
	var fought := 0.0
	while kills[0] == 0 and fought < 30.0:
		var near := Targeting.enemies_near(h, h.center(), 60.0)
		if not near.is_empty():
			h.look_toward(near[0].center())
		await seconds(0.2)
		fought += 0.2
	check(kills[0] > 0, "the hero killed %d monsters with Strafe, gold now %d" % [kills[0], Run.gold])

	step("buy a chest")
	var chests := main().get_node(^"InteractableSpawner").get_children()
	check(not chests.is_empty(), "%d chests on the stage" % chests.size())
	if not chests.is_empty():
		var chest := chests[0] as Interactable
		Run.add_gold(chest.cost(), "scenario: pay for a chest")
		check(chest.interact(h), "a chest opened")

	step("teleporter event")
	Input.action_release(&"primary")
	teleporter.tuning.charge_seconds = 8.0
	h.global_position = teleporter.global_position + Vector3(3, 1, 3)
	h.velocity = Vector3.ZERO
	await seconds(0.5)
	var boss_ref: Array = [null]
	var defeated := [false]
	var charged := [false]
	Run.boss_spawned.connect(func(boss: Actor) -> void: boss_ref[0] = boss)
	Run.bosses_defeated.connect(func() -> void: defeated[0] = true)
	Run.teleporter_charged.connect(func() -> void: charged[0] = true)
	check(teleporter.interact(h), "the teleporter starts charging")
	check(await wait_until(func() -> bool: return boss_ref[0] != null, 10.0), "the director spawned the boss")
	if boss_ref[0] != null:
		var boss: Actor = boss_ref[0]
		Log.info("scenario", "boss is %s with %.0f health" % [boss.display_name, boss.health])
		await seconds(2.0)
		# Armor softens each hit, so keep hitting until it falls.
		while is_instance_valid(boss) and boss.alive:
			Combat.deal(DamageInfo.fixed(boss.max_health(), &"scenario_finisher", h), boss)
			await frames(1)
	check(await wait_until(func() -> bool: return defeated[0], 5.0), "the boss died and the director reported it")
	check(await wait_until(func() -> bool: return charged[0], 20.0), "the teleporter finished charging")

	step("leave")
	var won := [false]
	Run.run_ended.connect(func(w: bool) -> void: won[0] = w)
	await seconds(0.5)
	check(teleporter.interact(h), "leaving through the teleporter")
	check(await wait_until(func() -> bool: return won[0], 3.0), "the run is won")
	check(h.alive, "the hero is alive at the end (%.0f health)" % h.health)
