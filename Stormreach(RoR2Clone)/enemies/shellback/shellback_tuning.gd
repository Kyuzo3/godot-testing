class_name ShellbackTuning
extends MonsterTuning
## Shellback (the slow melee bug): its headbutt. The hit area is Model/Hitbox in shellback.tscn.

@export_group("Attacks")
## Headbutt: rears back (the telegraph), then lunges into whatever is in its Hitbox.
@export var headbutt: MonsterAttack
## Meters per second it lunges forward when the headbutt lands.
@export_range(0.0, 20.0, 0.5) var lunge_speed: float = 6.0
## Degrees the body rears back during the wind-up.
@export_range(0.0, 60.0, 1.0) var rear_angle: float = 25.0
