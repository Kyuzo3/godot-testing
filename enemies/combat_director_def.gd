class_name CombatDirectorDef
extends Resource
## One continuous director: how fast it earns credits and how it paces its waves (REFERENCE.md §4c).
## It tries to spawn when its timer fires. A success waits the short wave interval, a failure (cannot
## afford, cap reached, wave full) waits the long interval between waves.

## Name used in logs.
@export var display_name: String = "fast"
## Credits per second = this x (1 + 0.4 x difficulty) x (players + 1) / 2.
@export_range(0.0, 10.0, 0.05) var credit_multiplier: float = 0.75
## Credits it starts with.
@export_range(0.0, 2000.0, 1.0) var initial_credits: float = 0.0
## Monster rewards: xp = difficulty x cost x this, gold = 2 x that.
@export_range(0.0, 1.0, 0.001) var reward_multiplier: float = 0.2

@export_group("Waves")
## Shortest seconds between two spawns of the same wave.
@export_range(0.0, 10.0, 0.05) var wave_interval_min: float = 0.1
## Longest seconds between two spawns of the same wave.
@export_range(0.0, 10.0, 0.05) var wave_interval_max: float = 1.0
## Shortest seconds before trying again after a wave ends or a try fails.
@export_range(0.0, 120.0, 0.5) var between_waves_min: float = 4.5
## Longest seconds before trying again after a wave ends or a try fails.
@export_range(0.0, 120.0, 0.5) var between_waves_max: float = 9.0
## A wave ends after this many spawns.
@export_range(1, 50) var max_spawns_per_wave: int = 5
