class_name WardenTuning
extends MonsterTuning
## Extra numbers of the Warden (after the reference's Huntsman, REFERENCE §6.5): blind, sharp ears,
## fires at a noise it hears in a clear line, otherwise walks over and listens.

@export_group("Gun")
## It fires at noises within this distance in a clear line; farther ones it walks to.
@export_range(0.0, 50.0, 0.5) var shoot_range: float = 12.0
## Aiming time before the shot, random between x and y seconds.
@export var aim_seconds: Vector2 = Vector2(0.25, 1.0)
## It aims this high above the noise (a footstep is at the feet).
@export_range(0.0, 2.0, 0.05) var aim_height: float = 0.9
## After this many shots it leaves the area for a while.
@export_range(1, 20) var shots_before_leave: int = 4
## How long it stays away and deaf after leaving.
@export_range(0.0, 120.0, 1.0) var leave_seconds: float = 25.0
## How far it walks away when it leaves.
@export_range(1.0, 60.0, 1.0) var leave_distance: float = 20.0
