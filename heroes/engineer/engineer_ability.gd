class_name EngineerAbility
extends Ability
## Base of the Fabricator's four skills. Every runtime object a skill makes (grenade, mine, dome,
## sentry) is created through _spawn_object: the one place networking hooks into spawns.
## Each object keeps its own behaviour in its scene script and is configured by one setup() call.

## How far a ground probe looks down from a point, in meters.
const GROUND_PROBE_DEPTH := 200.0


## Creates `scene` at `xform` next to the user (in the stage) and returns it, or null if it can't.
func _spawn_object(scene: PackedScene, xform: Transform3D) -> Node3D:
	if scene == null:
		push_error("[engineer] %s has no scene to spawn" % def.display_name)
		return null
	var node := scene.instantiate() as Node3D
	if node == null:
		push_error("[engineer] %s scene %s has no Node3D root" % [def.display_name, scene.resource_path])
		return null
	var parent := user.get_parent() if user != null and user.get_parent() != null else get_tree().current_scene
	parent.add_child(node, true)
	node.global_transform = xform
	Log.info("engineer", "%s spawned %s at (%.1f, %.1f, %.1f)" % [def.display_name, node.name, xform.origin.x, xform.origin.y, xform.origin.z])
	return node


## Ground point under the crosshair, at most `max_range` meters (flat distance) from the user.
## Past that range it is the ground below the farthest point toward the crosshair; with no ground
## found at all, the user's feet. Returns { point, normal, why }.
func _ground_target(max_range: float) -> Dictionary:
	var hero := user as Hero
	var space := user.get_world_3d().direct_space_state
	var feet := user.global_position
	var aim := feet + Vector3.FORWARD * max_range
	if hero != null:
		var from := hero.camera.global_position
		var far := from + hero.aim_direction() * 1000.0
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, far, Layers.WORLD, [user.get_rid()]))
		aim = hit.position if not hit.is_empty() else far
	var flat := Vector3(aim.x - feet.x, 0.0, aim.z - feet.z)
	var why := "under the crosshair"
	if flat.length() > max_range:
		flat = flat.normalized() * max_range
		why = "crosshair past %.0f m, clamped" % max_range
	var probe := Vector3(feet.x + flat.x, maxf(minf(aim.y, feet.y + 50.0), feet.y) + 5.0, feet.z + flat.z)
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(probe, probe + Vector3.DOWN * GROUND_PROBE_DEPTH, Layers.WORLD, [user.get_rid()]))
	if down.is_empty():
		return { "point": feet, "normal": Vector3.UP, "why": "no ground found, at the user's feet" }
	return { "point": down.position, "normal": (down.normal as Vector3).normalized(), "why": why }


## A transform at `point`, upright, facing the user's flat look direction.
func _upright_at(point: Vector3) -> Transform3D:
	var hero := user as Hero
	var facing := hero.aim_direction() if hero != null else -user.global_basis.z
	facing.y = 0.0
	if facing.length() < 0.01:
		facing = Vector3.FORWARD
	return Transform3D(Basis.looking_at(facing.normalized(), Vector3.UP), point)


## Frees the oldest objects in `list` until at most `keep` are left. Each must have retire(reason).
func _trim(list: Array, keep: int, what: String) -> void:
	while list.size() > keep:
		var oldest: Node = list.pop_front()
		if is_instance_valid(oldest):
			Log.info("engineer", "%s: %s limit %d reached, removing the oldest" % [def.display_name, what, keep])
			oldest.call(&"retire", "replaced by a newer %s" % what)


## Drops freed entries from `list`.
func _prune(list: Array) -> void:
	for i in range(list.size() - 1, -1, -1):
		if not is_instance_valid(list[i]) or (list[i] as Node).is_queued_for_deletion():
			list.remove_at(i)
