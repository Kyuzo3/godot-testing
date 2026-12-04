class_name GlaiveDef
extends AbilityDef
## Laser Glaive numbers: a seeking disc thrown at the tracked target that bounces between enemies.
## damage_coefficient is the first hit; each bounce multiplies the last hit's damage.

@export_group("Throw")
## The flying disc; its root runs glaive_projectile.gd.
@export var glaive_scene: PackedScene
## Seconds between the press and the disc leaving the hand.
@export_range(0.0, 2.0, 0.01) var windup: float = 0.25
## Meters per second the disc flies.
@export_range(5.0, 300.0, 1.0) var speed: float = 60.0
## Seconds one leg may last before the disc gives up (a target it can't catch).
@export_range(0.5, 10.0, 0.1) var leg_timeout: float = 3.0

@export_group("Bounce")
## Bounces after the first hit. 6 means 7 hits at most.
@export_range(0, 20) var max_bounces: int = 6
## Meters from the last victim in which the next target is looked for.
@export_range(1.0, 100.0, 0.5) var bounce_range: float = 35.0
## Each bounce deals this many times the previous hit (1.1 = +10% per bounce, compounding).
@export_range(0.5, 3.0, 0.01) var bounce_damage_multiplier: float = 1.1
## When on, the disc may go back to an enemy it hit before (never the one it just hit).
## When off, every hit is on a new enemy and the chain ends when none is left.
@export var can_return_to_earlier_targets: bool = true
