class_name ScalefangTuning
extends MonsterTuning
## Scalefang (the lizard): a close bite and a fireball at range. The bite's hit area is Model/Hitbox
## in scalefang.tscn; the fireball is fireball.tscn, fired from Model/Mouth.

@export_group("Attacks")
## Bite: rears its head back (the telegraph), then snaps whatever is in its Hitbox.
@export var bite: MonsterAttack
## Fireball: its mouth glows while it charges, then a straight shot at where the hero was.
@export var fireball: MonsterAttack
## Degrees the head and body rear back while winding up.
@export_range(0.0, 60.0, 1.0) var rear_angle: float = 20.0
