## Builds the world's resources and scenes from the painted PNGs (run world/tiles/draw_tiles.gd and
## world/people/draw_people.gd first):
##   - world/tiles/world_tileset.tres (custom data blocked, grass, ledge, counter per tile)
##   - world/people/sprites/<id>_frames.tres and the people scenes in world/people/
##   - the object scenes in world/objects/, world/systems/world_runtime.tscn
##   - world/encounters/bramble_trail.tres
##   - the maps in world/maps/
## The saved maps, people, objects and the runtime scene are the source of truth: designers edit them in
## the editor. This script skips the ones that already exist unless OVERWRITE_MAPS / OVERWRITE_SCENES is
## true. The tile set and the SpriteFrames are always rebuilt: they only mirror the PNGs and WorldTiles.
## Run headless (as a scenario node so autoload and class names resolve):
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://world/maps/build_world.gd
extends Node

## Rebuild maps and the encounter table even if they exist (this throws away editor changes to them).
const OVERWRITE_MAPS := false
## Rebuild the people, object and runtime scenes even if they exist (throws away editor changes to them).
const OVERWRITE_SCENES := false

const MAPS := "res://world/maps/"
const PEOPLE := "res://world/people/"
const SPRITES := "res://world/people/sprites/"
const OBJECTS := "res://world/objects/"
const ENCOUNTERS := "res://world/encounters/bramble_trail.tres"

const HOME_2F := MAPS + "home_2f.tscn"
const HOME_1F := MAPS + "home_1f.tscn"
const TOWN := MAPS + "fernhollow.tscn"
const LAB := MAPS + "lab.tscn"
const TANSY := MAPS + "tansy_house.tscn"
const ROUTE := MAPS + "bramble_trail.tscn"

const DOWN := GridWalker.Facing.DOWN
const UP := GridWalker.Facing.UP
const LEFT := GridWalker.Facing.LEFT
const RIGHT := GridWalker.Facing.RIGHT

## people scene -> [script, sprite sheet id, has a "!" balloon]
var people_scenes := {
	"mom": [WorldMom, "mom", false],
	"professor": [WorldProfessor, "professor", false],
	"rival": [WorldRival, "rival", true],
	"aide": [WorldPerson, "aide", false],
	"old_man": [WorldGateGuard, "old_man", false],
	"girl": [WorldPerson, "girl", false],
	"neighbor": [WorldPerson, "neighbor", false],
	"villager": [WorldPerson, "villager", false],
	"worker": [WorldPerson, "worker", false],
	"youngster": [WorldTrainer, "youngster", true],
	"bug_catcher": [WorldTrainer, "bug_catcher", true],
	"lass": [WorldTrainer, "lass", true],
}

var _tileset: TileSet
var _map: WorldMap
var _ground: TileMapLayer
var _decor: TileMapLayer
var _groups := {}
var _off := Vector2i.ZERO


func _ready() -> void:
	_save(_make_tileset(), WorldTiles.TILESET)
	_tileset = load(WorldTiles.TILESET)
	for id in ["player", "mom", "professor", "rival", "aide", "old_man", "girl", "neighbor", "villager", "youngster", "bug_catcher", "lass", "worker"]:
		_save(_make_frames(id), SPRITES + id + "_frames.tres")
	for scene_name: String in people_scenes:
		_make_person_scene(scene_name)
	_make_partner_scene()
	_make_object_scenes()
	_make_runtime_scene()
	if OVERWRITE_MAPS or not ResourceLoader.exists(ENCOUNTERS):
		_save(_make_encounters(), ENCOUNTERS)
	var builders := {HOME_2F: _home_2f, HOME_1F: _home_1f, TANSY: _tansy_house, LAB: _lab, TOWN: _town, ROUTE: _route}
	for path: String in builders:
		if ResourceLoader.exists(path) and not OVERWRITE_MAPS:
			print("build_world: kept %s (exists)" % path)
			continue
		(builders[path] as Callable).call()
		_pack(path)
	print("build_world: done")
	get_tree().quit()


func _save(res: Resource, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var err := ResourceSaver.save(res, path)
	print("build_world: saved %s (err %d)" % [path, err])


func _pack_node(root: Node, path: String, guarded: bool = true) -> void:
	if guarded and ResourceLoader.exists(path) and not OVERWRITE_SCENES:
		print("build_world: kept %s (exists)" % path)
		root.free()
		return
	var scene := PackedScene.new()
	var err := scene.pack(root)
	if err != OK:
		push_error("build_world: pack failed for %s (%d)" % [path, err])
	_save(scene, path)
	root.free()


# --- tile set ------------------------------------------------------------------

func _make_tileset() -> TileSet:
	for tile_name in WorldTiles.OUTDOOR:
		if WorldTiles.INDOOR.has(tile_name):
			push_error("build_world: tile name %s is in both atlases" % tile_name)
	var ts := TileSet.new()
	ts.tile_size = Vector2i(WorldTiles.TILE, WorldTiles.TILE)
	var layers := [["blocked", TYPE_BOOL], ["grass", TYPE_BOOL], ["ledge", TYPE_INT], ["counter", TYPE_BOOL]]
	for i in layers.size():
		ts.add_custom_data_layer()
		ts.set_custom_data_layer_name(i, layers[i][0])
		ts.set_custom_data_layer_type(i, layers[i][1])
	_add_source(ts, WorldTiles.OUTDOOR_SOURCE, WorldTiles.OUTDOOR_PNG, WorldTiles.OUTDOOR)
	_add_source(ts, WorldTiles.INDOOR_SOURCE, WorldTiles.INDOOR_PNG, WorldTiles.INDOOR)
	return ts


func _add_source(ts: TileSet, id: int, png: String, names: Array[String]) -> void:
	var source := TileSetAtlasSource.new()
	source.texture = load(png) as Texture2D
	if source.texture == null:
		push_error("build_world: %s not imported; run draw_tiles.gd first" % png)
	source.texture_region_size = Vector2i(WorldTiles.TILE, WorldTiles.TILE)
	ts.add_source(source, id)
	for tile_name in names:
		var coord := WorldTiles.coord_of(tile_name)
		source.create_tile(coord)
		var data := source.get_tile_data(coord, 0)
		data.set_custom_data("blocked", WorldTiles.BLOCKED.has(tile_name))
		data.set_custom_data("grass", WorldTiles.GRASS.has(tile_name))
		data.set_custom_data("ledge", int(WorldTiles.LEDGE.get(tile_name, 0)))
		data.set_custom_data("counter", WorldTiles.COUNTER.has(tile_name))


# --- people ----------------------------------------------------------------------

func _make_frames(id: String) -> SpriteFrames:
	var tex := load(SPRITES + id + ".png") as Texture2D
	if tex == null:
		push_error("build_world: %s.png not imported; run draw_people.gd first" % id)
	var frames := SpriteFrames.new()
	var anims := [&"walk_down", &"walk_up", &"walk_left", &"walk_right"]
	for row in 4:
		var anim: StringName = anims[row]
		frames.add_animation(anim)
		frames.set_animation_speed(anim, 7.5)
		frames.set_animation_loop(anim, true)
		# Frame 0 stands (GridWalker shows it when still); the walk cycle is stand, step A, stand, step B.
		for col: int in [0, 1, 0, 2]:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(col * 16, row * 24, 16, 24)
			frames.add_frame(anim, atlas)
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	return frames


func _make_person_scene(scene_name: String) -> void:
	var spec: Array = people_scenes[scene_name]
	var root: Npc = (spec[0] as GDScript).new()
	root.name = scene_name.to_pascal_case()
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = load(SPRITES + String(spec[1]) + "_frames.tres")
	sprite.animation = &"walk_down"
	sprite.centered = false
	sprite.position = Vector2(0, -8)
	root.add_child(sprite)
	sprite.owner = root
	if spec[2]:
		var alert := Sprite2D.new()
		alert.name = "Alert"
		alert.texture = load(OBJECTS + "art/alert.png")
		alert.centered = false
		alert.position = Vector2(0, -26)
		alert.visible = false
		root.add_child(alert)
		alert.owner = root
	_pack_node(root, PEOPLE + scene_name + ".tscn")


func _make_partner_scene() -> void:
	var root := WorldPartner.new()
	root.name = "Partner"
	var icon := Sprite2D.new()
	icon.name = "Icon"
	icon.centered = false
	icon.position = Vector2(-4, -8)
	root.add_child(icon)
	icon.owner = root
	_pack_node(root, PEOPLE + "partner.tscn")


# --- objects -----------------------------------------------------------------------

func _make_object_scenes() -> void:
	_object_scene(WorldSign.new(), "Sign", "sign.png", "sign.tscn")
	_object_scene(WorldSign.new(), "Readable", "", "readable.tscn")
	_object_scene(WorldStarterCapsule.new(), "Capsule", "capsule.png", "capsule.tscn")
	_object_scene(WorldItemBall.new(), "ItemBall", "item_ball.png", "item_ball.tscn")
	_object_scene(WorldHealSpot.new(), "HealSpot", "", "heal_spot.tscn")
	var zone := StoryZone.new()
	zone.name = "StoryZone"
	_pack_node(zone, "res://world/story/story_zone.tscn")


func _object_scene(root: Node2D, node_name: String, art: String, file: String) -> void:
	root.name = node_name
	if not art.is_empty():
		var sprite := Sprite2D.new()
		sprite.name = "Sprite"
		sprite.texture = load(OBJECTS + "art/" + art)
		sprite.centered = false
		root.add_child(sprite)
		sprite.owner = root
	_pack_node(root, OBJECTS + file)


func _make_runtime_scene() -> void:
	var root := WorldRuntime.new()
	root.name = "WorldRuntime"
	_pack_node(root, WorldRuntime.SCENE)


func _make_encounters() -> WildEncounterTable:
	var t := WildEncounterTable.new()
	t.levels = PackedInt32Array([2, 3, 2, 3, 3, 4, 2, 4, 3, 4, 4, 4])
	t.morning = [&"peckit", &"peckit", &"nibblet", &"peckit", &"squirmle", &"nibblet", &"peckit", &"squirmle", &"nibblet", &"puffhog", &"zaplet", &"puffhog"]
	t.day = [&"nibblet", &"peckit", &"nibblet", &"squirmle", &"peckit", &"squirmle", &"nibblet", &"peckit", &"squirmle", &"puffhog", &"zaplet", &"zaplet"]
	t.night = [&"dozemoth", &"dozemoth", &"nibblet", &"dozemoth", &"nibblet", &"dozemoth", &"squirmle", &"dozemoth", &"nibblet", &"dozemoth", &"puffhog", &"zaplet"]
	return t


# --- map helpers -------------------------------------------------------------------

func _begin(map_name: String, music: StringName, offset: Vector2i = Vector2i.ZERO) -> void:
	_map = WorldMap.new()
	_map.name = map_name.to_pascal_case()
	_map.map_name = map_name
	_map.music = music
	_off = offset
	_ground = _layer("Ground")
	_decor = _layer("Decor")
	_groups.clear()
	for group in ["Spawns", "Warps", "Zones", "Objects", "People"]:
		var node := Node2D.new()
		node.name = group
		_map.add_child(node)
		node.owner = _map
		_groups[group] = node


func _layer(layer_name: String) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = _tileset
	_map.add_child(layer)
	layer.owner = _map
	return layer


func _pack(path: String) -> void:
	_pack_node(_map, path, false)


func _tile(layer: TileMapLayer, cell: Vector2i, tile_name: String) -> void:
	layer.set_cell(cell + _off, WorldTiles.source_of(tile_name), WorldTiles.coord_of(tile_name))


func _add(group: String, node: Node2D, cell: Vector2i) -> Node2D:
	node.position = Vector2((cell + _off) * WorldTiles.TILE)
	var parent: Node = _groups[group]
	parent.add_child(node)
	node.owner = _map
	return node


func _instance(path: String) -> Node2D:
	return (load(path) as PackedScene).instantiate() as Node2D


func _spawn(spawn_name: String, cell: Vector2i) -> void:
	var marker := Marker2D.new()
	marker.name = spawn_name
	marker.add_to_group(&"spawn", true)
	_add("Spawns", marker, cell)


func _warp(warp_name: String, cell: Vector2i, target_map: String, target_spawn: StringName) -> void:
	var warp := Warp.new()
	warp.name = warp_name
	warp.target_map = target_map
	warp.target_spawn = target_spawn
	_add("Warps", warp, cell)


func _person(scene_name: String, node_name: String, cell: Vector2i, facing: GridWalker.Facing, props: Dictionary = {}) -> Node2D:
	var node := _instance(PEOPLE + scene_name + ".tscn")
	node.name = node_name
	for key: String in props:
		node.set(key, props[key])
	(node as GridWalker).facing = facing
	return _add("People", node, cell)


func _sign(node_name: String, cell: Vector2i, lines: Array, visible_sign: bool = true) -> void:
	var node := _instance(OBJECTS + ("sign.tscn" if visible_sign else "readable.tscn"))
	node.name = node_name
	node.set("lines", PackedStringArray(lines))
	_add("Objects", node, cell)


func _zone(zone_name: String, cell: Vector2i, size: Vector2i, target_person: String, method: StringName, require_flag: StringName, skip_flag: StringName) -> void:
	var zone := _instance("res://world/story/story_zone.tscn") as StoryZone
	zone.name = zone_name
	zone.size_tiles = size
	zone.target = NodePath("../../People/" + target_person)
	zone.method = method
	zone.require_flag = require_flag
	zone.skip_flag = skip_flag
	_add("Zones", zone, cell)


func _lines(lines: Array) -> PackedStringArray:
	return PackedStringArray(lines)


func _ids(ids: Array) -> Array[StringName]:
	var typed: Array[StringName] = []
	for id: StringName in ids:
		typed.append(id)
	return typed


func _check_rows(rows: Array) -> void:
	for y in rows.size():
		if String(rows[y]).length() != String(rows[0]).length():
			push_error("build_world: %s row %d is %d wide, expected %d" % [_map.map_name, y, String(rows[y]).length(), String(rows[0]).length()])


func _hash(x: int, y: int) -> float:
	var n := (x * 374761393 + y * 668265263) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float(n & 0xffff) / 65535.0


## Outdoor ASCII: g grass, . path, , tall grass, T tree (2x2 on even cells), w water, L ledge (hop down),
## r/y flowers, # fence, b bush, o rock, x barrier, M mailbox, H building ground (stamped after).
func _paint_outdoor(rows: Array) -> void:
	_check_rows(rows)
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			var at := func(dx: int, dy: int) -> String:
				var yy := y + dy
				var xx := x + dx
				if yy < 0 or yy >= rows.size() or xx < 0 or xx >= row.length():
					return ch
				return String(rows[yy])[xx]
			match ch:
				".":
					_tile(_ground, cell, "path")
				"w":
					var v := ("n" if at.call(0, -1) != "w" else "") + ("s" if at.call(0, 1) != "w" else "")
					var h := ("e" if at.call(1, 0) != "w" else "") + ("w" if at.call(-1, 0) != "w" else "")
					var key := (v + h) if v.length() <= 1 and h.length() <= 1 else ""
					_tile(_ground, cell, "water" if key.is_empty() else "water_" + key)
				_:
					var r := _hash(x, y)
					_tile(_ground, cell, "grass_b" if r > 0.9 else ("grass_c" if r < 0.05 else "grass"))
			match ch:
				",":
					_tile(_decor, cell, "tall_grass")
				"T":
					_tile(_decor, cell, ["tree_tl", "tree_tr", "tree_bl", "tree_br"][(x % 2) + (y % 2) * 2])
				"r":
					_tile(_decor, cell, "flowers_red")
				"y":
					_tile(_decor, cell, "flowers_yellow")
				"L":
					var left_end: bool = at.call(-1, 0) != "L"
					var right_end: bool = at.call(1, 0) != "L"
					_tile(_decor, cell, "ledge_l" if left_end and not right_end else ("ledge_r" if right_end and not left_end else "ledge"))
				"#":
					var fl: bool = at.call(-1, 0) != "#"
					var fr: bool = at.call(1, 0) != "#"
					_tile(_decor, cell, "fence_l" if fl and not fr else ("fence_r" if fr and not fl else "fence"))
				"b":
					_tile(_decor, cell, "bush")
				"o":
					_tile(_decor, cell, "rock")
				"x":
					_tile(_decor, cell, "barrier")
				"M":
					_tile(_decor, cell, "mailbox")


## A building: 2 roof rows and 2 wall rows, `width` wide from `top_left`. `door` and `windows` are
## x offsets on the lower and upper wall rows.
func _building(style: String, top_left: Vector2i, width: int, door: int, upper_windows: Array, lower_windows: Array) -> void:
	for x in width:
		var edge := "l" if x == 0 else ("r" if x == width - 1 else "")
		_tile(_decor, top_left + Vector2i(x, 0), "%s_roof_t%s" % [style, edge])
		_tile(_decor, top_left + Vector2i(x, 1), "%s_roof_b%s" % [style, edge])
		for row in 2:
			var part := "wall_" + edge if not edge.is_empty() else "wall"
			if row == 0 and upper_windows.has(x):
				part = "window"
			if row == 1 and lower_windows.has(x):
				part = "window"
			if row == 1 and x == door:
				part = "door"
			_tile(_decor, top_left + Vector2i(x, 2 + row), "%s_%s" % [style, part])


## Indoor ASCII, placed at the map offset inside a void-filled screen. ' ' void, V wall top, W wall,
## n wall window, . floor, c rug, m exit mat, d stairs down, u stairs up, e bed, P desk PC, Q lab PC,
## t TV, p plant, D table, E lab table, h chair, B bookshelf, K counter, S stove, k sink, F fridge,
## M machine, H heal machine. Row 1 is the wall row: furniture there stands against the wall.
func _paint_indoor(rows: Array, lab: bool, screen: Vector2i = Vector2i(16, 12)) -> void:
	_check_rows(rows)
	var saved := _off
	_off = Vector2i.ZERO
	for y in screen.y:
		for x in screen.x:
			_tile(_ground, Vector2i(x, y), "void")
	_off = saved
	var floor_tile := "lab_floor" if lab else "wood_floor"
	var top_tile := "lab_wall_top" if lab else "wall_top"
	var wall_tile := "lab_inner_wall" if lab else "wall"
	var window_tile := "lab_inner_window" if lab else "wall_window"
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			var cell := Vector2i(x, y)
			var above := String(rows[y - 1])[x] if y > 0 else " "
			var left := row[x - 1] if x > 0 else " "
			var right := row[x + 1] if x + 1 < row.length() else " "
			match ch:
				" ":
					continue
				"V":
					_tile(_ground, cell, top_tile)
					continue
				"W":
					_tile(_ground, cell, wall_tile)
					continue
				"n":
					_tile(_ground, cell, window_tile)
					continue
				".":
					_tile(_ground, cell, floor_tile)
					continue
				"c":
					_tile(_ground, cell, "rug")
					continue
			_tile(_ground, cell, wall_tile if y == 1 else floor_tile)
			var tile := ""
			match ch:
				"m": tile = "mat"
				"d": tile = "stairs_down"
				"u": tile = "stairs_up"
				"e": tile = "bed_bottom" if above == "e" else "bed_top"
				"P": tile = "desk_pc"
				"Q": tile = "lab_pc"
				"t": tile = "tv"
				"p": tile = "plant"
				"h": tile = "chair"
				"B": tile = "shelf_bottom" if above == "B" else "shelf_top"
				"F": tile = "fridge_bottom" if above == "F" else "fridge_top"
				"K": tile = "counter"
				"S": tile = "stove"
				"k": tile = "sink"
				"M": tile = "machine"
				"H": tile = "heal_machine"
				"D":
					var l := left == "D"
					var r := right == "D"
					tile = "table_m" if l and r else ("table_r" if l else ("table_l" if r else "table"))
				"E":
					var l := left == "E"
					var r := right == "E"
					tile = "lab_table_m" if l and r else ("lab_table_r" if l else ("lab_table_l" if r else "lab_table_m"))
				_:
					push_error("build_world: unknown indoor tile '%s' in %s" % [ch, _map.map_name])
			if not tile.is_empty():
				_tile(_decor, cell, tile)


# --- maps --------------------------------------------------------------------------

func _home_2f() -> void:
	_begin("Home 2F", &"home", Vector2i(3, 2))
	_paint_indoor([
		"VVVVVVVVVV",
		"WWnWWWWnWW",
		"P..t...p.d",
		"..........",
		"e.........",
		"e...cc....",
		"....cc....",
		"..........",
	], false)
	_spawn("Start", Vector2i(1, 5))
	_spawn("FromDownstairs", Vector2i(8, 2))
	_warp("StairsDown", Vector2i(9, 2), HOME_1F, &"FromUpstairs")
	_sign("PC", Vector2i(0, 2), ["{player}'s PC. The bookmarks are all creature-catching guides."], false)
	_sign("TV", Vector2i(3, 2), ["A show about a trainer crossing the mountains is on.", "...Time to get going!"], false)
	_sign("Plant", Vector2i(7, 2), ["A leafy plant. Mom waters it every morning."], false)
	var event := OpeningEvent.new()
	event.name = "WakeUp"
	event.lines = _lines(["...", "MOM: {player}! Are you up? Come downstairs, please!"])
	_map.add_child(event)
	event.owner = _map


func _home_1f() -> void:
	_begin("Home 1F", &"home", Vector2i(2, 1))
	_paint_indoor([
		"VVVVVVVVVVVV",
		"FWnWWWWWnWWW",
		"FKSk..t...u.",
		"............",
		"...hDDh.....",
		"....DD......",
		"............",
		".........p..",
		"     m      ",
	], false)
	_spawn("FromUpstairs", Vector2i(9, 2))
	_spawn("FromTown", Vector2i(5, 7))
	_spawn("Heal", Vector2i(2, 4))
	_warp("StairsUp", Vector2i(10, 2), HOME_2F, &"FromDownstairs")
	_warp("FrontDoor", Vector2i(5, 8), TOWN, &"FromHome")
	_person("mom", "Mom", Vector2i(2, 3), DOWN, {"home_map": HOME_1F})
	_zone("MomStopsYou", Vector2i(0, 7), Vector2i(12, 1), "Mom", &"stop_player", &"", &"met_mom")
	_sign("TV", Vector2i(6, 2), ["The weather report: sunny skies over Fernhollow all week!"], false)
	_sign("Fridge", Vector2i(0, 2), ["A jar of Mom's berry jam. Better not."], false)
	_sign("Sink", Vector2i(3, 2), ["The dishes are sparkling clean."], false)


func _tansy_house() -> void:
	_begin("Tansy House", &"home", Vector2i(2, 1))
	_paint_indoor([
		"VVVVVVVVVVVV",
		"WBBWnWWWWnWW",
		".BB....t....",
		"............",
		"..DD....p...",
		"..DD........",
		"...cccc.....",
		"...cccc.....",
		"     m      ",
	], false)
	_spawn("FromTown", Vector2i(5, 7))
	_warp("FrontDoor", Vector2i(5, 8), TOWN, &"FromNeighbor")
	_person("neighbor", "MrsTansy", Vector2i(6, 4), DOWN, {
		"lines": _lines(["MRS. TANSY: Good morning, {player}!", "MRS. TANSY: Off to see Prof. Linden? He's been so excited all week."]),
		"later_flag": &"got_starter",
		"later_lines": _lines(["MRS. TANSY: Oh, how sweet! Your new partner already trusts you.", "MRS. TANSY: Come by any time with it!"]),
	})
	_person("old_man", "GrandpaMoss", Vector2i(9, 6), LEFT, {
		"lines": _lines(["GRANDPA MOSS: In my day we walked Bramble Trail with nothing but a stick and a sandwich.", "GRANDPA MOSS: ...And we ran from everything!"]),
		"later_flag": &"rival_battled",
		"later_lines": _lines(["GRANDPA MOSS: I heard a racket from the lab. That red-haired boy again?", "GRANDPA MOSS: Ledges only go one way, youngster. Remember that on the trail."]),
	})
	_sign("Bookshelf", Vector2i(1, 2), ["\"Growing Berries in Small Gardens\"... and twelve more books about berries."], false)
	_sign("TV", Vector2i(7, 2), ["A cooking show. Today: berry pie!"], false)


func _lab() -> void:
	_begin("Linden Lab", &"lab", Vector2i(1, 0))
	_paint_indoor([
		"VVVVVVVVVVVVV",
		"WBBWnWWWnWWBB",
		".BB.MM.H..QBB",
		".............",
		".............",
		".....EEE.....",
		".............",
		".EE.......p..",
		".EE..........",
		".............",
		"      m      ",
	], true)
	_spawn("FromTown", Vector2i(6, 9))
	_spawn("Heal", Vector2i(7, 3))
	_warp("Exit", Vector2i(6, 10), TOWN, &"FromLab")
	_person("professor", "ProfLinden", Vector2i(6, 3), DOWN, {})
	_person("aide", "AidePip", Vector2i(9, 7), LEFT, {
		"lines": _lines(["AIDE PIP: The professor has been looking forward to this all week!", "AIDE PIP: Go on, talk to him."]),
		"later_flag": &"got_starter",
		"later_lines": _lines(["AIDE PIP: Wild creatures hide in tall grass. Walk through it and they'll jump out!", "AIDE PIP: The machine by the wall restores your team, any time."]),
	})
	_person("rival", "Rival", Vector2i(4, 9), RIGHT, {
		"show_flag": &"got_starter", "hide_flag": &"rival_battled", "exit_cell": Vector2i(6, 10) + _off,
		"lines": _lines(["{rival}: What are you looking at?"]),
	})
	_zone("RivalAtTheDoor", Vector2i(0, 8), Vector2i(13, 1), "Rival", &"challenge", &"got_starter", &"rival_battled")
	var capsules := [[&"leafawn", "grass"], [&"emberkit", "fire"], [&"ripplet", "water"]]
	for i in capsules.size():
		var capsule := _instance(OBJECTS + "capsule.tscn") as WorldStarterCapsule
		capsule.name = "Capsule" + String(capsules[i][0]).capitalize()
		capsule.species_id = capsules[i][0]
		capsule.type_word = capsules[i][1]
		_add("Objects", capsule, Vector2i(5 + i, 5))
	var heal := _instance(OBJECTS + "heal_spot.tscn") as WorldHealSpot
	heal.name = "RestoreMachine"
	heal.heal_map = LAB
	heal.heal_spawn = &"Heal"
	heal.lines = _lines(["The restoration machine hums softly..."])
	_add("Objects", heal, Vector2i(7, 2))
	_sign("Machine", Vector2i(4, 2), ["A big research machine. Its screen is full of habitat maps."], false)
	_sign("Machine2", Vector2i(5, 2), ["Lights blink in a pattern. It's analyzing creature calls."], false)
	_sign("LabPC", Vector2i(10, 2), ["PROF. LINDEN's notes: \"Bond grows fastest when a partner walks beside you.\""], false)
	_sign("Shelf", Vector2i(1, 2), ["Thick books on creature habitats and behavior."], false)
	_sign("Shelf2", Vector2i(11, 2), ["\"Grass, Fire and Water: The Three-Way Balance\" by Prof. Linden."], false)


func _town() -> void:
	_begin("Fernhollow Town", &"town")
	_paint_outdoor([
		"TTTTTTTTTT..TTTTTTTTTTTT",
		"TTTTTTTTTT..TTTTTTTTTTTT",
		"TTggrrgggg..gggggggggyTT",
		"TTgggggggg..ggggggggggTT",
		"TTgHHHHHgg..ggggHHHHHgTT",
		"TTgHHHHHrr..ggggHHHHHgTT",
		"TTgHHHHHgg..ggggHHHHHgTT",
		"TTgHHHHHgg..ggggHHHHHgTT",
		"TTgMg.gggg..gggggM.ggyTT",
		"TTgg................ggTT",
		"TTg######g..gggg#####gTT",
		"TTgHHHHHHH..gwwwwwwgggTT",
		"TTgHHHHHHH..gwwwwwwgrgTT",
		"TTgHHHHHHH..gwwwwwwgggTT",
		"TTgHHHHHHH..gwwwwwwgygTT",
		"TTgg........gwwwwwwgggTT",
		"TTgrrggggggggggggggyygTT",
		"TTggggggggggggggggggggTT",
		"TTTTTTTTTTTTTTTTTTTTTTTT",
		"TTTTTTTTTTTTTTTTTTTTTTTT",
	])
	_building("red", Vector2i(3, 4), 5, 2, [1, 3], [3])
	_building("blue", Vector2i(16, 4), 5, 2, [1, 3], [1])
	_building("lab", Vector2i(3, 11), 7, 3, [1, 2, 4, 5], [1, 5])
	_spawn("FromHome", Vector2i(5, 8))
	_spawn("FromNeighbor", Vector2i(18, 8))
	_spawn("FromLab", Vector2i(6, 15))
	_spawn("FromRoute", Vector2i(10, 1))
	_warp("HomeDoor", Vector2i(5, 7), HOME_1F, &"FromTown")
	_warp("TansyDoor", Vector2i(18, 7), TANSY, &"FromTown")
	_warp("LabDoor", Vector2i(6, 14), LAB, &"FromTown")
	_warp("ToBrambleTrailW", Vector2i(10, 0), ROUTE, &"FromTown")
	_warp("ToBrambleTrailE", Vector2i(11, 0), ROUTE, &"FromTown")
	_person("old_man", "Fenwick", Vector2i(12, 2), LEFT, {
		"stop_lines": _lines(["FENWICK: Whoa there, {player}! Bramble Trail is just ahead.", "FENWICK: Wild creatures leap out of that tall grass. Don't go without a partner of your own!"]),
		"lines": _lines(["FENWICK: Nobody walks into the tall grass without a creature. Not on my watch!"]),
		"later_flag": &"got_starter",
		"later_lines": _lines(["FENWICK: Oh! You've got a partner now. Then off you go!", "FENWICK: The trail heads north. Mind the trainers along the path."]),
	})
	_zone("GateToTrail", Vector2i(10, 2), Vector2i(2, 1), "Fenwick", &"stop_player", &"", &"got_starter")
	_person("rival", "RivalAtWindow", Vector2i(8, 15), UP, {
		"hide_flag": &"got_starter",
		"lines": _lines(["...", "{rival}: So this is the famous lab... What are YOU staring at?", "{rival}: Get lost. I'm busy."]),
	})
	_person("girl", "Posy", Vector2i(16, 16), UP, {
		"lines": _lines(["POSY: The pond is so clear today! I can see little fish creatures.", "POSY: You can't catch them without a fishing rod, though."]),
		"later_flag": &"rival_battled",
		"later_lines": _lines(["POSY: A red-haired boy ran past me so fast!", "POSY: He nearly knocked me into the pond!"]),
	})
	_person("villager", "Bram", Vector2i(14, 6), DOWN, {
		"lines": _lines(["BRAM: Fernhollow is small, but every great trainer starts somewhere.", "BRAM: Hold B to run. My knees won't let me anymore!"]),
		"later_flag": &"got_starter",
		"later_lines": _lines(["BRAM: A creature from the professor? Lucky you!", "BRAM: If it gets hurt, your mom can fix it right up."]),
	})
	_sign("TownSign", Vector2i(9, 3), ["FERNHOLLOW TOWN", "Where new journeys take root."])
	_sign("LabSign", Vector2i(3, 15), ["PROF. LINDEN'S CREATURE LAB"])
	_sign("HomeMailbox", Vector2i(3, 8), ["{player}'s house"], false)
	_sign("TansyMailbox", Vector2i(17, 8), ["TANSY'S HOUSE"], false)


func _route() -> void:
	_begin("Bramble Trail", &"route")
	_map.encounters = load(ENCOUNTERS)
	_paint_outdoor([
		"TTTTTTTTTT..TTTTTTTTTT",
		"TTTTTTTTTT..TTTTTTTTTT",
		"TTgggggggxxxxgggggggTT",
		"TTgggggggg..ggggggggTT",
		"TT,,,,,,gg..ggggggggTT",
		"TT,,,,,,gg..g,,,,,,gTT",
		"TT,,,,,,gg..g,,,,,,gTT",
		"TT,,,,,,gg..g,,,,,,gTT",
		"TT,,,,,,gg..g,,,,,,gTT",
		"TTgggggggg..ggggggggTT",
		"TTLLLLLLLg..gLLLLLLLTT",
		"TTgggggggg..ggggggggTT",
		"TTggTTTTgg..ggggggggTT",
		"TTggTTTTgg..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TT,,,,,,,g..ggggggrrTT",
		"TT,,,,,,,g..ggggggggTT",
		"TT,,,,,,,g..ggggggggTT",
		"TT,,,,,,,g..ggggggggTT",
		"TT,,,,,,,g..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TTggTTgggg..gLLLLLLLTT",
		"TTggTTgggg..ggggggggTT",
		"TTgggggggg..g,,,,,,gTT",
		"TTgggggggg..g,,,,,,gTT",
		"TTgggggggg..g,,,,,,gTT",
		"TTgggggggg..g,,,,,,gTT",
		"TTggggyygg..g,,,,,,gTT",
		"TT#######g..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TTggggbggg..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TTgggggggg..ggggggggTT",
		"TTTTTTTTTT..TTTTTTTTTT",
		"TTTTTTTTTT..TTTTTTTTTT",
	])
	_spawn("FromTown", Vector2i(10, 34))
	_warp("ToFernhollowW", Vector2i(10, 35), TOWN, &"FromRoute")
	_warp("ToFernhollowE", Vector2i(11, 35), TOWN, &"FromRoute")
	_person("youngster", "YoungsterTobin", Vector2i(13, 30), LEFT, {
		"trainer_class": "Youngster", "trainer_name": "Tobin", "sight_range": 4, "prize_base": 16,
		"team_species": _ids([&"nibblet", &"peckit"]), "team_levels": PackedInt32Array([3, 3]),
		"intro_lines": _lines(["TOBIN: Hey! You just got your first creature, right? Me too! Let's battle!"]),
		"defeat_line": "TOBIN: Aw, I thought I had you!",
		"after_lines": _lines(["TOBIN: Creatures in the grass change with the time of day.", "TOBIN: I saw a sleepy moth one night!"]),
	})
	_person("bug_catcher", "BugCatcherWes", Vector2i(9, 17), RIGHT, {
		"trainer_class": "Bug Catcher", "trainer_name": "Wes", "sight_range": 3, "prize_base": 16,
		"team_species": _ids([&"squirmle", &"squirmle"]), "team_levels": PackedInt32Array([3, 4]),
		"intro_lines": _lines(["WES: Shh! You'll scare the bugs! ...Fine, battle me instead!"]),
		"defeat_line": "WES: My squirmles! Squashed!",
		"after_lines": _lines(["WES: Bug creatures grow up really fast.", "WES: Mine will be huge someday, you'll see!"]),
	})
	_person("lass", "LassMira", Vector2i(14, 14), LEFT, {
		"trainer_class": "Lass", "trainer_name": "Mira", "sight_range": 4, "prize_base": 20,
		"team_species": _ids([&"puffhog"]), "team_levels": PackedInt32Array([4]),
		"intro_lines": _lines(["MIRA: You look new around here. Let me show you how it's done!"]),
		"defeat_line": "MIRA: Hmph. Not bad for a beginner.",
		"after_lines": _lines(["MIRA: You can hop down ledges, but never climb back up.", "MIRA: It's a quick way back to town."]),
	})
	_person("worker", "Worker", Vector2i(8, 3), DOWN, {
		"lines": _lines(["WORKER: Sorry, kid! The bridge to Larkspur washed out in the storm.", "WORKER: Nobody gets through until we've rebuilt it."]),
	})
	_sign("TrailSign", Vector2i(12, 32), ["BRAMBLE TRAIL", "North: Larkspur Village   South: Fernhollow Town"])
	_sign("ClosedSign", Vector2i(13, 3), ["BRIDGE CLOSED FOR REPAIRS", "The path ahead is under construction."])
	var potion := _instance(OBJECTS + "item_ball.tscn") as WorldItemBall
	potion.name = "ItemPotion"
	potion.item_id = &"potion"
	potion.picked_flag = &"item_bramble_potion"
	_add("Objects", potion, Vector2i(3, 25))
	var capsule := _instance(OBJECTS + "item_ball.tscn") as WorldItemBall
	capsule.name = "ItemCapsule"
	capsule.item_id = &"capsule"
	capsule.count = 2
	capsule.picked_flag = &"item_bramble_capsule"
	_add("Objects", capsule, Vector2i(18, 3))
