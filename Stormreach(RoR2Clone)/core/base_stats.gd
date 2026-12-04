class_name BaseStats
extends Resource
## Level 1 stats of a hero or monster and how they grow per level.
## Items and buffs add on top through Stats.set_modifier.

@export_group("Health")
## Health at level 1.
@export_range(1, 20000) var max_health: float = 100.0
## Health added per level.
@export_range(0, 5000) var max_health_per_level: float = 30.0
## Health regained per second at level 1.
@export_range(0, 50, 0.1) var regen: float = 1.0
## Regen added per level.
@export_range(0, 10, 0.05) var regen_per_level: float = 0.2
## Damage taken is multiplied by 100 / (100 + armor). Negative armor takes more.
@export_range(-100, 500) var armor: float = 0.0
@export_range(0, 50) var armor_per_level: float = 0.0

@export_group("Offense")
## Base damage. Skills deal a multiple of this (a 150% skill deals 1.5x).
@export_range(0, 1000) var damage: float = 12.0
## Damage added per level.
@export_range(0, 200) var damage_per_level: float = 2.4
## Attacks per second multiplier. 1 is normal.
@export_range(0.1, 5.0, 0.05) var attack_speed: float = 1.0
## Chance in percent that a hit is critical.
@export_range(0, 100) var crit_chance: float = 1.0
## Critical hits deal this many times the damage.
@export_range(1, 5, 0.1) var crit_multiplier: float = 2.0

@export_group("Movement")
## Ground speed in meters per second.
@export_range(0, 40, 0.1) var move_speed: float = 7.0
## Number of jumps before touching the ground again.
@export_range(0, 10) var jump_count: int = 1
