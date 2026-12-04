class_name Main
extends Node2D
## Holds the current map, the player and the camera, and starts the game on the first map.

## The map and spawn a new game starts on.
@export_file("*.tscn") var start_map: String = ""
@export var start_spawn: StringName = &"Start"

@onready var player: Player = $Player
@onready var map_holder: Node2D = $MapHolder
@onready var camera: Camera2D = $Player/Camera2D


func _ready() -> void:
	World.setup(map_holder, player, camera)
	GameState.new_game()
	if start_map.is_empty():
		push_error("[main] no start map set")
		return
	Log.info("main", "new game on %s at %s" % [start_map.get_file(), start_spawn])
	await World.go_to(start_map, start_spawn, false)
