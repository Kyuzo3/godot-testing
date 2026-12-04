## The Fabricator online. The client plays the Fabricator, the host the Ranger.
## The host spawns a dummy; the client places a dome, a sentry and a mine by it and fires a full
## grenade charge at it. Checks:
## - the host sees the client's sentry and dome (and copies of its mine and grenades)
## - every client hit on the dummy is applied once on the host: the client reports what it sent,
##   the host compares with what it applied and with the dummy's health drop
## - a host monster's fireball aimed at the client's hero through the dome is destroyed on the client
## The same script runs on both sides; Net.is_host() says which.
##   powershell -File .claude/scripts/play-net.ps1 -Scenario res://tools/scenarios/engineer_net_check.gd -Seconds 120 -Port 24700
extends Scenario

const DUMMY_NAME := "EngNetDummy"
## Extra health so the client's whole volley never kills the dummy (a death would cap the damage).
const DUMMY_EXTRA_HEALTH := 9800.0
const FIREBALL_SCENE := preload("res://enemies/scalefang/fireball.tscn")
const FIREBALL_SOURCE := &"net_fireball"
## The item the client carries before it builds its sentry.
const ITEM: ItemDef = preload("res://items/data/taut_bowstring.tres")

## Host: hits applied to the dummy, by source: [count, total amount].
var _applied: Dictionary = {}
## Client: hits it sent at the dummy, by source: [count, total amount].
var _sent: Dictionary = {}
## Host: the client's report, once it arrives.
var _report: Dictionary = {}
var _got_report: bool = false
## Host: copies of the client's grenades and mines seen here.
var _grenade_copies: int = 0
var _mine_copies: int = 0
var _dummy: Actor


func run() -> void:
	var side := "host" if Net.is_host() else "client"
	step("%s: wait for the run" % side)
	var started := await wait_until(func() -> bool: return main() != null and Run.heroes.size() >= 2, 30.0)
	check(started, "%s is in the run with %d heroes" % [side, Run.heroes.size()])
	if not started:
		return
	var mine := hero()
	var other: Hero = null
	for h in Run.heroes:
		if h != mine:
			other = h as Hero
	check(other != null, "%s sees the other hero" % side)
	if other == null:
		return
	await seconds(1.0)
	if Net.is_host():
		await _host(mine, other)
	else:
		await _client(mine)


# --- Host ---------------------------------------------------------------------------------------

func _host(mine: Hero, other: Hero) -> void:
	check(other.display_name == "Fabricator", "the client plays the Fabricator (%s)" % other.display_name)
	var director := main().get_node_or_null(^"Director") as Director
	if director != null:
		director.enabled = false
	_clear_monsters(mine)
	main().child_entered_tree.connect(_on_main_child)
	Combat.hit_landed.connect(_on_host_hit)

	step("host: a dummy by the client")
	var at := Transform3D(Basis(), other.global_position + Vector3(0, 0.5, -8))
	_dummy = Net.spawn(DUMMY_SCENE.resource_path, main(), DUMMY_NAME, at, 1, {}) as Actor
	check(_dummy != null, "host spawned %s on both machines" % DUMMY_NAME)
	if _dummy == null:
		return
	_dummy.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, DUMMY_EXTRA_HEALTH)
	_dummy.health = _dummy.max_health()
	var full := _dummy.health

	step("host: the client's dome and sentry show here")
	var peer := other.get_multiplayer_authority()
	var dome_seen := await wait_until(func() -> bool: return _owned(EngiDome, peer) != null, 20.0)
	check(dome_seen, "the host sees the client's dome")
	var sentry_seen := await wait_until(func() -> bool: return _owned(EngiSentry, peer) != null, 20.0)
	check(sentry_seen, "the host sees the client's sentry")
	if sentry_seen:
		var sentry := _owned(EngiSentry, peer) as EngiSentry
		await seconds(0.5)
		check(sentry.builder == other and not sentry.is_owner_machine(), "the sentry is the client's (builder %s, peer %d)" % [
			sentry.builder.display_name if sentry.builder != null else "none", sentry.get_multiplayer_authority()])
		await wait_until(func() -> bool: return sentry.inventory.count_of(ITEM.id) > 0, 3.0)
		await seconds(1.0)
		# 0: the owner's mirror never came; 2: this copy also copied the builder's items itself.
		check(sentry.inventory.count_of(ITEM.id) == 1, "the sentry here holds exactly 1 %s (got %d)" % [ITEM.display_name, sentry.inventory.count_of(ITEM.id)])

	if dome_seen:
		step("host: a monster's fireball at the client's hero, through the dome")
		var dome := _owned(EngiDome, peer) as EngiDome
		await seconds(1.0)
		check(dome.is_inside(other.center()), "the client's hero is inside the dome here")
		var from := other.center() + Vector3(0, 3, 20)
		var shot := FIREBALL_SCENE.instantiate() as Projectile
		get_tree().current_scene.add_child(shot)
		shot.launch(from, other.center(), DamageInfo.fixed(10.0, FIREBALL_SOURCE, _dummy))
		Log.info("scenario", "host fired a fireball from (%.1f, %.1f, %.1f) at %s" % [from.x, from.y, from.z, other.display_name])
		var stopped_here := await wait_until(func() -> bool: return dome.blocked_shots >= 1, 5.0)
		check(stopped_here, "the dome on the host also stopped the host's own fireball (%d)" % dome.blocked_shots)

	step("host: wait for the client's report")
	var reported := await wait_until(func() -> bool: return _got_report, 60.0)
	check(reported, "the client reported the hits it sent")
	await seconds(1.0)
	if reported:
		_compare(full)
	check(_grenade_copies > 0, "the host showed %d copies of the client's grenades" % _grenade_copies)
	check(_mine_copies > 0, "the host showed %d copies of the client's mines" % _mine_copies)
	var gone := await wait_until(func() -> bool: return _owned(EngiSentry, peer) == null, 5.0)
	check(gone, "the client's removed sentry is gone here too")
	var mine_left := false
	for n in main().get_children():
		if n is EngiMine and not n.is_queued_for_deletion():
			mine_left = true
	check(not mine_left, "no copy of the client's mine is left here (it popped when the owner's went off)")
	var dome_gone := await wait_until(func() -> bool: return _owned(EngiDome, peer) == null, 20.0)
	check(dome_gone, "the client's dome ended here too when its time ran out")

	step("host: wait for the client to finish")
	var left := await wait_until(func() -> bool: return Net.players.size() < 2, 30.0)
	check(left, "the client finished and left")
	Combat.hit_landed.disconnect(_on_host_hit)


func _compare(full: float) -> void:
	var sources: Array = _report.keys()
	for s in _applied.keys():
		if not sources.has(s):
			sources.append(s)
	var total_applied := 0.0
	for s in sources:
		var sent: Array = _report.get(s, [0, 0.0])
		var applied: Array = _applied.get(s, [0, 0.0])
		total_applied += float(applied[1])
		check(int(sent[0]) == int(applied[0]) and absf(float(sent[1]) - float(applied[1])) < 0.05,
			"%s: client sent %d hits (%.1f), host applied %d (%.1f)" % [s, int(sent[0]), float(sent[1]), int(applied[0]), float(applied[1])])
	for needed: StringName in [&"ricochet_grenades", &"tripwire_mines", &"bolt_sentry"]:
		check(int((_applied.get(needed, [0, 0.0]) as Array)[0]) > 0, "the host applied %s hits" % needed)
	var drop := full - _dummy.health
	check(absf(drop - total_applied) < 0.05, "the dummy dropped %.1f = the %.1f the client's hits applied, once" % [drop, total_applied])


func _on_host_hit(info: DamageInfo, victim: Actor, _dealt: float) -> void:
	if victim != _dummy or info.attacker == null or info.attacker.get_multiplayer_authority() == 1:
		return
	var entry: Array = _applied.get_or_add(info.source, [0, 0.0])
	entry[0] += 1
	entry[1] += info.amount


func _on_main_child(node: Node) -> void:
	# Copies are set up right after they enter: look a frame later.
	_count_copy.call_deferred(node)


func _count_copy(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is EngiGrenade and (node as EngiGrenade).is_copy:
		_grenade_copies += 1
	elif node is EngiMine and (node as EngiMine).is_copy:
		_mine_copies += 1


@rpc("any_peer", "reliable")
func _client_report(summary: Dictionary) -> void:
	Log.info("scenario", "host got the client's report: %s" % summary)
	_report = summary
	_got_report = true


# --- Client -------------------------------------------------------------------------------------

func _client(mine: Hero) -> void:
	check(mine.display_name == "Fabricator", "the client plays the Fabricator")
	step("client: wait for the host's dummy")
	var got := await wait_until(func() -> bool: return main().get_node_or_null(NodePath(DUMMY_NAME)) != null, 30.0)
	check(got, "the host's dummy appeared here")
	if not got:
		return
	_dummy = main().get_node(NodePath(DUMMY_NAME)) as Actor
	_dummy.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, DUMMY_EXTRA_HEALTH)
	mine.stats.set_modifier(&"scenario", Stats.CRIT_CHANCE, -100.0)
	Combat.hit_landed.connect(_on_client_hit)
	await seconds(1.0)

	step("client: dome over me")
	var dome_skill: EngiDomeSkill = mine.skills[&"utility"]
	mine.look_toward(mine.global_position + Vector3(0, 0, -3))
	await frames(2)
	await _tap(&"utility")
	await frames(2)
	check(dome_skill.domes.size() == 1, "one dome placed")
	var dome: EngiDome = dome_skill.domes[0] if not dome_skill.domes.is_empty() else null

	step("client: carry an item, then a sentry by the dummy")
	(mine.get_node(^"Inventory") as Inventory).add_item(ITEM, 1)
	var sentry_skill: EngiSentrySkill = mine.skills[&"special"]
	mine.look_toward(_dummy.global_position + Vector3(3, 0, 0))
	await frames(2)
	await _tap(&"special")
	await frames(2)
	check(sentry_skill.active().size() == 1, "one sentry placed")

	if dome != null:
		step("client: the host's fireball is stopped by the dome")
		var stopped := await wait_until(func() -> bool: return dome.blocked_shots >= 1, 15.0)
		await seconds(0.5)
		check(stopped, "the dome destroyed the host's fireball here (%d stopped)" % dome.blocked_shots)
		check(not _hero_hit_by(FIREBALL_SOURCE), "the fireball never hit the client's hero")

	step("client: a mine by the dummy")
	var mine_skill: EngiMines = mine.skills[&"secondary"]
	mine.look_toward(_dummy.global_position)
	await frames(2)
	await _tap(&"secondary")
	var mined := await wait_until(func() -> bool: return _sent.has(&"tripwire_mines"), 8.0)
	check(mined, "the mine went off on the dummy")

	step("client: a full grenade charge at the dummy")
	var grenades: EngiGrenades = mine.skills[&"primary"]
	var g := grenades.def as EngiGrenadeDef
	mine.look_toward(_dummy.center())
	await frames(2)
	Input.action_press(&"primary")
	await seconds(g.charge_time + 0.2)
	Input.action_release(&"primary")
	await seconds(2.0)
	check(_sent.has(&"ricochet_grenades"), "grenades hit the dummy (%d)" % (int((_sent.get(&"ricochet_grenades", [0, 0.0]) as Array)[0])))

	step("client: remove the sentry and report")
	sentry_skill.clear_all("scenario done")
	mine_skill.clear_all("scenario done")
	await seconds(0.5)
	Combat.hit_landed.disconnect(_on_client_hit)
	check(_sent.has(&"bolt_sentry"), "the sentry hit the dummy (%d)" % (int((_sent.get(&"bolt_sentry", [0, 0.0]) as Array)[0])))
	Log.info("scenario", "client sent these hits on the dummy: %s" % _sent)
	_client_report.rpc_id(1, _sent)

	step("client: let the dome run out")
	var dome_def := dome_skill.def as EngiDomeDef
	var ended := await wait_until(func() -> bool: return dome_skill.domes.filter(func(d: Variant) -> bool: return is_instance_valid(d)).is_empty(), dome_def.duration + 3.0)
	check(ended, "the dome ended here after %.0f s" % dome_def.duration)
	await seconds(2.0)
	Net.leave("scenario done")


var _hero_hits: Array[StringName] = []


func _on_client_hit(info: DamageInfo, victim: Actor, _dealt: float) -> void:
	if victim == hero():
		_hero_hits.append(info.source)
		return
	if victim != _dummy or info.attacker == null or not info.attacker.is_multiplayer_authority():
		return
	var entry: Array = _sent.get_or_add(info.source, [0, 0.0])
	entry[0] += 1
	entry[1] += info.amount


func _hero_hit_by(source: StringName) -> bool:
	return _hero_hits.has(source)


# --- Helpers ------------------------------------------------------------------------------------

## The first node of `type` under main owned by `peer`, or null.
func _owned(type: Variant, peer: int) -> Node:
	for n in main().get_children():
		if is_instance_of(n, type) and n.get_multiplayer_authority() == peer and not n.is_queued_for_deletion():
			return n
	return null


func _clear_monsters(by: Actor) -> void:
	var count := 0
	for m in get_tree().get_nodes_in_group(&"monsters"):
		var a := m as Actor
		if a != null and a.alive:
			Combat.deal(DamageInfo.fixed(10000000.0, &"net_test", by), a)
			count += 1
	Log.info("scenario", "cleared %d monsters" % count)


## Presses an action for two physics frames, so the hero's input check sees it once.
func _tap(action: StringName) -> void:
	await frames(1)
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)
