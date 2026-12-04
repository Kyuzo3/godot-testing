class_name AshwispTuning
extends MonsterTuning
## Ashwisp (the small flying wisp): its burst of hitscan bolts and how it keeps its distance in the air.

@export_group("Attacks")
## Bolts: its core glows while it aims (it turns to track the hero), then it fires `shots` hitscan bolts.
@export var bolts: MonsterAttack

@export_group("Flight")
## Flies away from the hero when closer than this, in meters (flat distance).
@export_range(0.0, 100.0, 0.5) var flee_distance: float = 20.0
## Circles the hero between flee_distance and this; chases when farther, in meters.
@export_range(0.0, 100.0, 0.5) var strafe_distance: float = 30.0
## Seconds before it switches which way it circles.
@export_range(0.2, 20.0, 0.1) var strafe_switch_time: float = 2.5
## Meters above the hero's center it tries to fly at.
@export_range(-5.0, 30.0, 0.5) var hover_height: float = 3.0
## Never flies lower than this above the ground, in meters.
@export_range(0.0, 20.0, 0.5) var ground_clearance: float = 2.0
## Meters ahead it looks for walls to climb over.
@export_range(0.5, 20.0, 0.5) var look_ahead: float = 3.0
