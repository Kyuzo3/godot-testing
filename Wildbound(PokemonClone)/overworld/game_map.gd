class_name GameMap
extends Node2D
## One map: a town, a route or a building inside. Its tiles are TileMapLayer children painted in the editor;
## the tile set's custom data says what a tile does:
##   blocked (bool)    can't be walked on (walls, trees, water, furniture)
##   grass (bool)      tall grass: wild encounters may start here
##   ledge (int)       0 none, else a Facing + 1: the player hops down it in that direction only
## People, signs and doors are MapObject scenes placed on the grid. Spawn points are Marker2D children
## in group "spawn", named after the spawn ("FromRoute1", "Start").

const TILE := 16

## Name shown when entering the map.
@export var map_name: String = ""
## Wild creatures in this map's grass. The world/ folder defines its type; null for none.
@export var encounters: Resource
## Song or ambience id; the world/ folder decides what plays.
@export var music: StringName = &""

var _layers: Array[TileMapLayer] = []


func _ready() -> void:
	for child in find_children("*", "TileMapLayer", true, false):
		_layers.append(child as TileMapLayer)
	Log.info("map", "%s ready: %d tile layers, size %s tiles, %d objects, %d spawns" % [
		map_name if not map_name.is_empty() else name, _layers.size(), used_rect().size,
		objects().size(), find_children("*", "Marker2D", true, false).size()])


func used_rect() -> Rect2i:
	var rect := Rect2i()
	for layer in _layers:
		rect = rect.merge(layer.get_used_rect()) if rect.has_area() else layer.get_used_rect()
	return rect


func objects() -> Array[MapObject]:
	var found: Array[MapObject] = []
	for node in find_children("*", "", true, false):
		if node is MapObject:
			found.append(node)
	return found


## Objects on `cell`, plus the player if it stands there.
func objects_at(target: Vector2i) -> Array[MapObject]:
	var found: Array[MapObject] = []
	for obj in objects():
		if obj.cell() == target:
			found.append(obj)
	return found


## A custom data value of the topmost tile on `cell` that has it set, or `fallback`.
func tile_data(target: Vector2i, key: String, fallback: Variant) -> Variant:
	for i in range(_layers.size() - 1, -1, -1):
		var data := _layers[i].get_cell_tile_data(target)
		if data != null and data.has_custom_data(key):
			var value: Variant = data.get_custom_data(key)
			if value:
				return value
	return fallback


func has_ground(target: Vector2i) -> bool:
	for layer in _layers:
		if layer.get_cell_source_id(target) != -1:
			return true
	return false


func is_grass(target: Vector2i) -> bool:
	return tile_data(target, "grass", false)


## The Facing a ledge on `target` may be hopped toward, or -1.
func ledge_facing(target: Vector2i) -> int:
	return int(tile_data(target, "ledge", 0)) - 1


## Can't step onto `target`: no ground, a blocking tile, a ledge (hop instead), a blocking object or the player.
func is_blocked(target: Vector2i, mover: Node) -> bool:
	if not has_ground(target) or tile_data(target, "blocked", false) or ledge_facing(target) >= 0:
		return true
	for obj in objects_at(target):
		if obj != mover and obj.blocks_movement:
			return true
	var player := World.player
	return player != null and player != mover and player.cell() == target


func spawn(spawn_name: StringName) -> Marker2D:
	var marker := find_child(String(spawn_name), true, false) as Marker2D
	if marker == null:
		push_error("[map] %s has no spawn %s" % [name, spawn_name])
	return marker
