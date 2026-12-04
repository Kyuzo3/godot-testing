class_name EngiMineDef
extends AbilityDef
## Tripwire Mines numbers: a thrown mine that sticks to the ground, arms in two stages and blows up
## when an enemy comes in range. damage_coefficient is the fully armed blast.

@export_group("Throw")
## The mine scene; its root runs mine.gd.
@export var mine_scene: PackedScene
## Throw speed along the aim line, in meters per second.
@export_range(1.0, 100.0, 0.5) var throw_speed: float = 25.0
## Extra upward speed so the throw arcs, in meters per second.
@export_range(0.0, 30.0, 0.5) var throw_lift: float = 4.0
## Meters per second squared pulling it down in flight.
@export_range(0.0, 100.0, 0.5) var gravity: float = 25.0
## Seconds in flight before it gives up and drops where it is.
@export_range(0.5, 10.0, 0.1) var flight_timeout: float = 3.0
## Mines out at once; placing one more removes the oldest.
@export_range(1, 20) var max_active: int = 4

@export_group("Arming")
## Seconds after landing before the mine is weakly armed (it can go off at weak_coefficient).
@export_range(0.0, 10.0, 0.05) var weak_arm_time: float = 0.5
## Seconds after landing before it is fully armed (damage_coefficient, the wider trigger).
@export_range(0.0, 20.0, 0.05) var full_arm_time: float = 3.0
## Damage multiple of a weakly armed blast (3 = 300%).
@export_range(0.0, 50.0, 0.05) var weak_coefficient: float = 3.0
## Trigger radius while weakly armed, in meters.
@export_range(0.5, 20.0, 0.1) var weak_trigger_radius: float = 3.0
## Trigger radius once fully armed, in meters.
@export_range(0.5, 30.0, 0.1) var full_trigger_radius: float = 7.5
## Blast radius in meters; enemies inside it are hit when the mine goes off.
@export_range(0.5, 30.0, 0.1) var blast_radius: float = 8.0
