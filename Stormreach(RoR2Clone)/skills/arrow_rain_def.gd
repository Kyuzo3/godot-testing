class_name ArrowRainDef
extends AbilityDef
## Arrow Rain numbers: a hop into the air, an aim mode with a ground reticle, then a zone that
## hits and slows enemies. damage_coefficient and proc_coefficient are per zone hit.

@export_group("Hop")
## Meters the hero rises when the skill starts.
@export_range(0.0, 40.0, 0.5) var hop_height: float = 10.0
## Seconds the rise takes. 0 is instant.
@export_range(0.0, 1.0, 0.01) var hop_time: float = 0.1

@export_group("Aim")
## Farthest point from the camera the zone can be placed, in meters.
@export_range(5.0, 200.0, 1.0) var max_aim_range: float = 60.0
## Seconds in aim mode before the zone is cast by itself.
@export_range(0.1, 10.0, 0.1) var auto_cast_time: float = 2.0
## The ground marker shown while aiming.
@export var reticle_scene: PackedScene

@export_group("Zone")
## The zone scene; its root runs arrow_rain_zone.gd.
@export var zone_scene: PackedScene
## Zone radius in meters.
@export_range(0.5, 30.0, 0.1) var zone_radius: float = 7.5
## Height of the zone above the surface it was cast on, in meters.
@export_range(1.0, 40.0, 0.5) var zone_height: float = 10.0
## Seconds the zone lasts.
@export_range(0.1, 30.0, 0.1) var zone_duration: float = 6.0
## Hits dealt to each enemy inside over the whole zone, evenly spaced (19 over 6 s).
@export_range(1, 200) var hit_count: int = 19
## Move speed taken from enemies inside, in percent.
@export_range(0.0, 100.0, 1.0) var slow_percent: float = 50.0
