class_name Targeting
## Finding who to hit. Used by the hero's auto-aim, enemy AI and bouncing attacks.


## The living enemy of `seeker` closest to the aim line within `max_range` meters and
## `max_angle` degrees of `direction`, with a clear line of sight from `origin`. Null if none.
static func best_in_cone(seeker: Actor, origin: Vector3, direction: Vector3, max_range: float, max_angle: float) -> Actor:
	var best: Actor = null
	var best_angle := max_angle
	for node in seeker.get_tree().get_nodes_in_group(&"actors"):
		var other := node as Actor
		if other == null or not other.alive or not seeker.is_enemy_of(other):
			continue
		var to := other.center() - origin
		var distance := to.length()
		if distance > max_range or distance < 0.01:
			continue
		var angle := rad_to_deg(direction.angle_to(to))
		if angle > best_angle:
			continue
		if not has_line_of_sight(seeker, origin, other.center()):
			continue
		best = other
		best_angle = angle
	return best


## Living enemies of `seeker` within `radius` of `point`, nearest first, skipping `exclude`.
static func enemies_near(seeker: Actor, point: Vector3, radius: float, exclude: Array = []) -> Array[Actor]:
	var found: Array[Actor] = []
	for node in seeker.get_tree().get_nodes_in_group(&"actors"):
		var other := node as Actor
		if other == null or not other.alive or not seeker.is_enemy_of(other) or exclude.has(other):
			continue
		if other.center().distance_to(point) <= radius:
			found.append(other)
	found.sort_custom(func(a: Actor, b: Actor) -> bool: return a.center().distance_squared_to(point) < b.center().distance_squared_to(point))
	return found


## True when no world geometry blocks the line.
static func has_line_of_sight(from_node: Node3D, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, Layers.WORLD)
	return from_node.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Where a ray hits the world or an enemy of `seeker`, or the far end if it hits nothing.
static func aim_point(seeker: Actor, from: Vector3, direction: Vector3, max_range: float) -> Vector3:
	var mask := Layers.WORLD | (Layers.MONSTER if seeker.team == Actor.Team.HERO else Layers.HERO)
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * max_range, mask, [seeker.get_rid()])
	var hit := seeker.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else from + direction * max_range
