## Builds the test arena maps once: a small field (walls, tall grass, a ledge, a person, a sign, a door)
## and a room behind the door. Run headless; the saved scenes are then edited in the editor like any map.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/arena/build_arena.gd
## (run as a scenario node so autoload names compile)
extends Node

const DIR := "res://tools/arena/"
## Atlas columns: 0 ground, 1 wall, 2 tall grass, 3 ledge facing down, 4 floor.
const COLORS := [Color("78c050"), Color("506048"), Color("2f8a3a"), Color("9a8050"), Color("d8c8a0")]


func _ready() -> void:
	var tileset := _make_tileset()
	ResourceSaver.save(tileset, DIR + "arena_tiles.tres")
	tileset = load(DIR + "arena_tiles.tres")
	_save_field(tileset)
	_save_room(tileset)
	print("arena: built")
	get_tree().quit()


func _make_tileset() -> TileSet:
	var image := Image.create(16 * COLORS.size(), 16, false, Image.FORMAT_RGBA8)
	for i in COLORS.size():
		image.fill_rect(Rect2i(i * 16, 0, 16, 16), COLORS[i])
		if i == 2:
			for x in range(1, 16, 4):
				image.fill_rect(Rect2i(i * 16 + x, 4, 2, 10), Color("1f6a2a"))
		if i == 3:
			image.fill_rect(Rect2i(i * 16, 11, 16, 5), Color("6a5030"))
	var tileset := TileSet.new()
	tileset.tile_size = Vector2i(16, 16)
	tileset.add_custom_data_layer()
	tileset.set_custom_data_layer_name(0, "blocked")
	tileset.set_custom_data_layer_type(0, TYPE_BOOL)
	tileset.add_custom_data_layer()
	tileset.set_custom_data_layer_name(1, "grass")
	tileset.set_custom_data_layer_type(1, TYPE_BOOL)
	tileset.add_custom_data_layer()
	tileset.set_custom_data_layer_name(2, "ledge")
	tileset.set_custom_data_layer_type(2, TYPE_INT)
	var source := TileSetAtlasSource.new()
	source.texture = ImageTexture.create_from_image(image)
	source.texture_region_size = Vector2i(16, 16)
	tileset.add_source(source, 0)
	for i in COLORS.size():
		source.create_tile(Vector2i(i, 0))
	source.get_tile_data(Vector2i(1, 0), 0).set_custom_data("blocked", true)
	source.get_tile_data(Vector2i(2, 0), 0).set_custom_data("grass", true)
	source.get_tile_data(Vector2i(3, 0), 0).set_custom_data("ledge", 1)
	return tileset


func _map(map_name: String, tileset: TileSet) -> Array:
	var map := GameMap.new()
	map.name = map_name.to_pascal_case()
	map.map_name = map_name
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = tileset
	map.add_child(ground)
	ground.owner = map
	return [map, ground]


func _add(map: Node, node: Node2D, cell: Vector2i) -> void:
	node.position = Vector2(cell * 16)
	map.add_child(node)
	node.owner = map


func _spawn(map: Node, spawn_name: String, cell: Vector2i) -> void:
	var marker := Marker2D.new()
	marker.name = spawn_name
	marker.add_to_group(&"spawn", true)
	_add(map, marker, cell)


func _save_field(tileset: TileSet) -> void:
	var parts := _map("Test Field", tileset)
	var map: GameMap = parts[0]
	var ground: TileMapLayer = parts[1]
	for x in 20:
		for y in 16:
			var tile := 0
			if x == 0 or y == 0 or x == 19 or y == 15:
				tile = 1
			elif x >= 12 and x <= 17 and y >= 3 and y <= 7:
				tile = 2
			elif y == 10 and x >= 2 and x <= 8:
				tile = 3
			ground.set_cell(Vector2i(x, y), 0, Vector2i(tile, 0))
	var npc := Npc.new()
	npc.name = "Villager"
	npc.lines = PackedStringArray(["Hi, {player}!", "Tall grass hides wild creatures."])
	npc.facing = GridWalker.Facing.DOWN
	_add(map, npc, Vector2i(5, 4))
	var sign := MapSign.new()
	sign.name = "Sign"
	sign.lines = PackedStringArray(["TEST FIELD"])
	_add(map, sign, Vector2i(8, 4))
	var door := Warp.new()
	door.name = "DoorToRoom"
	door.target_map = DIR + "arena_room.tscn"
	door.target_spawn = &"FromField"
	door.show_in_editor_only = false
	_add(map, door, Vector2i(3, 2))
	_spawn(map, "Start", Vector2i(5, 7))
	_spawn(map, "FromRoom", Vector2i(3, 3))
	_pack(map, DIR + "arena_field.tscn")


func _save_room(tileset: TileSet) -> void:
	var parts := _map("Test Room", tileset)
	var map: GameMap = parts[0]
	var ground: TileMapLayer = parts[1]
	for x in 8:
		for y in 7:
			var wall := x == 0 or y == 0 or x == 7 or (y == 6 and x != 3)
			ground.set_cell(Vector2i(x, y), 0, Vector2i(1 if wall else 4, 0))
	var door := Warp.new()
	door.name = "DoorOut"
	door.target_map = DIR + "arena_field.tscn"
	door.target_spawn = &"FromRoom"
	_add(map, door, Vector2i(3, 6))
	_spawn(map, "FromField", Vector2i(3, 5))
	_pack(map, DIR + "arena_room.tscn")


func _pack(map: Node, path: String) -> void:
	var scene := PackedScene.new()
	var err := scene.pack(map)
	if err != OK:
		push_error("arena: pack failed for %s (%d)" % [path, err])
		return
	ResourceSaver.save(scene, path)
	print("arena: saved %s" % path)
