## The monsters on the arena: the director places a Grinner at level start; a noise draws it to
## investigate; it sees the player, chases and bites; the player hides crouched far away and it loses
## track. Thrown vases stun and kill a Retcher, which drops an orb, and the director respawns it.
## Last, a Nibbler pack chips loot and a Warden shoots at a noise.
##   powershell -File .claude/scripts/play.ps1 -Scene res://monsters/test_main.tscn -Scenario res://tools/scenarios/monsters_check.gd -Seconds 120
extends Scenario

const RETCHER := preload("res://monsters/retcher.tscn")
const NIBBLER := preload("res://monsters/nibbler.tscn")
const WARDEN := preload("res://monsters/warden.tscn")

## Every state change of every monster: { monster, to, reason, time }.
var changes: Array[Dictionary] = []
var orbs: Array[Valuable] = []
var _clock: float = 0.0


func _physics_process(delta: float) -> void:
	_clock += delta


func director() -> MonsterDirector:
	return main().get_node(^"Director") as MonsterDirector


func _watch(m: Monster) -> void:
	m.state_changed.connect(func(mon: Monster, _from: Monster.State, to: Monster.State, reason: String) -> void:
		changes.append({"monster": mon, "to": to, "reason": reason, "time": _clock}))
	m.orb_dropped.connect(func(_mon: Monster, orb: Valuable) -> void: orbs.append(orb))


## Whether `m` entered state `to` at or after `since`.
func entered(m: Monster, to: Monster.State, since: float) -> bool:
	for c in changes:
		if c.monster == m and c.to == to and c.time >= since:
			return true
	return false


func teleport_player(at: Vector3) -> void:
	var p := player()
	p.global_position = at
	p.velocity = Vector3.ZERO


func place(m: Monster, at: Vector3, face: Vector3) -> void:
	m.global_position = at
	m.velocity = Vector3.ZERO
	var dir := face - at
	m.rotation.y = atan2(-dir.x, -dir.z)


## Throws `item` hard at the middle of `m`'s body from `from_offset` away.
func throw_at(item: Valuable, m: Monster, from_offset: Vector3, speed: float) -> void:
	var centre := (m.get_node(^"BodyShape") as Node3D).global_position
	# Start a little high: it drops about that much on the way in.
	item.global_position = centre + from_offset + Vector3.UP * 0.15
	item.angular_velocity = Vector3.ZERO
	item.last_release_time = Grabbable.now()  # counts as thrown
	item.linear_velocity = -from_offset.normalized() * speed
	item.sleeping = false
	Log.info("scenario", "throws %s at %s from %.1f m at %.0f m/s" % [item.display_name, m.name, from_offset.length(), speed])


func run() -> void:
	var dir := director()
	var p := player()
	check(dir != null and dir.enabled, "the test scene has an enabled Director")
	dir.monster_spawned.connect(_watch)
	for m in dir.monsters():
		_watch(m)

	step("the director places the level's monster")
	check(await wait_until(func() -> bool: return not dir.monsters().is_empty(), 5.0), "a monster was spawned after the start delay")
	var g := dir.monsters()[0]
	check(g.name.begins_with("Grinner") and g.global_position.distance_to(p.global_position) > 15.0,
		"it is the Grinner, %.1f m from the player" % g.global_position.distance_to(p.global_position))

	step("a noise brings it to investigate")
	Input.action_press(&"crouch")
	await frames(3)
	place(g, Vector3(-6, 0, -9), Vector3(-6, 0, -20))
	await frames(2)
	var t := _clock
	Hearing.make(Vector3(6, 0, -9), 4.0, null, "far scrape")
	await seconds(0.3)
	check(not entered(g, Monster.State.INVESTIGATE, t), "a noise 12 m away with a 4 m radius is not heard")
	var noise := Vector3(1, 0, -10)
	t = _clock
	Hearing.make(noise, 10.0, null, "test clatter")
	await seconds(0.2)
	check(entered(g, Monster.State.INVESTIGATE, t), "a noise 7 m away with a 10 m radius is heard: investigate")
	check(await wait_until(func() -> bool: return g.state == Monster.State.INVESTIGATE and g.arrived(), 8.0),
		"the Grinner walked to the noise and listens there (%.1f m from it)" % Vector2(g.global_position.x - noise.x, g.global_position.z - noise.z).length())

	step("it sees the player, chases and bites")
	# The player stands up 10 m in front of where the Grinner listens.
	var ahead := -g.global_basis.z
	ahead.y = 0.0
	var spot := g.global_position + ahead.normalized() * 10.0
	spot = Vector3(clampf(spot.x, -13.0, 13.0), 0.1, clampf(spot.z, -13.0, 13.0))
	Input.action_release(&"crouch")
	teleport_player(spot)
	await frames(3)
	var blocker := g.sight_blocker(p)
	Log.info("scenario", "player at (%.1f, %.1f); Grinner (%s) sight of them: %s" % [spot.x, spot.z, g.state_name(), "clear" if blocker.is_empty() else blocker])
	t = _clock
	var hp := p.health.current
	check(await wait_until(func() -> bool: return entered(g, Monster.State.CHASE, t), 3.0), "it spotted the standing player 10 m away: chase")
	check(await wait_until(func() -> bool: return p.health.current < hp, 6.0), "it reached and hurt the player: %.0f -> %.0f" % [hp, p.health.current])
	check(entered(g, Monster.State.ATTACK, t), "the hurt came from its attack state")

	step("crouching far out of sight loses it")
	Input.action_press(&"crouch")
	teleport_player(Vector3(-12, 0.1, -12))
	p.health.heal(100.0)
	t = _clock
	var hp_hidden := p.health.current
	check(await wait_until(func() -> bool: return entered(g, Monster.State.SEARCH, t), 8.0), "it lost track and searches")
	await seconds(3.0)
	check(p.health.current >= hp_hidden and g.state != Monster.State.CHASE, "the hidden player is left alone (%s)" % g.state_name())
	# The sight rule itself: the same spot is seen standing but not crouched.
	place(g, Vector3(-12, 0, 0), Vector3(-12, 0, -12))
	await frames(2)
	var crouched_seen := g.can_see(p)
	Input.action_release(&"crouch")
	await frames(3)
	var standing_seen := g.can_see(p)
	Input.action_press(&"crouch")
	await frames(3)
	check(standing_seen and not crouched_seen, "at 12 m a standing player is seen (%s), a crouched one is not (%s)" % [standing_seen, crouched_seen])
	g.sleep(1000.0, 0.0, "scenario: sent to sleep in a corner")
	place(g, Vector3(12, 0, 12), Vector3(12, 0, 0))

	step("thrown vases stun and kill a Retcher, which drops an orb")
	var r := dir.spawn_monster(RETCHER, Vector3(-6, 0, 0), 0.0, "scenario")
	r.sleep(1000.0, 0.0, "scenario: holds still to be hit")
	await frames(5)
	var vases: Array[Valuable] = [level().get_node(^"VaseA") as Valuable, level().get_node(^"VaseB") as Valuable]
	t = _clock
	var r_hp := r.health.current
	throw_at(vases[0], r, Vector3(0, 0, 2.5), 12.0)
	await seconds(0.5)
	check(r.health.current < r_hp, "the first throw hurt it: %.0f -> %.0f" % [r_hp, r.health.current])
	check(entered(r, Monster.State.STUNNED, t), "the hit stunned it")
	var throws := 1
	while is_instance_valid(r) and r.is_alive() and throws < 6:
		var v: Valuable = vases[throws % 2]
		if not is_instance_valid(v):
			v = vases[(throws + 1) % 2]
		if not is_instance_valid(v):
			break
		throw_at(v, r, Vector3(0, 0, 2.5), 12.0)
		throws += 1
		await seconds(0.5)
	check(not is_instance_valid(r) or not r.is_alive(), "the Retcher died after %d throws" % throws)
	check(orbs.size() == 1 and is_instance_valid(orbs[0]) and orbs[0] is MonsterOrb, "it dropped an orb")
	if orbs.size() == 1 and is_instance_valid(orbs[0]):
		var orb := orbs[0]
		check(orb.value() >= 2000 and orb.value() <= 3000 and Haul.valuables.has(orb), "the orb is a %d valuable registered with Haul" % orb.value())

	step("the director respawns it")
	check(dir.pending_respawns().size() == 1, "one respawn is waiting (%.0f s)" % (dir.pending_respawns()[0].left if not dir.pending_respawns().is_empty() else -1.0))
	var respawned := await wait_until(func() -> bool:
		for m in dir.monsters():
			if m.name.begins_with("Retcher") and m.is_alive():
				return true
		return false, 10.0)
	check(respawned, "a new Retcher is back in the level")

	step("a Nibbler pack chips loot")
	var damaged := [0]
	var on_damage := func(_v: Valuable, _lost: int, reason: String) -> void:
		damaged[0] += 1
	Haul.valuable_damaged.connect(on_damage)
	var pack := dir.spawn_group(NIBBLER, Vector3(3, 0, -10), 0.0, "scenario")
	check(pack.size() == 4, "a pack of %d Nibblers spawned" % pack.size())
	await seconds(6.0)
	Haul.valuable_damaged.disconnect(on_damage)
	check(damaged[0] > 0, "the pack knocked value off loot %d times" % damaged[0])
	var alive := pack.filter(func(m: Monster) -> bool: return is_instance_valid(m) and m.is_alive()).size()
	check(alive == 4, "chipping loot did not hurt the pack (%d/4 alive)" % alive)

	step("a Nibbler that spots the player alerts its pack")
	var lead: Monster = pack[0]
	var ahead_n := -lead.global_basis.z
	ahead_n.y = 0.0
	var near_spot := lead.global_position + ahead_n.normalized() * 4.0
	Input.action_release(&"crouch")
	teleport_player(Vector3(clampf(near_spot.x, -13.0, 13.0), 0.1, clampf(near_spot.z, -13.0, 13.0)))
	t = _clock
	var spotted := func(c: Dictionary) -> bool: return c.time >= t and c.to == Monster.State.CHASE and not (c.reason as String).begins_with("alerted by")
	var alerted := func(c: Dictionary) -> bool: return c.time >= t and (c.reason as String).begins_with("alerted by")
	check(await wait_until(func() -> bool: return not changes.filter(spotted).is_empty(), 4.0), "a Nibbler spotted the player")
	await seconds(0.2)
	check(changes.filter(alerted).size() >= 1, "%d pack mates within reach were alerted and chase too" % changes.filter(alerted).size())
	for m in pack:
		if is_instance_valid(m) and m.is_alive():
			dir.despawn(m, "scenario: clears the pack")
	await frames(2)
	check(dir.monsters().all(func(m: Monster) -> bool: return not m.name.begins_with("Nibbler")) and dir.pending_respawns().size() >= 4,
		"the pack is despawned and queued to come back (%d respawns waiting)" % dir.pending_respawns().size())
	Input.action_press(&"crouch")
	teleport_player(Vector3(-12, 0.1, 12))
	p.health.heal(100.0)
	await seconds(1.0)

	step("a Retcher latches on, retches and knocks the held item out")
	var r2: Monster = null
	for m in dir.monsters():
		if m.name.begins_with("Retcher") and m.is_alive():
			r2 = m
	var held: Valuable = vases[0] if is_instance_valid(vases[0]) else vases[1]
	var spare: Valuable = vases[1] if held == vases[0] else vases[0]
	Input.action_release(&"crouch")
	teleport_player(Vector3(-10, 0.1, 8))
	held.global_position = Vector3(-10, 0.4, 6.6)
	held.linear_velocity = Vector3.ZERO
	await seconds(0.6)
	check(await grab(held), "the player holds %s" % held.display_name)
	# Within its 2 m notice radius, beside the player, so facing does not matter.
	place(r2, Vector3(-8.3, 0, 8), p.global_position)
	t = _clock
	var hp_before := p.health.current
	# The grab button stays pressed in a scenario, so the beam grabs again at once: watch the release.
	var dropped := [false]
	held.released.connect(func(_by: Node) -> void: dropped[0] = true, CONNECT_ONE_SHOT)
	check(await wait_until(func() -> bool: return entered(r2, Monster.State.ATTACK, t), 5.0), "the Retcher reached the player and latched on")
	check(await wait_until(func() -> bool: return p.health.current < hp_before, 8.0), "it retched on the player: %.0f -> %.0f" % [hp_before, p.health.current])
	check(dropped[0], "the retch knocked the vase out of the beam")
	await let_go()
	if is_instance_valid(spare):
		var away := (r2.get_node(^"BodyShape") as Node3D).global_position - p.eye_position()
		away.y = 0.0
		t = _clock
		throw_at(spare, r2, away.normalized() * 2.5, 12.0)
		await seconds(0.5)
		check(entered(r2, Monster.State.STUNNED, t), "a vase hit knocked it off the face")
		check(r2.is_alive() and absf(r2.global_position.y) < 0.2, "one throw counted once (%.0f HP left) and it dropped back to its float height (y %.2f)" % [r2.health.current, r2.global_position.y])
	Input.action_press(&"crouch")
	teleport_player(Vector3(-12, 0.1, 12))
	p.health.heal(100.0)

	step("a Warden shoots at a noise it hears in a clear line")
	var dummy := level().get_node(^"TargetDummy") as Node3D
	var dummy_hp := Health.of(dummy).current
	var w := dir.spawn_monster(WARDEN, dummy.global_position + Vector3(0, 0, 7), 0.0, "scenario")
	await frames(5)
	# Other noises (loot still rolling) may keep it busy aiming: knock again once it is free.
	var aimed := false
	for attempt in 3:
		await wait_until(func() -> bool: return w.state != Monster.State.ATTACK, 4.0)
		t = _clock
		Hearing.make(dummy.global_position, 3.0, dummy, "test knock")
		await seconds(0.1)
		if entered(w, Monster.State.ATTACK, t) and (w.get(&"_aim_point") as Vector3).distance_to(dummy.global_position) < 1.5:
			aimed = true
			break
	check(aimed, "the Warden heard a 3 m knock %.1f m away (5x hearing) and aims at it" % w.global_position.distance_to(dummy.global_position))
	check(await wait_until(func() -> bool: return Health.of(dummy).current < dummy_hp, 3.0), "its shot hit the dummy: %.0f -> %.0f" % [dummy_hp, Health.of(dummy).current])
	Input.action_release(&"crouch")
