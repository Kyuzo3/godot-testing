## The skeleton's proof: the stage is set up to be seen and walked on, the hero moves and jumps,
## Strafe tracks and kills a target, and the kill pays gold and experience.
extends Scenario


func run() -> void:
	var h := hero()
	# Only the scenario's own target may be around: live monsters would steal the lock-on.
	(main().get_node(^"Director") as Director).enabled = false
	for monster in get_tree().get_nodes_in_group(&"monsters"):
		monster.queue_free()

	step("structure")
	var camera := get_viewport().get_camera_3d()
	check(camera != null and camera == h.camera, "the hero camera is current")
	check(not get_tree().root.find_children("*", "DirectionalLight3D", true, false).is_empty(), "there is a sun")
	check(not get_tree().root.find_children("*", "WorldEnvironment", true, false).is_empty(), "there is an environment")
	check(Targeting.has_line_of_sight(h, camera.global_position, h.center()), "nothing blocks the camera's view of the hero")
	await seconds(0.5)
	check(h.is_on_floor(), "the hero stands on the ground (y %.2f)" % h.global_position.y)
	var nav_map := h.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(nav_map, Vector3(0, 0, 30), Vector3(0, 0, -40), true)
	check(path.size() >= 2, "the navigation mesh has a path across the stage (%d points)" % path.size())

	step("move, sprint and jump")
	var start := h.global_position
	Input.action_press(&"move_forward")
	await seconds(1.0)
	var walked := start.distance_to(h.global_position)
	Input.action_press(&"sprint")
	await frames(2)
	Input.action_release(&"sprint")
	await seconds(0.2)
	check(h.sprinting, "sprint turns on while moving forward")
	var before_sprint := h.global_position
	await seconds(1.0)
	var sprinted := before_sprint.distance_to(h.global_position)
	Input.action_release(&"move_forward")
	check(walked > 5.0 and sprinted > walked, "walked %.1f m in 1 s, sprinted %.1f m in 1 s" % [walked, sprinted])
	await seconds(0.3)
	var ground_y := h.global_position.y
	Input.action_press(&"jump")
	await frames(2)
	Input.action_release(&"jump")
	await seconds(h.tuning.time_to_apex)
	check(h.global_position.y - ground_y > h.tuning.jump_height * 0.8, "jump reached %.2f m (tuned %.2f m)" % [h.global_position.y - ground_y, h.tuning.jump_height])
	await seconds(1.0)

	step("strafe kills a target and the kill pays")
	var dummy := spawn_dummy(h.global_position + Vector3(2, 0, -20), 100.0)
	await frames(3)
	h.look_toward(dummy.center())
	await frames(2)
	check(h.target == dummy, "auto-aim tracks the dummy")
	var gold_before := Run.gold
	var xp_before := Run.xp + Run.level * 1000.0
	# Aim a little off so only tracking can make the arrows hit.
	h.look_at_angles(h.camera_yaw.rotation_degrees.y + 6.0, h.camera_pitch.rotation_degrees.x)
	Input.action_press(&"primary")
	var dummy_ref: WeakRef = weakref(dummy)
	var killed := await wait_until(func() -> bool: return dummy_ref.get_ref() == null or not (dummy_ref.get_ref() as Actor).alive, 5.0)
	Input.action_release(&"primary")
	check(killed, "seeking arrows killed the dummy")
	check(Run.gold > gold_before, "the kill paid gold (%d -> %d)" % [gold_before, Run.gold])
	check(Run.xp + Run.level * 1000.0 > xp_before, "the kill paid experience (level %d, xp %.0f)" % [Run.level, Run.xp])

	step("skill refuses on cooldown and logs it")
	var glaive: Ability = h.skills[&"secondary"]
	glaive.stock = 0
	glaive.recharge_left = 3.0
	check(not glaive.try_activate("scenario"), "a skill with no charges refuses")
