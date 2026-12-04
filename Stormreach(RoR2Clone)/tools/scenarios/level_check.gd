## Stage 1 and the teleporter: the stage is set up to be seen and walked on, the saved navigation
## reaches the teleporter spots and most chest spots, every marker sits on the ground, the hero
## can't leave the world, and the teleporter event runs from "Charge teleporter" to "Leave".
extends Scenario

const NAV_PATH := "res://level/stage_1_navmesh.res"

var _signals: Dictionary = {}
var _objectives: PackedStringArray = []


func run() -> void:
	var h := hero()
	var stage := main().stage
	_listen()

	step("structure")
	var camera := get_viewport().get_camera_3d()
	check(camera != null and camera == h.camera, "the hero camera is current")
	var suns := get_tree().root.find_children("*", "DirectionalLight3D", true, false)
	check(not suns.is_empty() and (suns[0] as DirectionalLight3D).shadow_enabled, "there is a sun with shadows")
	var envs := get_tree().root.find_children("*", "WorldEnvironment", true, false)
	var env: Environment = (envs[0] as WorldEnvironment).environment if not envs.is_empty() else null
	check(env != null and env.sky != null and env.fog_enabled, "there is an environment with sky and fog")
	check(Targeting.has_line_of_sight(h, camera.global_position, h.center()), "nothing blocks the camera's view of the hero")
	await seconds(0.5)
	check(h.is_on_floor(), "the hero stands on the ground at spawn (y %.2f)" % h.global_position.y)
	check(h.global_position.distance_to(stage.hero_spawn().origin) < 1.0, "the hero is at HeroSpawn")

	step("navigation")
	var saved := load(NAV_PATH) as NavigationMesh
	check(saved != null and saved.get_polygon_count() > 0, "the saved navigation mesh has %d polygons" % (saved.get_polygon_count() if saved else 0))
	check(stage.navigation.navigation_mesh.resource_path == NAV_PATH, "the stage uses the saved mesh, so it never bakes at start")
	await frames(5)
	var map := h.get_world_3d().navigation_map
	var spawn := stage.hero_spawn().origin
	for spot in stage.teleporter_spots():
		check(_reaches(map, spawn, spot.global_position), "a path leads from the spawn to %s" % spot.name)
	var chest_spots := get_tree().get_nodes_in_group(&"chest_spot")
	var reached := 0
	for node in chest_spots:
		var spot := node as Marker3D
		if _reaches(map, spawn, spot.global_position):
			reached += 1
		else:
			Log.info("scenario", "no walking path to %s (%.0f, %.1f, %.0f)" % [spot.name, spot.global_position.x, spot.global_position.y, spot.global_position.z])
	check(chest_spots.size() >= 20 and reached >= chest_spots.size() * 0.8, "paths reach %d of %d chest spots" % [reached, chest_spots.size()])

	step("markers sit on the ground")
	# Chests stand on chest spots; remove them so the ground ray sees the terrain.
	for chest in main().get_node(^"InteractableSpawner").get_children():
		chest.free()
	await frames(2)
	var floating: PackedStringArray = []
	var markers: Array = []
	markers.append_array(chest_spots)
	markers.append_array(stage.teleporter_spots())
	markers.append(stage.get_node(^"HeroSpawn"))
	for node in markers:
		var marker := node as Marker3D
		var y := _ground_below(marker.global_position + Vector3.UP * 2.0)
		if absf(marker.global_position.y - y) > 0.5:
			floating.append("%s (%.2f m)" % [marker.name, marker.global_position.y - y])
	check(floating.is_empty(), "all %d markers are within 0.5 m of the ground %s" % [markers.size(), ", ".join(floating)])

	step("walking and the boundary")
	var start := h.global_position
	Input.action_press(&"move_forward")
	Input.action_press(&"sprint")
	await frames(2)
	Input.action_release(&"sprint")
	var lowest := h.global_position.y
	for i in 50:
		await seconds(0.1)
		lowest = minf(lowest, h.global_position.y)
	Input.action_release(&"move_forward")
	await seconds(0.3)
	check(start.distance_to(h.global_position) > 30.0 and lowest > start.y - 5.0 and h.is_on_floor(),
		"walked %.0f m forward for 5 s without falling (lowest y %.1f)" % [start.distance_to(h.global_position), lowest])
	_put_hero(h, Vector3(0, 0, -168), 0.0)
	Input.action_press(&"move_forward")
	await seconds(4.0)
	Input.action_release(&"move_forward")
	check(h.global_position.z > -184.0 and h.global_position.y > -10.0, "the north boundary holds the hero (z %.1f)" % h.global_position.z)

	await _teleporter_flow(h, stage)


func _teleporter_flow(h: Hero, stage: Stage) -> void:
	step("teleporter: placed and idle")
	var tp := stage.teleporter
	check(tp != null, "the stage placed a teleporter")
	if tp == null:
		return
	var on_spot := stage.teleporter_spots().any(func(s: Marker3D) -> bool: return s.global_position.distance_to(tp.global_position) < 0.1)
	check(on_spot, "it stands on a teleporter spot")
	check(tp.state == Teleporter.State.IDLE and tp.prompt == "Charge teleporter", "it is idle with prompt \"%s\"" % tp.prompt)
	tp.tuning.charge_seconds = 4.0
	tp.tuning.boss_grace_seconds = 1.0

	step("teleporter: no boss reported counts as defeated")
	var spare := (stage.teleporter_scene.instantiate()) as Teleporter
	stage.add_child(spare)
	spare.global_position = Vector3(0, -40, 0)
	spare.interact(h)
	await seconds(1.4)
	check(spare.bosses_defeated, "after %.1f s with no boss the bosses count as defeated" % tp.tuning.boss_grace_seconds)
	spare.queue_free()
	await frames(2)
	_signals.clear()

	step("teleporter: charge it")
	Run.add_gold(40, "scenario")
	var level_xp := Run.level * 1000.0 + Run.xp
	_put_hero(h, tp.global_position + Vector3(0, 0, 4.8), 0.0)
	await seconds(0.3)
	check(h.focused == tp, "the hero's interact reach finds the teleporter")
	await press(&"interact")
	await frames(2)
	check(_signals.has("event_started"), "using it starts the event")
	check(tp.state == Teleporter.State.CHARGING, "it is charging")
	check(Run.gold == 0 and Run.level * 1000.0 + Run.xp > level_xp, "unspent gold became experience (gold %d, level %d, xp %.0f)" % [Run.gold, Run.level, Run.xp])
	var boss := spawn_dummy(tp.global_position + Vector3(8, 1.5, 0), 300.0)
	boss.is_boss = true
	Run.boss_spawned.emit(boss)
	check(not tp.interact(h) and tp.refusal(h).begins_with("still charging"), "using it while charging is refused: %s" % tp.refusal(h))

	step("teleporter: charge pauses outside the zone")
	var away := tp.global_position + (Vector3(-tp.global_position.x, 0, -tp.global_position.z).normalized()) * (tp.tuning.radius + 10.0)
	_put_hero(h, away, 0.0)
	await seconds(0.5)
	var paused_at := tp.charge
	await seconds(1.0)
	check(is_equal_approx(tp.charge, paused_at), "outside the zone the charge stays at %d%%" % int(paused_at * 100.0))
	_put_hero(h, tp.global_position + Vector3(0, 0, 4.8), 0.0)
	var charged := await wait_until(func() -> bool: return _signals.has("charged"), 8.0)
	check(charged and tp.state == Teleporter.State.CHARGED, "it charged and emitted teleporter_charged")
	for milestone in ["25%", "50%", "75%"]:
		check(Array(_objectives).any(func(t: String) -> bool: return t.contains(milestone)), "the objective showed %s" % milestone)

	step("teleporter: boss alive, then dead")
	check(not tp.interact(h) and tp.refusal(h).begins_with("boss alive"), "using it with the boss alive is refused: %s" % tp.refusal(h))
	check(tp.prompt != "Leave", "with the boss alive the prompt is \"%s\", not Leave" % tp.prompt)
	Combat.deal(DamageInfo.fixed(10000.0, &"scenario", h), boss)
	Run.bosses_defeated.emit()
	await frames(2)
	check(tp.prompt == "Leave", "the prompt is now \"%s\"" % tp.prompt)

	step("teleporter: leave")
	await press(&"interact")
	await frames(2)
	check(_signals.has("stage_cleared"), "leaving emitted stage_cleared")
	check(not Run.running and _signals.get("won", false), "the run ended as a win")


func _listen() -> void:
	Run.teleporter_event_started.connect(func(_t: Node3D) -> void: _signals["event_started"] = true)
	Run.teleporter_charged.connect(func() -> void: _signals["charged"] = true)
	Run.stage_cleared.connect(func() -> void: _signals["stage_cleared"] = true)
	Run.run_ended.connect(func(won: bool) -> void: _signals["won"] = won)
	Run.objective_changed.connect(func(text: String) -> void: _objectives.append(text))


func _reaches(map: RID, from: Vector3, to: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	return path.size() >= 2 and path[path.size() - 1].distance_to(to) < 1.5


func _ground_below(from: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 300.0, Layers.WORLD)
	var hit := hero().get_world_3d().direct_space_state.intersect_ray(query)
	return (hit.position as Vector3).y if not hit.is_empty() else -INF


## Puts the hero on the ground at `point` (x and z), facing `yaw` degrees.
func _put_hero(h: Hero, point: Vector3, yaw: float) -> void:
	var y := _ground_below(Vector3(point.x, 200.0, point.z))
	h.global_position = Vector3(point.x, y + 0.1, point.z)
	h.velocity = Vector3.ZERO
	h.look_at_angles(yaw, -10.0)
	Log.info("scenario", "hero moved to (%.0f, %.1f, %.0f)" % [point.x, y, point.z])
