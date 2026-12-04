class_name EngiDomeDef
extends AbilityDef
## Ward Dome numbers: a dome placed on the ground that stops every enemy shot and hit coming into it.

## The dome scene; its root runs dome.gd.
@export var dome_scene: PackedScene
## Farthest flat distance from the user the dome can be placed, in meters.
@export_range(0.0, 60.0, 0.5) var place_range: float = 12.0
## Dome radius in meters.
@export_range(1.0, 40.0, 0.5) var radius: float = 10.0
## Seconds the dome lasts.
@export_range(0.5, 60.0, 0.5) var duration: float = 15.0
## Seconds before the end that the dome flashes as a warning.
@export_range(0.0, 10.0, 0.1) var warn_time: float = 2.0
## Domes out at once; placing one more removes the oldest.
@export_range(1, 5) var max_active: int = 1
