## Two machines, one run: the host and a client each see both heroes, the client's movement reaches the host,
## a client hit on a host-owned target is applied on the host (trusted, not re-checked), the host's kill
## reaches the client, and a host-run monster hurts the client's hero on the client.
## The same script runs on both sides; Net.is_host() says which.
##   powershell -File .claude/scripts/play-net.ps1 -Scenario res://tools/scenarios/net_chain.gd -Seconds 90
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

	step("host: wait for the client to finish")
	var left := await wait_until(func() -> bool: return Net.players.size() < 2, 40.0)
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
	Net.leave("scenario done")
