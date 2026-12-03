class_name CairnguardTuning
extends MonsterTuning
## Cairnguard (the stone golem miniboss): a clap up close and a charged laser at range.
## The clap's hit area is Model/Clap in cairnguard.tscn.

@export_group("Clap")
## Clap: raises both hands (the telegraph), then claps; hits everything in its Clap area.
@export var clap: MonsterAttack

@export_group("Laser")
## Laser: a thin red line tracks the hero during the wind-up, then a blast of blast_radius where it points.
@export var laser: MonsterAttack
## Degrees per second the aiming line turns toward the hero. Lower is easier to sidestep.
@export_range(0.0, 360.0, 1.0) var laser_turn_speed: float = 45.0
## Seconds before firing that the line stops turning, so a late sidestep dodges it.
@export_range(0.0, 3.0, 0.05) var laser_lock_time: float = 0.3
## Width of the aiming line, in meters.
@export_range(0.01, 1.0, 0.01) var laser_width: float = 0.12
