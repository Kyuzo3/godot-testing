class_name Main
extends Node3D
## One level: instances the level scene, puts the player in the truck and starts Haul.
## Other systems (monsters, HUD, valuable spawner) are children of Main and listen to Haul.

## The level to play.
@export var level_scene: PackedScene

var level: Level
@onready var player: Player = $Player


func _ready() -> void:
	if level_scene == null:
		push_error("[main] no level_scene set")
		return
	level = level_scene.instantiate() as Level
	level.name = "Level"
	add_child(level)
	move_child(level, 0)
	var spawn := level.truck().player_spawn() if level.truck() != null else null
	if spawn == null:
		push_error("[main] level has no Truck with a PlayerSpawn")
	else:
		player.global_position = spawn.global_position
		player.rotation.y = spawn.global_rotation.y
	# Valuables and points finish their _ready this frame; start the level on the next one.
	await get_tree().process_frame
	Haul.start_level(level.rules, level.extraction_points())
	Log.info("main", "level %s started, player at %s" % [level.name, player.global_position])
