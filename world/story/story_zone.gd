@tool
class_name StoryZone
extends Node2D
## A rectangle of tiles that starts a story scene when the player walks into it: it calls `method` on
## the `target` node (with the player) when the flags allow. WorldRuntime checks zones first on each step.
## Place it on a tile like any map object; it shows as an orange box in the editor only.

## Size in tiles, from this node's tile.
@export var size_tiles: Vector2i = Vector2i.ONE:
	set(value):
		size_tiles = value
		queue_redraw()
## Fires only once this story flag is set (empty: no need).
@export var require_flag: StringName = &""
## Never fires once this story flag is set (empty: fires every time).
@export var skip_flag: StringName = &""
## The node whose method runs (a person on this map).
@export var target: NodePath
## Method called on the target as method(player); it should raise World.busy_count while it runs.
@export var method: StringName = &""


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"story_zones")


func first_cell() -> Vector2i:
	return Vector2i(floori(position.x / GameMap.TILE), floori(position.y / GameMap.TILE))


func contains(c: Vector2i) -> bool:
	return Rect2i(first_cell(), size_tiles).has_point(c)


func wants(c: Vector2i) -> bool:
	if not contains(c):
		return false
	if not require_flag.is_empty() and not GameState.flag(require_flag):
		Log.info("story", "zone %s at %s: waits for %s" % [name, c, require_flag])
		return false
	if not skip_flag.is_empty() and GameState.flag(skip_flag):
		return false
	var node := get_node_or_null(target)
	if node == null or not node.has_method(method):
		push_error("[story] zone %s: target %s has no method %s" % [name, target, method])
		return false
	return true


func fire(player: Node) -> void:
	Log.info("story", "zone %s at %s: %s.%s" % [name, (player as GridWalker).cell(), target, method])
	await get_node(target).call(method, player)


func _draw() -> void:
	if Engine.is_editor_hint():
		draw_rect(Rect2(Vector2.ZERO, Vector2(size_tiles * GameMap.TILE)), Color(1, 0.6, 0.1, 0.8), false, 1.0)
