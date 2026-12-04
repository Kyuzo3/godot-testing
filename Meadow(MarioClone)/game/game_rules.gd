class_name GameRules
extends Resource
## Run-wide rules: lives, the level timer and score values.

@export_group("Run")
## Lives at the start of a new game.
@export_range(1, 9) var start_lives: int = 3
## Level timer at the start of the level, in timer units.
@export_range(50, 999) var level_time: int = 300
## Real seconds per timer unit.
@export_range(0.1, 1.0, 0.05) var time_tick_seconds: float = 0.4
## Gems needed for an extra life.
@export_range(10, 200) var gems_per_life: int = 100

@export_group("Score")
@export var gem_score: int = 200
@export var stomp_score: int = 100
@export var brick_score: int = 50
@export var power_up_score: int = 1000
## Points per timer unit left when the hero reaches the fort.
@export var time_bonus_per_unit: int = 50
## Points for grabbing the goal pole, from the bottom fifth to the top fifth.
@export var pole_scores: PackedInt32Array = [100, 400, 800, 2000, 5000]
