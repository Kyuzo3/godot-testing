## Plays the opening by input from the bedroom: downstairs, Mom, the town gate, the lab and the starter,
## the rival at the lab door, the partner, Bramble Trail (a trainer, a wild encounter, a sign, an item),
## a whiteout back home, the start menu; then checks every map's warps and spawns.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/world_check.gd -Seconds 240
extends Scenario

const MAP_DIR := "res://world/maps/"
const ROUTE_TABLE := "res://world/encounters/bramble_trail.tres"

var battles: Array[BattleRequest] = []
var lines: Array[String] = []
var blocked_landings: int = 0
var table: WildEncounterTable


func run() -> void:
	Battles.battle_started.connect(func(r: BattleRequest) -> void: battles.append(r))
	Dialog.line_shown.connect(func(t: String) -> void: lines.append(t))
	player().stepped.connect(_check_landing)
	World.map_changed.connect(func(_m: GameMap) -> void: _check_landing(player().cell()))
	# Keep the grass quiet until the encounter test turns it up.
	table = load(ROUTE_TABLE) as WildEncounterTable
	var rate := table.rate
	var gate := table.gate_percent
	var safe := table.safe_steps
	table.rate = 0
	await wait_free()
	Input.action_press(&"b") # run everywhere

	step("wake up upstairs")
	check(World.map.map_name == "Home 2F" and GameState.flag(&"woke_up"), "woke up in %s" % World.map.map_name)
	check(player().get_node_or_null(^"Sprite") is AnimatedSprite2D, "the player has a Sprite")
	await walk_to(cell_of("StairsDown"))
	check(World.map.map_name == "Home 1F", "went downstairs to %s" % World.map.map_name)

	step("Mom stops the player on the way out")
	await walk_to(cell_of("FrontDoor"))
	check(GameState.flag(&"met_mom"), "Mom talked (met_mom)")
	check(lines.any(func(t: String) -> bool: return t.contains("running shoes")), "Mom gave the running-shoes tip")
	check(GameState.heal_map.ends_with("home_1f.tscn"), "home is the heal point")
	check(World.map.map_name == "Fernhollow Town", "left the house into %s" % World.map.map_name)

	step("the trail is gated without a creature")
	var gate_cell := cell_of("GateToTrail")
	await walk_to(gate_cell + Vector2i.DOWN)
	await walk(Vector2i.UP, 1)
	await wait_free(10)
	check(World.map.map_name == "Fernhollow Town" and player().cell() == gate_cell + Vector2i.DOWN,
		"Fenwick walked the player back to %s" % player().cell())

	step("the lab and the starter")
	await walk_to(cell_of("LabDoor"))
	check(World.map.map_name == "Linden Lab", "entered %s" % World.map.map_name)
	await talk_to(cell_of("ProfLinden"), Vector2i.UP)
	check(GameState.flag(&"prof_intro"), "the professor explained")
	await talk_to(cell_of("CapsuleLeafawn"), Vector2i.DOWN)
	check(GameState.flag(&"got_starter") and str(GameState.flag(&"starter")) == "leafawn", "took the grass starter")
	check(GameState.party.size() == 1 and GameState.party[0].level == 5 and not GameState.party[0].moves.is_empty(), "party: %s" % [GameState.party.map(func(c: Creature) -> String: return c.describe())])
	check(GameState.bag.get(&"capsule", 0) == 5 and GameState.bag.get(&"potion", 0) > 0, "bag: %s" % GameState.bag)
	check((World.map.find_child("Rival", true, false) as Node2D).visible, "the rival came in")

	step("the rival battles at the lab door")
	battles.clear()
	await walk_to(cell_of("Exit"))
	var rival_battle := battles.filter(func(r: BattleRequest) -> bool: return r.trainer_name == GameState.rival_name)
	check(rival_battle.size() == 1 and rival_battle[0].loss_continues, "rival battle with loss_continues")
	check(rival_battle.size() == 1 and rival_battle[0].foes[0].species.id == &"emberkit", "the rival took the fire starter")
	check(GameState.flag(&"rival_battled"), "rival_battled set")
	check(World.map.map_name == "Fernhollow Town", "back in town")

	# The route battles run on autopilot; a strong starter makes their outcome certain.
	var starter := GameState.party[0]
	starter.level = 40
	starter.heal_fully()
	Log.info("scenario", "starter raised to %s for the route battles" % starter.describe())

	step("the partner follows")
	await walk_to(cell_of("FromLab") + Vector2i(2, 1))
	var partner := WorldRuntime.instance.partner
	var before := player().cell()
	await walk(Vector2i.RIGHT, 1)
	await seconds(0.3)
	check(partner != null and partner.cell() == before, "partner stepped onto %s (player was at %s)" % [partner.cell() if partner else Vector2i(-1, -1), before])
	lines.clear()
	await talk_to(partner.cell(), Vector2i.LEFT)
	check(lines.size() == 1 and lines[0].contains(GameState.party[0].display_name()), "partner mood: %s" % [lines])

	step("to Bramble Trail")
	await walk_to(cell_of("ToBrambleTrailW"))
	check(World.map.map_name == "Bramble Trail", "entered %s" % World.map.map_name)

	step("a trainer spots the player")
	battles.clear()
	var tobin := World.map.find_child("YoungsterTobin", true, false) as WorldTrainer
	var tobin_start := tobin.cell()
	await walk_to(Vector2i(10, 31))
	await walk(Vector2i.UP, 1)
	await wait_free(20)
	check(battles.size() == 1 and battles[0].trainer_name == "Youngster Tobin", "battled %s" % [battles.map(func(r: BattleRequest) -> String: return r.describe())])
	check(tobin.cell() != tobin_start and absi(tobin.cell().x - player().cell().x) + absi(tobin.cell().y - player().cell().y) == 1, "Tobin walked up next to the player (%s)" % tobin.cell())
	check(tobin.defeated(), "Tobin is beaten for good")
	battles.clear()
	await walk(Vector2i.DOWN, 1)
	await walk(Vector2i.UP, 1)
	await wait_free()
	check(battles.is_empty(), "Tobin doesn't battle again")

	step("a wild encounter in the grass")
	await walk_to(Vector2i(12, 25))
	table.rate = 100
	table.gate_percent = 100
	table.safe_steps = 0
	battles.clear()
	await walk(Vector2i.RIGHT, 1)
	await wait_free(20)
	check(battles.size() == 1 and battles[0].kind == BattleRequest.Kind.WILD, "wild battle: %s" % [battles.map(func(r: BattleRequest) -> String: return r.describe())])
	table.rate = 0
	await walk(Vector2i.LEFT, 1)

	step("read a sign and pick up an item")
	lines.clear()
	await talk_to(cell_of("TrailSign"), Vector2i.UP)
	check(lines.size() > 0 and lines[0] == "BRAMBLE TRAIL", "the sign reads %s" % [lines])
	var potions: int = GameState.bag.get(&"potion", 0)
	await talk_to(cell_of("ItemPotion"), Vector2i.UP)
	check(GameState.bag.get(&"potion", 0) == potions + 1 and GameState.flag(&"item_bramble_potion"), "picked up a potion (%d)" % GameState.bag.get(&"potion", 0))
	check(World.map.find_child("ItemPotion", true, false) == null or (World.map.find_child("ItemPotion", true, false) as Node).is_queued_for_deletion(), "the item is gone")

	step("losing to a trainer whites out")
	starter.level = 1
	starter.heal_fully()
	starter.hp = 1
	var money_before := GameState.money
	battles.clear()
	await walk_to(Vector2i(10, 18))
	await walk(Vector2i.UP, 1)
	await frames(5)
	await wait_free(60)
	check(battles.size() == 1 and battles[0].trainer_name == "Bug Catcher Wes", "Wes battled: %s" % [battles.map(func(r: BattleRequest) -> String: return r.describe())])
	check(World.map.map_name == "Home 1F" and player().cell() == cell_of("Heal"), "whited out home to %s %s" % [World.map.map_name, player().cell()])
	check(World.busy_count == 0 and not WorldRuntime.instance.whiting_out and not GameState.flag(&"whited_out"), "busy %d, whiteout finished" % World.busy_count)
	check(not GameState.flag(&"beat_wes"), "Wes is still unbeaten")
	check(GameState.money < money_before, "money %d -> %d" % [money_before, GameState.money])
	starter.level = 40
	starter.heal_fully()

	step("whiting out goes home")
	GameState.party[0].hp = 1
	GameState.set_flag(&"whited_out")
	var foe := Creature.create(load("res://data/species/peckit.tres") as Species, 3, GameState.rng)
	await WorldRuntime.instance.fight(BattleRequest.wild(foe))
	await frames(5)
	await wait_free(20)
	check(World.map.map_name == "Home 1F", "back at %s" % World.map.map_name)
	check(player().cell() == cell_of("Heal"), "on the heal spot %s" % player().cell())
	check(not GameState.flag(&"whited_out") and GameState.party[0].hp == GameState.party[0].max_hp(), "flag cleared and party healed")

	step("the start menu")
	Input.action_release(&"b")
	await frames(3)
	var menu := WorldRuntime.instance.menu
	await tap(&"start")
	await frames(3)
	check(menu.is_open and World.busy_count > 0, "menu open, busy %d" % World.busy_count)
	await tap(&"a")
	check(menu.page == "PARTY" and menu.page_text("PARTY").contains("Leafawn  Lv40"), "party page: %s" % menu.page_text("PARTY").replace("\n", " | "))
	await tap(&"b")
	await tap(&"move_down")
	await tap(&"a")
	check(menu.page == "BAG" and menu.page_text("BAG").contains("Capsule"), "bag page: %s" % menu.page_text("BAG").replace("\n", " | "))
	await tap(&"b")
	await tap(&"move_down")
	await tap(&"a")
	check(menu.page == "CARD" and menu.page_text("CARD").contains("Money"), "card page: %s" % menu.page_text("CARD").replace("\n", " | "))
	await tap(&"b")
	await tap(&"b")
	await frames(5)
	check(not menu.is_open and World.busy_count == 0, "menu closed, busy %d" % World.busy_count)
	await walk(Vector2i.RIGHT, 1)
	check(World.input_free(), "the player walks again after the menu")

	step("map structure")
	check(blocked_landings == 0, "the player never stood on a blocked tile (%d times)" % blocked_landings)
	_check_maps()
	table.rate = rate
	table.gate_percent = gate
	table.safe_steps = safe


# --- helpers -----------------------------------------------------------------------

func cell_of(node_name: String) -> Vector2i:
	var node := World.map.find_child(node_name, true, false) as Node2D
	if node == null:
		check(false, "no %s on %s" % [node_name, World.map.map_name])
		return Vector2i.ZERO
	return Vector2i(floori(node.position.x / 16), floori(node.position.y / 16))


## Walks next to `target` (onto it if it is free), facing `face` toward it, and presses A.
func talk_to(target: Vector2i, face: Vector2i) -> void:
	await walk_to(target - face)
	if player().facing_vector() != face:
		await tap({Vector2i.UP: &"move_up", Vector2i.DOWN: &"move_down", Vector2i.LEFT: &"move_left", Vector2i.RIGHT: &"move_right"}[face])
		await frames(4)
	await tap(&"a")
	await frames(3)
	await wait_free(20)


## Walks by input along a shortest path to `target`. Stops when there, or when the map changes
## (the target was a door). Story scenes on the way play out; the path is re-planned after each step.
func walk_to(target: Vector2i) -> bool:
	var start_map := World.map
	for i in 300:
		await wait_free(30)
		if World.map != start_map:
			return true
		if player().cell() == target:
			return true
		var path := _path(player().cell(), target)
		if path.is_empty():
			check(false, "no path from %s to %s on %s" % [player().cell(), target, World.map.map_name])
			return false
		await walk(path[0], 1, 3.0)
	check(false, "gave up walking to %s" % target)
	return false


func _path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var map := World.map
	var warps: Array[Vector2i] = []
	for obj in map.objects():
		if obj is Warp:
			warps.append(obj.cell())
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == to:
			break
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if came.has(n) or map.is_blocked(n, player()) or (warps.has(n) and n != to):
				continue
			came[n] = c
			queue.append(n)
	var steps: Array[Vector2i] = []
	if not came.has(to):
		return steps
	var c := to
	while c != from:
		steps.push_front(c - came[c])
		c = came[c]
	return steps


func _check_landing(c: Vector2i) -> void:
	var map := World.map
	if map != null and (not map.has_ground(c) or map.tile_data(c, "blocked", false)):
		blocked_landings += 1
		Log.info("scenario", "player on a blocked tile %s of %s" % [c, map.map_name])


## Every warp's target spawn exists, and no spawn or warp sits on a blocked tile.
func _check_maps() -> void:
	var problems: Array[String] = []
	var count := 0
	for file in DirAccess.get_files_at(MAP_DIR):
		if not file.ends_with(".tscn"):
			continue
		var map := (load(MAP_DIR + file) as PackedScene).instantiate()
		for node in map.find_children("*", "", true, false):
			if node is Warp:
				count += 1
				var target := (load(node.target_map) as PackedScene).instantiate()
				var marker := target.find_child(String(node.target_spawn), true, false)
				if marker == null or not marker is Marker2D:
					problems.append("%s/%s -> %s has no spawn %s" % [file, node.name, node.target_map.get_file(), node.target_spawn])
				target.free()
			if (node is Warp or node is Marker2D) and _blocked_in(map, node as Node2D):
				problems.append("%s/%s stands on a blocked tile" % [file, node.name])
		map.free()
	check(problems.is_empty(), "%d warps lead to real spawns; problems: %s" % [count, problems])


func _blocked_in(map: Node, node: Node2D) -> bool:
	var c := Vector2i(floori(node.position.x / 16), floori(node.position.y / 16))
	var ground := false
	for layer in map.find_children("*", "TileMapLayer", true, false):
		var data := (layer as TileMapLayer).get_cell_tile_data(c)
		if data == null:
			continue
		ground = true
		if data.get_custom_data("blocked"):
			return true
	return not ground
