class_name EngiGrenadeDef
extends AbilityDef
## Ricochet Grenades numbers: hold to load grenades, release to fire them in a quick burst.
## damage_coefficient and proc_coefficient are per grenade.

@export_group("Charge")
## Grenades loaded the moment the button goes down.
@export_range(1, 20) var min_grenades: int = 1
## Grenades loaded at full charge.
@export_range(1, 20) var max_grenades: int = 8
## Seconds of holding to load max_grenades.
@export_range(0.1, 10.0, 0.05) var charge_time: float = 2.0
## Seconds of holding after which the grenades fire by themselves.
@export_range(0.1, 10.0, 0.05) var auto_fire_time: float = 3.0

@export_group("Burst")
## Seconds the whole burst takes at attack speed 1; grenades are spread evenly over it.
@export_range(0.0, 3.0, 0.05) var fire_duration: float = 0.7
## Widest random angle from the aim line, in degrees.
@export_range(0.0, 30.0, 0.1) var spread_degrees: float = 2.0
## Extra upward angle added to every grenade, in degrees (lobs them).
@export_range(-10.0, 45.0, 0.5) var lob_degrees: float = 0.0

@export_group("Grenade")
## The grenade scene; its root runs grenade.gd.
@export var grenade_scene: PackedScene
## Launch speed in meters per second.
@export_range(5.0, 200.0, 1.0) var speed: float = 40.0
## Meters per second squared pulling it down.
@export_range(0.0, 100.0, 0.5) var gravity: float = 20.0
## Times it bounces off the world; the next world contact after that blows it up. An enemy blows it up at once.
@export_range(0, 10) var max_bounces: int = 2
## Share of speed kept on each bounce (1 = no loss).
@export_range(0.0, 1.0, 0.05) var bounce_keep: float = 0.6
## Seconds before it blows up on its own.
@export_range(0.1, 10.0, 0.1) var fuse: float = 2.0
## Blast radius in meters.
@export_range(0.5, 20.0, 0.1) var blast_radius: float = 3.5
