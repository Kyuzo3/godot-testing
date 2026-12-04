@tool
class_name Warp
extends MapObject
## A door or a map edge: stepping on it moves the player to a spawn on another map.

## The map scene to go to.
@export_file("*.tscn") var target_map: String = ""
## Name of the spawn marker there.
@export var target_spawn: StringName = &""
## Hidden in game (a map edge); shown as a door mat in the editor.
@export var show_in_editor_only: bool = true


func _ready() -> void:
	super()
	blocks_movement = false


func on_step(_player: Node) -> void:
	if target_map.is_empty():
		push_error("[warp] %s has no target map" % name)
		return
	Log.info("warp", "%s: to %s at %s" % [name, target_map.get_file(), target_spawn])
	World.go_to(target_map, target_spawn)


func _draw() -> void:
	if Engine.is_editor_hint() or not show_in_editor_only:
		draw_rect(Rect2(1, 1, 14, 14), Color(0.9, 0.3, 0.9, 0.5), false, 1.0)
