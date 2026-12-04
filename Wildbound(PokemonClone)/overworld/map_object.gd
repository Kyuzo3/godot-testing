@tool
class_name MapObject
extends Node2D
## Anything placed on a map's grid: people, signs, doors, items. Its cell comes from its position
## (place it on a tile in the editor; position is the tile's top-left corner).
## Override interact() for the A button and on_step() for walking onto its cell.

const TILE := 16

## Blocks walking into its cell.
@export var blocks_movement: bool = true


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group(&"map_objects")


func cell() -> Vector2i:
	return Vector2i(floori(position.x / TILE), floori(position.y / TILE))


func set_cell(value: Vector2i) -> void:
	position = Vector2(value * TILE)


## A pressed while the player faces this object. `player` is the Player.
func interact(_player: Node) -> void:
	pass


## The player finished a step onto this object's cell.
func on_step(_player: Node) -> void:
	pass


## True when interact() does something (the player only stops to talk to these).
func can_interact() -> bool:
	return false
