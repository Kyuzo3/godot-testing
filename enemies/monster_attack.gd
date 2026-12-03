class_name MonsterAttack
extends Resource
## One attack of a monster: when it may be used, how long it telegraphs, and what it deals.
## Numbers follow design/REFERENCE.md §5 (monsters) and §6 (the boss).
## Every attack runs wind-up (telegraph) -> active (fires; may last) -> end lag. Its cooldown starts when it starts.
## Fields a given attack does not use stay at their defaults.

## Name used in logs and as the damage source (for example &"headbutt").
@export var id: StringName = &"attack"

@export_group("Damage")
## Times the monster's damage stat (2.0 = a 200% attack). Per tick or per shot when the attack has several.
@export_range(0.0, 50.0, 0.005) var damage_coefficient: float = 1.0
## How strongly the hit triggers on-hit items (1 = full).
@export_range(0.0, 3.0, 0.01) var proc_coefficient: float = 1.0
## Meters per second the victim is pushed away from the hit (and a little up).
@export_range(0.0, 60.0, 0.5) var knockback: float = 0.0

@export_group("When")
## Used only when the target is at least this far, in meters (center to center).
@export_range(0.0, 200.0, 0.5) var range_min: float = 0.0
## Used only when the target is at most this far, in meters (center to center).
@export_range(0.0, 200.0, 0.5) var range_max: float = 3.0
## Needs a clear line of sight to the target to start.
@export var needs_line_of_sight: bool = false
## Used only while the monster's health is below this fraction (1 = always).
@export_range(0.0, 1.0, 0.01) var below_health_fraction: float = 1.0
## Seconds before it can be used again, counted from its start.
@export_range(0.0, 120.0, 0.05) var cooldown: float = 0.0

@export_group("Timing")
## Seconds of telegraph before it fires. The monster glows and turns toward its target.
@export_range(0.0, 10.0, 0.05) var windup: float = 0.5
## Seconds it stays active after firing (a beam, a fist waiting to rise). 0 is instant.
@export_range(0.0, 30.0, 0.05) var active_time: float = 0.0
## Seconds the monster stands still after the attack before it moves or attacks again.
@export_range(0.0, 10.0, 0.05) var end_lag: float = 0.5
## Attack speed shortens wind-up, active time and end lag.
@export var scales_with_attack_speed: bool = true
## Degrees per second the monster turns toward its target while winding up. 0 keeps its facing.
@export_range(0.0, 1440.0, 5.0) var turn_speed: float = 180.0

@export_group("Shots")
## Scene fired by this attack (a projectile, a fist, a turret). Empty for melee.
@export var scene: PackedScene
## Shots or ticks per use.
@export_range(1, 100) var shots: int = 1
## Seconds between shots or ticks.
@export_range(0.0, 5.0, 0.01) var shot_interval: float = 0.0
## Random spread of each shot, in degrees.
@export_range(0.0, 45.0, 0.5) var spread_degrees: float = 0.0
## Projectile speed in meters per second.
@export_range(1.0, 500.0, 0.5) var projectile_speed: float = 40.0
## Seconds a projectile flies before it disappears.
@export_range(0.1, 60.0, 0.1) var projectile_lifetime: float = 5.0
## Radius of the blast where it lands, in meters. 0 hits only what it touches.
@export_range(0.0, 100.0, 0.1) var blast_radius: float = 0.0
