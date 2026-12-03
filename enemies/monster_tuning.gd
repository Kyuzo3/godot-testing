class_name MonsterTuning
extends Resource
## How a monster moves, thinks and dies. Each monster extends this with its own named attacks.

@export_group("Movement")
## Meters per second squared it speeds up and slows down by. Top speed is the move_speed stat.
@export_range(1.0, 200.0, 1.0) var acceleration: float = 40.0
## Degrees per second it turns toward where it is going.
@export_range(30.0, 1440.0, 10.0) var turn_speed: float = 360.0
## It stops walking when its target is this close, in meters (center to center).
@export_range(0.0, 50.0, 0.1) var stop_distance: float = 1.5
## Meters per second squared pulling a ground monster down.
@export_range(0.0, 100.0, 1.0) var gravity: float = 30.0

@export_group("Thinking")
## An unaware monster (stage-start spawns) notices the hero within this many meters with a clear line of
## sight, or when it is hit. Continuous and boss spawns start aware.
@export_range(0.0, 200.0, 1.0) var awareness_range: float = 30.0
## Seconds between attack decisions. Lower reacts faster and costs more.
@export_range(0.05, 1.0, 0.01) var think_interval: float = 0.15
## Seconds between path updates toward the target.
@export_range(0.05, 2.0, 0.05) var repath_interval: float = 0.25

@export_group("Death")
## Seconds the death visual plays before the monster is removed.
@export_range(0.0, 5.0, 0.05) var death_time: float = 0.6
