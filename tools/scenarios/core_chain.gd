## The skeleton's proof on the arena: discover, grab and carry a valuable, drop it (a knock costs value
## and makes noise), activate an extraction point and extract it, throw a valuable into a target
## (it hurts the target and loses value), finish the second point, leave in the truck and win.
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/core_chain.gd -Seconds 90
extends Scenario


func run() -> void:
	var lvl := level()
	var p := player()
	var vase_a := lvl.get_node(^"VaseA") as Valuable
	var vase_b := lvl.get_node(^"VaseB") as Valuable
	var vase_c := lvl.get_node(^"VaseC") as Valuable
	var west := lvl.get_node(^"ExtractionWest") as ExtractionPoint
	var east := lvl.get_node(^"ExtractionEast") as ExtractionPoint
	var dummy_health := Health.of(lvl.get_node(^"TargetDummy"))
	check(Haul.state == Haul.State.PLAYING and Haul.points.size() == 2, "level playing with %d extraction points" % Haul.points.size())


	step("discover")
	await walk_to(Vector3(0, 0, 7), 0.4)
	check(await wait_until(func() -> bool: return vase_a.discovered, 2.0), "a vase in view was discovered")

	step("activate the west point")
	await walk_to(west.global_position + Vector3(1.75, 0, 0.2), 0.4)
	p.look_toward(west.get_node(^"Button").global_position)
	await frames(2)
	p.interact()
	check(west.state == ExtractionPoint.State.ACTIVE and west.goal == 500, "west active with goal %d" % west.goal)
	p.interact()
	east.interact(p)
	check(east.state == ExtractionPoint.State.IDLE, "only one point at a time: east stays idle")

	step("grab and carry vase A into the zone (held items count)")
	await walk_to(vase_a.global_position + Vector3(0, 0, 1.8), 0.4)
	check(await grab(vase_a), "the beam holds vase A")
	p.look_toward(p.eye_position() + Vector3(0, 0, -5))
	await seconds(0.6)
	check(vase_a.global_position.y > 0.8, "vase A is lifted to eye level (y %.2f)" % vase_a.global_position.y)
	await walk_to(west.global_position + Vector3(2.0, 0, 0), 0.4)
	var done := await wait_until(func() -> bool: return west.state == ExtractionPoint.State.DONE, 5.0)
	check(done and Haul.extracted >= 500, "west extracted, hauled %d" % Haul.extracted)
	check(not is_instance_valid(vase_a) and p.beam.held == null, "vase A is gone and the beam is empty")
	await let_go()

	step("a fall knocks value off and makes noise")
	var heard := [0]
	var listen := func(_pos: Vector3, _r: float, source: Node, _why: String) -> void:
		if source == vase_c:
			heard[0] += 1
	Hearing.made.connect(listen)
	var before := vase_c.value()
	vase_c.global_position += Vector3(0, 2.5, 0)
	await seconds(1.5)
	Hearing.made.disconnect(listen)
	check(vase_c.value() < before, "the fall cost value: %d -> %d" % [before, vase_c.value()])
	check(heard[0] > 0, "the knock made noise")

	step("throw vase B into the target")
	var hp := dummy_health.current
	var target := lvl.get_node(^"TargetDummy") as Node3D
	vase_b.global_position = target.global_position + Vector3(0, 1.0, 2.5)
	vase_b.last_release_time = Grabbable.now()  # counts as thrown
	vase_b.linear_velocity = Vector3(0, 0, -12)
	await seconds(1.0)
	check(dummy_health.current < hp, "the target was hurt: %.0f -> %.0f" % [hp, dummy_health.current])
	check(not is_instance_valid(vase_b) or vase_b.value() < vase_b.base_value, "vase B lost value hitting it")

	step("second point and leave")
	check(Haul.leave_refusal() != "", "can't leave before every point is done: %s" % Haul.leave_refusal())
	east.interact(p)
	check(east.state == ExtractionPoint.State.ACTIVE, "east active with goal %d" % east.goal)
	vase_c.global_position = east.global_position + Vector3(0, 0.4, 0)
	vase_c.linear_velocity = Vector3.ZERO
	check(await wait_until(func() -> bool: return Haul.state == Haul.State.ALL_EXTRACTED, 6.0), "all extracted, hauled %d" % Haul.extracted)
	var truck := lvl.truck()
	p.global_position = truck.player_spawn().global_position
	await seconds(0.3)
	p.look_toward(truck.get_node(^"Lever").global_position)
	await frames(2)
	p.interact()
	check(Haul.state == Haul.State.WON, "left in the truck: level won")
