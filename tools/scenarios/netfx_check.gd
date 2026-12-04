## Two machines: what one machine's skills and monsters make shows on the other as a harmless copy.
## - The client throws the Laser Glaive and casts Arrow Rain at a dummy the host spawned: the host sees
##   the glaive and zone copies, and applies each client hit once (host applied = client sent).
## - A host-run Ashwisp and Tor Colossus attack the client's hero: the client sees the tracer, fist and
##   shard copies, every hit the host sends lands once, and the shard's bolt copies hurt only the
##   client's own hero.
## The same script runs on both sides; Net.is_host() says which. The two sides swap counts through _note().
##   powershell -File .claude/scripts/play-net.ps1 -Scenario res://tools/scenarios/netfx_check.gd -Seconds 300 -Port 24690 -ClientHero ranger
extends Scenario

const DUMMY_NAME := "NetfxDummy"
## A second dummy beside the first, so the glaive bounces and its bounce legs show too.
const DUMMY2_NAME := "NetfxDummy2"
const BLAST_SCENE := "res://items/fx/blast.tscn"
const ZAP_SCENE := "res://items/fx/zap.tscn"
const ASHWISP_CARD := "res://enemies/ashwisp/ashwisp_card.tres"
const COLOSSUS_CARD := "res://enemies/colossus/colossus_card.tres"
## Health added to heroes and the dummy so nothing dies while hits are counted.
const SCENARIO_HEALTH := 100000.0

## Copies seen on this machine, by class name.
var _copies: Dictionary = {}
## Hits seen through Combat.hit_landed here: "<victim>|<source>" -> count.
var _hits: Dictionary = {}
## Values the other side sent through _note().
var _remote: Dictionary = {}
## Host: the client's hero, watched for Blink hiding its model here.
var _watch: Hero
var _blink_seen: bool = false


func run() -> void:
	var side := "host" if Net.is_host() else "client"
	get_tree().node_added.connect(_on_node_added)
	Combat.hit_landed.connect(_on_hit)
	step("%s: wait for the run" % side)
	var started := await wait_until(func() -> bool: return main() != null and Run.heroes.size() >= 2 and Net.ready_to_play(), 30.0)
	check(started, "%s is in the run with %d heroes" % [side, Run.heroes.size()])
	if not started:
		return
	var mine := hero()
	var other: Hero = null
	for h in Run.heroes:
		if h != mine:
			other = h as Hero
	check(other != null, "%s sees the other player's hero" % side)
	if other == null:
		return
	# Nothing dies while hits are counted (health is the owner's: each side raises its own hero).
	mine.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, SCENARIO_HEALTH)
	mine.health = mine.max_health()
	if Net.is_host():
		var director := main().get_node_or_null(^"Director") as Director
		if director != null:
			director.enabled = false
			Log.info("scenario", "director off so only scenario monsters are around")
		await _host(mine, other, director)
	else:
		await _client(mine)


# --- Host ---------------------------------------------------------------------------------------

func _host(mine: Hero, other: Hero, director: Director) -> void:
	step("host: a dummy for the client's skills")
	await seconds(1.0)
	var at := Transform3D(Basis(), other.global_position + Vector3(0, 0.5, -7))
	var dummy := Net.spawn(DUMMY_SCENE.resource_path, main(), DUMMY_NAME, at, 1, {}) as Actor
	var dummy2 := Net.spawn(DUMMY_SCENE.resource_path, main(), DUMMY2_NAME, at.translated(Vector3(5, 0, 0)), 1, {}) as Actor
	check(dummy != null and dummy2 != null, "host spawned %s and %s on both machines" % [DUMMY_NAME, DUMMY2_NAME])
	if dummy == null or dummy2 == null:
		return
	for d: Actor in [dummy, dummy2]:
		d.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, SCENARIO_HEALTH)
		d.health = d.max_health()
	_watch = other
	_note.rpc("dummy_ready", 1)

	step("host: the client's glaive and arrow rain")
	var got := await wait_until(func() -> bool: return _remote.has("skills_sent"), 40.0)
	check(got, "the client finished its skills")
	await seconds(1.0)
	check(_seen(&"GlaiveProjectile") >= 2, "the client's glaive and its bounces showed here as %d leg copies" % _seen(&"GlaiveProjectile"))
	check(_blink_seen, "the client's hero vanished here while it blinked")
	check(_seen(&"Blast") >= 1 and _seen(&"Zap") >= 1, "the client's item blast and zap showed here (%d, %d)" % [_seen(&"Blast"), _seen(&"Zap")])
	check(_seen(&"ArrowRainZone") >= 1, "the client's arrow rain zone showed here as a copy")
	for source: String in ["laser_glaive", "arrow_rain"]:
		var applied := _count(DUMMY_NAME, source) + _count(DUMMY2_NAME, source)
		var sent := int(_remote.get("sent_" + source, -1))
		check(applied == sent and sent > 0, "%s: the dummy took %d hits here for the %d the client sent (each once)" % [source, applied, sent])
	var all_here := _count_victim(DUMMY_NAME) + _count_victim(DUMMY2_NAME)
	check(all_here == int(_remote.get("sent_all", -1)),
		"the dummies took %d hits in all here, the client sent %d" % [all_here, int(_remote.get("sent_all", -1))])
	_watch = null
	Net.despawn(dummy)
	Net.despawn(dummy2)

	if director == null:
		check(false, "the host runs a director")
		return
	await _host_monster(mine, other, director, ASHWISP_CARD, "ashwisp", 10.0, false)
	await _host_monster(mine, other, director, COLOSSUS_CARD, "colossus", 24.0, true)
	_note.rpc("monsters_done", 1)

	step("host: wait for the client to finish")
	var left := await wait_until(func() -> bool: return Net.players.size() < 2, 30.0)
	check(left, "the client finished and left")


## Spawns a monster on the far side of the client's hero, lets it attack for `time`, then compares the hits
## the host sent to the client's hero with what the client applied.
func _host_monster(mine: Hero, other: Hero, director: Director, card_path: String, tag: String, time: float, wound: bool) -> void:
	step("host: a %s attacks the client" % tag)
	var away := other.global_position - mine.global_position
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	var point := other.global_position + away * 6.0
	var m := director.spawn(load(card_path) as SpawnCard, point, 1.0, "scenario", "past the client", true)
	check(m != null, "spawned %s past the client" % (m.display_name if m != null else "nothing"))
	if m == null:
		return
	_hits.clear()
	if wound:
		# Under the shard's health line, so all three of its attacks show.
		var info := DamageInfo.fixed(m.max_health() * 0.5, &"scenario", mine)
		Combat.deal(info, m)
	_note.rpc("start_" + tag, 1)
	await seconds(time)
	var killer := DamageInfo.fixed(m.max_health() * 10.0, &"scenario", mine)
	Combat.deal(killer, m)
	await seconds(1.5)
	var victim := String(other.name)
	var sent := _count_victim(victim, &"scenario")
	_note.rpc("sent_" + tag, sent)
	Log.info("scenario", "host sent %d %s hits to %s: %s" % [sent, tag, victim, _hits])
	Log.info("scenario", "host hero took %d hits (logged only: the monster may turn to it)" % _count_victim(String(mine.name)))
	var heard := await wait_until(func() -> bool: return _remote.has("checked_" + tag), 15.0)
	check(heard, "the client checked the %s" % tag)


# --- Client -------------------------------------------------------------------------------------

func _client(mine: Hero) -> void:
	step("client: wait for the host's dummy")
	var got := await wait_until(func() -> bool: return _remote.has("dummy_ready") and main().get_node_or_null(NodePath(DUMMY_NAME)) != null, 20.0)
	check(got, "the host's dummy appeared here")
	if not got:
		return
	var dummy := main().get_node(NodePath(DUMMY_NAME)) as Actor
	await seconds(0.5)
	var rain := mine.skills.get(&"special") as ArrowRain
	var glaive := mine.skills.get(&"secondary") as LaserGlaive
	var ranger := rain != null and glaive != null
	check(ranger, "the client plays the Ranger (run with -ClientHero ranger): Arrow Rain and Laser Glaive found")
	if ranger:
		await _client_skills(mine, dummy, rain)
	for source: String in ["laser_glaive", "arrow_rain"]:
		var sent := _count(DUMMY_NAME, source) + _count(DUMMY2_NAME, source)
		_note.rpc("sent_" + source, sent)
		Log.info("scenario", "client sent %d %s hits" % [sent, source])
	_note.rpc("sent_all", _count_victim(DUMMY_NAME) + _count_victim(DUMMY2_NAME))
	_note.rpc("skills_sent", 1)

	await _client_monster(mine, "ashwisp", &"Tracer", 40.0)
	await _client_monster(mine, "colossus", &"ColossusFist", 50.0)
	await wait_until(func() -> bool: return _remote.has("monsters_done"), 20.0)
	Net.leave("scenario done")


func _client_skills(mine: Hero, dummy: Actor, rain: ArrowRain) -> void:
	step("client: laser glaive at the dummy (it bounces to the second one)")
	mine.look_toward(dummy.center())
	await frames(5)
	check(mine.target == dummy, "the client's hero tracks the dummy (target %s)" % (mine.target.name if mine.target != null else "none"))
	await _tap(&"secondary")
	await wait_until(func() -> bool: return _count(DUMMY_NAME, "laser_glaive") >= 1, 5.0)
	await seconds(2.0)

	step("client: arrow rain on the dummy")
	await _tap(&"special")
	await seconds((rain.def as ArrowRainDef).hop_time + 0.2)
	mine.look_toward(dummy.global_position)
	await frames(3)
	await _tap(&"primary")
	await seconds((rain.def as ArrowRainDef).zone_duration + 1.5)

	step("client: blink, and an item blast and zap")
	# Away from the dummies, level.
	var away := mine.global_position * 2.0 - dummy.global_position
	mine.look_toward(Vector3(away.x, mine.camera.global_position.y, away.z))
	await frames(2)
	await _tap(&"utility")
	await seconds(1.0)
	# Items call these on their owner's machine; here they are called straight, with the item scenes.
	Blast.spawn(load(BLAST_SCENE) as PackedScene, main(), dummy.center(), 2.0, Color.ORANGE)
	Zap.spawn(load(ZAP_SCENE) as PackedScene, main(), mine.center(), dummy.center(), Color.CYAN)
	await seconds(0.5)


func _client_monster(mine: Hero, tag: String, copy_class: StringName, timeout: float) -> void:
	step("client: the host's %s attacks me" % tag)
	var started := await wait_until(func() -> bool: return _remote.has("start_" + tag), 30.0)
	check(started, "the host started the %s" % tag)
	_hits.clear()
	var sent := await wait_until(func() -> bool: return _remote.has("sent_" + tag), timeout)
	check(sent, "the host reported its %s hits" % tag)
	await seconds(0.5)
	check(_seen(copy_class) >= 1, "the %s's %s showed here as %d copies" % [tag, copy_class, _seen(copy_class)])
	var from_host := int(_remote.get("sent_" + tag, -1))
	# The host sends its hitscan, beam and blast hits; projectile hits are decided here, not sent.
	var applied := _count_victim(String(mine.name), &"scenario", "", ["shard"])
	check(applied == from_host and applied > 0, "%s: my hero took %d host-sent hits for the %d the host sent (each once)" % [tag, applied, from_host])
	if tag == "colossus":
		_check_shard(mine)
	_note.rpc("checked_" + tag, 1)


# --- Counting -----------------------------------------------------------------------------------

func _on_node_added(node: Node) -> void:
	if not (&"is_copy" in node) or not bool(node.get(&"is_copy")):
		return
	var script := node.get_script() as Script
	var cls := script.get_global_name() if script != null else StringName(node.get_class())
	_copies[cls] = int(_copies.get(cls, 0)) + 1
	if int(_copies[cls]) == 1:
		Log.info("scenario", "first %s copy here" % cls)


func _on_hit(info: DamageInfo, victim: Actor, _dealt: float) -> void:
	var key := "%s|%s" % [victim.name, info.source]
	_hits[key] = int(_hits.get(key, 0)) + 1


func _seen(cls: StringName) -> int:
	return int(_copies.get(cls, 0))


func _count(victim: String, source: String) -> int:
	return int(_hits.get("%s|%s" % [victim, source], 0))


## Hits on `victim`, leaving out `skip_source`; only `only_source` if set; never the sources in `except`.
func _count_victim(victim: String, skip_source: StringName = &"", only_source: String = "", except: Array = []) -> int:
	var total := 0
	for key: String in _hits:
		var parts := key.split("|")
		if parts[0] != victim or parts[1] == String(skip_source) or except.has(parts[1]):
			continue
		if not only_source.is_empty() and parts[1] != only_source:
			continue
		total += int(_hits[key])
	return total


@rpc("any_peer", "reliable")
func _note(key: String, value: int) -> void:
	_remote[key] = value
	Log.info("scenario", "the other side says %s = %d" % [key, value])


## Presses an action for two physics frames, so the hero's input check sees it once.
func _tap(action: StringName) -> void:
	await frames(1)
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)


## The shard's bolts are Projectile copies here: they hit only this machine's own hero, decided here.
func _check_shard(mine: Hero) -> void:
	check(_seen(&"ColossusShard") >= 1, "the colossus shard showed here as a copy")
	var bolts := _count_victim(String(mine.name), &"", "shard")
	check(bolts >= 1, "shard bolt copies hit my hero %d times here (decided by my machine)" % bolts)
	var wrong := 0
	for key: String in _hits:
		if key.ends_with("|shard") and not key.begins_with(String(mine.name) + "|"):
			wrong += int(_hits[key])
	check(wrong == 0, "shard bolt copies hit nothing but my hero (%d other hits)" % wrong)


func _physics_process(_delta: float) -> void:
	if _watch != null and is_instance_valid(_watch) and not _blink_seen and not _watch.model.visible:
		_blink_seen = true
		Log.info("scenario", "the client's hero is hidden here (Blink)")
