## Two machines, one run: the host and a client each see both heroes, the client's movement reaches the host,
## a client hit on a host-owned target is applied on the host (trusted, not re-checked), the host's kill
## reaches the client, a host-run monster hurts the client's hero on the client, the client buys a chest and
## gets its item (seen on the host too), the client starts the teleporter, the host's boss shows on the client,
## one hero dying does not end the run, and leaving through the teleporter wins it on both machines.
## The same script runs on both sides; Net.is_host() says which.
##   powershell -File .claude/scripts/play-net.ps1 -Scenario res://tools/scenarios/net_chain.gd -Seconds 150 -Port 24690
extends Scenario

const DUMMY_NAME := "NetDummy"


func run() -> void:
	var side := "host" if Net.is_host() else "client"
	step("%s: wait for the run" % side)
	var started := await wait_until(func() -> bool: return main() != null and Run.heroes.size() >= 2, 30.0)
	check(started, "%s is in the run with %d heroes" % [side, Run.heroes.size()])
	if not started:
		return
	check(Net.online(), "%s is online as peer %d" % [side, Net.my_id()])
	var mine := hero()
	var other: Hero = null
	for h in Run.heroes:
		if h != mine:
			other = h as Hero
	check(mine != null and mine.is_local(), "%s controls %s" % [side, mine.name if mine != null else "nothing"])
	check(other != null and not other.is_local(), "%s sees the other player's %s (%s) as a copy" % [side, other.name if other != null else "nothing", other.display_name if other != null else "?"])
	await seconds(1.0)
	if Net.is_host():
		await _host(mine, other)
	else:
		await _client(mine, other)


# --- Host ---------------------------------------------------------------------------------------

func _host(mine: Hero, other: Hero) -> void:
	step("host: the client walks")
	var start := other.global_position
	var moved := await wait_until(func() -> bool: return other.global_position.distance_to(start) > 2.0, 10.0)
	check(moved, "the client's hero moved %.1f m on the host" % other.global_position.distance_to(start))

	step("host: a dummy for the client to hit")
	var at := Transform3D(Basis(), mine.global_position + Vector3(0, 0.5, -6))
	var dummy := Net.spawn(DUMMY_SCENE.resource_path, main(), DUMMY_NAME, at, 1, {}) as Actor
	check(dummy != null, "host spawned %s on both machines" % DUMMY_NAME)
	var full := dummy.max_health()
	var ref: WeakRef = weakref(dummy)
	var hit := await wait_until(func() -> bool: return ref.get_ref() == null or (ref.get_ref() as Actor).health < full, 15.0)
	check(hit, "the client's hit was applied on the host (%s)" % ("%.0f/%.0f" % [dummy.health, full] if ref.get_ref() != null else "already dead"))
	var dead := await wait_until(func() -> bool: return ref.get_ref() == null or not (ref.get_ref() as Actor).alive, 15.0)
	check(dead, "the client's second hit killed the dummy on the host")

	step("host: a monster next to the client")
	var director := main().get_node_or_null(^"Director") as Director
	check(director != null, "the host runs the director")
	if director != null:
		director.enabled = false
		var card := director.tuning.cards[0]
		var point := other.global_position + Vector3(2.5, 0, 0)
		var m := director.spawn(card, point, 1.0, "scenario", "next to the client", true)
		check(m != null, "spawned %s by the client" % (m.display_name if m != null else "nothing"))

		var hurt := await wait_until(func() -> bool: return other.health < other.max_health(), 30.0)
		check(hurt, "the host sees the client's hero hurt (%.0f/%.0f)" % [other.health, other.max_health()])
		_clear_monsters()

	step("host: the client's chest item")
	var inventory := other.get_node(^"Inventory") as Inventory
	var item := await wait_until(func() -> bool: return inventory.total_items() > 0, 30.0)
	check(item, "the client's new item shows on the host's copy (%d items)" % inventory.total_items())

	step("host: the client starts the teleporter")
	var tp := main().stage.teleporter
	var charging := await wait_until(func() -> bool: return tp.state == Teleporter.State.CHARGING, 30.0)
	check(charging, "the client's use started the event on the host")
	mine.global_position = tp.global_position + Vector3(2.0, 0.5, 0.0)
	tp.charge = 0.98
	var charged := await wait_until(func() -> bool: return tp.state == Teleporter.State.CHARGED, 15.0)
	check(charged, "charged")
	var boss_up := await wait_until(func() -> bool: return _bosses().size() > 0, 30.0)
	check(boss_up, "the director spawned %d boss(es)" % _bosses().size())
	await seconds(1.0)
	_clear_monsters()
	var cleared := await wait_until(func() -> bool: return tp.bosses_defeated, 10.0)
	check(cleared, "the bosses are dead")

	step("host: the client's hero dies")
	var died := await wait_until(func() -> bool: return not is_instance_valid(other) or not other.alive, 30.0)
	check(died, "the client's hero died on the host")
	check(Run.running, "the run goes on with one hero alive")
	await seconds(0.5)

	step("host: leave")
	var won := [false]
	Run.run_ended.connect(func(w: bool) -> void: won[0] = w)
	tp.interact(mine)
	check(not Run.running and won[0], "leaving won the run on the host")

	step("host: wait for the client to finish")
	var left := await wait_until(func() -> bool: return Net.players.size() < 2, 60.0)
	check(left, "the client finished and left")


# --- Client -------------------------------------------------------------------------------------

func _client(mine: Hero, other: Hero) -> void:
	step("client: walk")
	mine.look_at_angles(0.0, -10.0)
	await press(&"move_forward", 1.5)
	Log.info("scenario", "client hero at %s" % mine.global_position)

	step("client: hit the host's dummy")
	var got := await wait_until(func() -> bool: return main().get_node_or_null(NodePath(DUMMY_NAME)) != null, 15.0)
	check(got, "the host's dummy appeared on the client")
	if got:
		var dummy := main().get_node(NodePath(DUMMY_NAME)) as Actor
		check(not dummy.is_multiplayer_authority(), "the dummy is the host's (authority %d)" % dummy.get_multiplayer_authority())
		await seconds(0.5)
		var dealt := Combat.deal(DamageInfo.fixed(20.0, &"net_test", mine), dummy)
		check(dealt > 0.0, "client hit the dummy for %.0f (predicted)" % dealt)
		await seconds(1.0)
		Combat.deal(DamageInfo.fixed(100000.0, &"net_test", mine), dummy)
		var ref: WeakRef = weakref(dummy)
		var gone := await wait_until(func() -> bool: return ref.get_ref() == null or not (ref.get_ref() as Actor).alive, 10.0)
		check(gone, "the host's kill reached the client")

	step("client: a host monster attacks me")
	var full := mine.max_health()
	var hurt := await wait_until(func() -> bool: return mine.health < full, 30.0)
	check(hurt, "a host monster hurt the client's hero on the client (%.0f/%.0f)" % [mine.health, full])
	var monster_copy := false
	for n in get_tree().get_nodes_in_group(&"monsters"):
		if not (n as Node).is_multiplayer_authority():
			monster_copy = true
	check(monster_copy, "the client sees the host's monsters as copies")
	var boss_seen := [false]
	var bosses_dead := [false]
	var won := [false]
	Run.boss_spawned.connect(func(_b: Actor) -> void: boss_seen[0] = true)
	Run.bosses_defeated.connect(func() -> void: bosses_dead[0] = true)
	Run.run_ended.connect(func(w: bool) -> void: won[0] = w)
	await seconds(1.0)

	step("client: buy a chest")
	Run.add_gold(5000, "scenario")
	var chest := _nearest_chest(mine.global_position)
	check(chest != null, "found a closed chest")
	if chest != null:
		# Behind the chest: the item pops out in front, so the hero is not standing where it lands.
		mine.global_position = chest.global_position + chest.global_basis.z * 1.5 + Vector3.UP * 0.5
		var price := chest.cost()
		var gold := Run.gold
		check(chest.interact(mine), "opened %s for %d" % [chest.name, price])
		check(Run.gold == gold - price, "paid once (%d -> %d)" % [gold, Run.gold])
		var spot := chest.global_position
		var landed := await wait_until(func() -> bool: return _pickup_near(spot) != null and _pickup_near(spot).landed, 10.0)
		check(landed, "the host's pickup appeared and landed")
		if landed:
			var inventory := mine.get_node(^"Inventory") as Inventory
			var before := inventory.total_items()
			mine.global_position = _pickup_near(spot).global_position
			var got_item := await wait_until(func() -> bool: return inventory.total_items() > before, 10.0)
			check(got_item, "the host granted the item to the client")

	step("client: start the teleporter")
	var tp := main().stage.teleporter
	mine.global_position = tp.global_position + Vector3(0.0, 0.5, 2.0)
	await seconds(0.3)
	check(tp.interact(mine), "used the teleporter")
	check(await wait_until(func() -> bool: return tp.state == Teleporter.State.CHARGING, 10.0), "the event started (synced from the host)")
	check(await wait_until(func() -> bool: return boss_seen[0], 40.0), "the host's boss was announced here")
	check(await wait_until(func() -> bool: return tp.state == Teleporter.State.CHARGED, 30.0), "charged (synced)")
	check(await wait_until(func() -> bool: return bosses_dead[0], 30.0), "the bosses' defeat was announced here")

	step("client: die")
	Combat.deal(DamageInfo.fixed(10000000.0, &"net_test_fall"), mine)
	check(not mine.alive, "the client's hero is dead")
	check(Run.running, "the run goes on: the host's hero is alive")
	check(await wait_until(func() -> bool: return not Run.running, 30.0), "the run ended when the host left")
	check(won[0], "it ended as a win here too")
	Net.leave("scenario done")


# --- Helpers ------------------------------------------------------------------------------------

func _clear_monsters() -> void:
	for m in get_tree().get_nodes_in_group(&"monsters"):
		var a := m as Actor
		if a != null and a.alive:
			Combat.deal(DamageInfo.fixed(10000000.0, &"net_test", hero()), a)


func _bosses() -> Array:
	return get_tree().get_nodes_in_group(&"monsters").filter(func(m: Node) -> bool: return (m as Actor).is_boss and (m as Actor).alive)


func _nearest_chest(from: Vector3) -> Chest:
	var best: Chest = null
	for n in get_tree().get_nodes_in_group(&"interactables"):
		var c := n as Chest
		if c != null and not c.opened and (best == null or c.global_position.distance_to(from) < best.global_position.distance_to(from)):
			best = c
	return best


func _pickup_near(point: Vector3) -> ItemPickup:
	for n in main().find_children("Pickup_*", "", true, false):
		var p := n as ItemPickup
		if p != null and p.global_position.distance_to(point) < 8.0:
			return p
	return null
