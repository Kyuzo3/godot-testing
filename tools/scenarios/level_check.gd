## Checks the Saltmere Hotel: the player spawns in the truck and walks out, walks the navmesh path
## to the extraction point (pushing doors on the way), every extraction point, ValuableSpot and
## monster spot is reachable on the navmesh from the truck, spots sit on surfaces and not inside
## geometry, doors open by walking into them and by the beam, the blackout, and walking back in.
##   powershell -File .claude/scripts/play.ps1 -Scene res://level/test_main.tscn -Scenario res://tools/scenarios/level_check.gd -Seconds 120
extends Scenario

## Spots need at least this many per size (REFERENCE §3.4 level-1 caps: tiny 15, small 10, medium 2).
const MIN_SPOTS := {Valuable.Size.TINY: 15, Valuable.Size.SMALL: 10, Valuable.Size.MEDIUM: 2}
## A spot may be this far (horizontally) from the walkable area: tables and shelves stand off it.
const SPOT_REACH := 2.0

var map: RID
var start: Vector3


func run() -> void:
	var lvl := level()
	var p := player()
	var truck := lvl.truck()
	map = p.get_world_3d().navigation_map

	step("spawn in the truck")
	await frames(10)
	check(truck.cabin.overlaps_body(p), "player spawns inside the truck at %s" % p.global_position)

	step("walk out of the truck's open back")
	var outside := truck.global_transform * Vector3(0, 0, 4.8)
	await walk_to(outside, 0.4)
	check(not truck.cabin.overlaps_body(p) and p.is_on_floor() and absf(p.global_position.y) < 0.1,
		"player is out on the forecourt at %s" % p.global_position)

	step("navigation map")
	check(await wait_until(func() -> bool: return NavigationServer3D.map_get_iteration_id(map) > 0, 3.0), "navigation map is synced")
	start = NavigationServer3D.map_get_closest_point(map, outside)
	check(start.distance_to(outside) < 0.6, "the forecourt by the truck is on the navmesh (%.2f m off)" % start.distance_to(outside))

	step("extraction points reachable")
	var points := lvl.extraction_points()
	check(points.size() == 1, "%d extraction point (level 1 has one)" % points.size())
	for point in points:
		var target := (point as Node3D).global_position
		var path := _path_to(target)
		check(_reaches(path, target, 1.0), "%s reachable from the truck: %s" % [point.name, _describe(path)])
		check(target.distance_to(truck.global_position) > 30.0, "%s is deep in the building (%.0f m from the truck)" % [point.name, target.distance_to(truck.global_position)])

	step("walk the path to the extraction point, through the doors")
	var first := points[0] as Node3D
	var walked := await _walk_path(_path_to(first.global_position))
	check(walked and p.global_position.distance_to(first.global_position) < 2.0,
		"player walked to %s, now %.1f m from it" % [first.name, p.global_position.distance_to(first.global_position)])

	step("walk up the grand stairs to the guest corridor and back down")
	var upstairs := lvl.get_node(^"MonsterSpots/MonsterUpperCorridorEnd") as Node3D
	await _walk_path(_path_from_player(upstairs.global_position))
	check(absf(p.global_position.y - 4.0) < 0.2 and p.global_position.distance_to(upstairs.global_position) < 1.5,
		"player climbed to the upper floor at %s" % p.global_position)
	var lobby := Vector3(0, 0, 10)
	await _walk_path(_path_from_player(lobby))
	check(absf(p.global_position.y) < 0.2 and p.global_position.distance_to(lobby) < 1.5,
		"player came back down to the lobby at %s" % p.global_position)

	step("valuable spots")
	_check_spots()

	step("monster spots")
	var monsters := get_tree().get_nodes_in_group(&"monster_spot")
	check(monsters.size() >= 6, "%d monster spots" % monsters.size())
	for m in monsters:
		var at := (m as Node3D).global_position
		var path := _path_to(at)
		var snapped := NavigationServer3D.map_get_closest_point(map, at)
		check(snapped.distance_to(at) < 0.6 and _reaches(path, at, 0.6) and at.distance_to(truck.global_position) > 20.0,
			"monster spot %s on the navmesh (%.2f m off), %.0f m from the truck, %s" % [m.name, snapped.distance_to(at), at.distance_to(truck.global_position), _describe(path)])

	step("door: walk into it")
	# The office closet door is on no route walked above, so it is still shut.
	var closet := lvl.get_node(^"Doors/DoorOfficeCloset/Panel") as DoorPanel
	p.global_position = Vector3(8, 0.05, -8.3)
	p.velocity = Vector3.ZERO
	await frames(5)
	var before := closet.angle()
	await walk_to(Vector3(8, 0, -12.6), 0.4, 6.0)
	check(absf(closet.angle() - before) > 30.0, "walking through swung DoorOfficeCloset %.0f° -> %.0f°" % [before, closet.angle()])

	step("door: pull it with the beam")
	var laundry := lvl.get_node(^"Doors/DoorLaundry/Panel") as DoorPanel
	p.global_position = Vector3(-4.6, 0.05, -1.8)
	p.velocity = Vector3.ZERO
	await frames(5)
	before = laundry.angle()
	var held := await grab(laundry)
	check(held, "the beam holds DoorLaundry")
	for i in 20:
		p.look(3.0, 0.0)
		await frames(3)
	await let_go()
	check(absf(laundry.angle() - before) > 15.0, "the beam swung DoorLaundry %.0f° -> %.0f°" % [before, laundry.angle()])

	step("door: a knock on a door makes noise")
	var pantry := lvl.get_node(^"Doors/DoorPantry/Panel") as DoorPanel
	var crate := lvl.get_node(^"Props/Crate") as Prop
	var heard := [0]
	var listen := func(_at: Vector3, radius: float, source: Node, why: String) -> void:
		if source == pantry:
			heard[0] += 1
			Log.info("scenario", "heard: %s, within %.0f m" % [why, radius])
	Hearing.made.connect(listen)
	# Throw a crate at the shut pantry door.
	crate.global_position = pantry.global_position + Vector3(0.2, 0.0, 2.0)
	crate.linear_velocity = Vector3(0, 0, -9.0)
	await seconds(1.5)
	Hearing.made.disconnect(listen)
	check(heard[0] > 0, "a crate thrown at DoorPantry made it knock %d time(s); it swung to %.0f°" % [heard[0], pantry.angle()])

	step("blackout on the final extraction")
	var lamps := get_tree().get_nodes_in_group(&"level_lights")
	Haul.all_extracted.emit()
	await frames(2)
	var lit := lamps.filter(func(l: Lamp) -> bool: return (l.get_node(^"Light") as OmniLight3D).light_energy > 0.0)
	var emergency := lamps.filter(func(l: Lamp) -> bool: return l.emergency)
	check(lit.size() == emergency.size() and not emergency.is_empty(), "%d of %d lamps still lit, all emergency" % [lit.size(), lamps.size()])

	step("walk back into the truck")
	p.global_position = truck.global_transform * Vector3(0, 0.05, 5.5)
	p.velocity = Vector3.ZERO
	await frames(5)
	await walk_to(truck.global_position, 0.5)
	check(truck.cabin.overlaps_body(p), "player walked back up the ramp into the truck")


func _path_to(target: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(map, start, target, true)


func _path_from_player(target: Vector3) -> PackedVector3Array:
	var from := NavigationServer3D.map_get_closest_point(map, player().global_position)
	return NavigationServer3D.map_get_path(map, from, target, true)


func _reaches(path: PackedVector3Array, target: Vector3, tolerance: float) -> bool:
	return path.size() > 1 and path[path.size() - 1].distance_to(target) <= tolerance


func _describe(path: PackedVector3Array) -> String:
	if path.is_empty():
		return "no path"
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	return "path %.0f m, %d points, ends at %s" % [length, path.size(), path[path.size() - 1]]


func _walk_path(path: PackedVector3Array) -> bool:
	if path.is_empty():
		return false
	for i in range(1, path.size()):
		if not await walk_to(path[i], 0.35, 20.0):
			return false
	return true


func _check_spots() -> void:
	var space := player().get_world_3d().direct_space_state
	var counts := {}
	var probe := SphereShape3D.new()
	probe.radius = 0.08
	for node in get_tree().get_nodes_in_group(&"valuable_spot"):
		var spot := node as ValuableSpot
		var at := spot.global_position
		counts[spot.size] = counts.get(spot.size, 0) + 1
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = probe
		q.transform = Transform3D(Basis(), at + Vector3(0, 0.12, 0))
		q.collision_mask = Layers.WORLD
		var inside := space.intersect_shape(q, 1)
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.05, 0), at - Vector3(0, 3, 0), Layers.WORLD)
		var hit := space.intersect_ray(ray)
		var resting: bool = not hit.is_empty() and (hit.normal as Vector3).y > 0.7 and at.y - (hit.position as Vector3).y < 0.15
		# The path from the truck ends at the reachable point nearest the spot (tabletops and beds
		# bake as small unreachable islands, so the plain closest point is not enough).
		var path := _path_to(at)
		var walk := path[path.size() - 1] if not path.is_empty() else Vector3.INF
		var flat := Vector2(walk.x - at.x, walk.z - at.z).length()
		var reach := flat < SPOT_REACH and absf(walk.y - at.y) < 2.0
		var ok := inside.is_empty() and resting and reach
		if ok:
			Log.info("scenario", "spot %s ok: on %s, %.1f m from the walkable floor" % [spot.name, (hit.collider as Node).name, flat])
		else:
			check(false, "spot %s at %s: inside geometry %s, resting %s, reachable %s (%.1f m off)" % [
				spot.name, at, (inside[0].collider as Node).name if inside.size() > 0 else "no", resting, reach, flat])
	for size: Valuable.Size in MIN_SPOTS:
		var n: int = counts.get(size, 0)
		check(n >= MIN_SPOTS[size], "%d %s spots (need %d)" % [n, Valuable.Size.keys()[size], MIN_SPOTS[size]])
