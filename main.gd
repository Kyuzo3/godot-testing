class_name Main
extends Node3D
## One stage of a run: the stage, the hero, the director, the interactable spawner and the HUD.
## Starts the run, puts the hero at the stage's HeroSpawn, and ends the run when the stage is cleared.

@onready var stage: Stage = $Stage
@onready var hero: Hero = $Hero


func _enter_tree() -> void:
	# Before any child is ready, so the hero registers with a fresh run.
	Run.start_run()


func _ready() -> void:
	var spawn := stage.hero_spawn()
	hero.global_position = spawn.origin
	hero.look_at_angles(rad_to_deg(spawn.basis.get_euler().y), -10.0)
	Run.stage_cleared.connect(_on_stage_cleared)
	Run.set_objective("Find the teleporter")
	Log.info("main", "stage %s started, hero at (%.0f, %.0f, %.0f)" % [stage.name, spawn.origin.x, spawn.origin.y, spawn.origin.z])


func _on_stage_cleared() -> void:
	Run.end_run(true, "stage cleared through the teleporter")
