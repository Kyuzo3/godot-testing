@tool
class_name WorldGateGuard
extends WorldPerson
## Stops the player at the edge of town until they have a creature (a StoryZone calls stop_player),
## then walks them back a tile.

## What the guard says when stopping the player.
@export_multiline var stop_lines: PackedStringArray = []
## Direction the player is walked back.
@export var push_back: Vector2i = Vector2i.DOWN
## Tiles the player is walked back.
@export_range(1, 4) var push_tiles: int = 1


func stop_player(player: Node) -> void:
	var p := player as Player
	World.busy_count += 1
	Log.info("story", "%s stops the player at %s: no creature yet" % [name, p.cell()])
	face_toward(p.cell())
	p.face_toward(cell())
	await Dialog.say(Array(stop_lines))
	await p.walk_tiles(push_back, push_tiles)
	Log.info("story", "player walked back to %s" % p.cell())
	World.busy_count -= 1
