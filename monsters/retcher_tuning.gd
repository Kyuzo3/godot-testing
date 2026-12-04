class_name RetcherTuning
extends MonsterTuning
## Extra numbers of the Retcher (after the reference's Spewer, REFERENCE §6.5): it floats erratically,
## latches onto the player's face and retches on them now and then, knocking held items out.

@export_group("Latch")
## Longest time it stays on the player's face (a hit with any valuable knocks it off sooner).
@export_range(1.0, 60.0, 0.5) var latch_seconds: float = 15.0
## Distance in front of the player's eyes while latched.
@export_range(0.2, 2.0, 0.05) var latch_offset: float = 0.6
## Seconds between retches while latched, random between x and y.
@export var retch_interval: Vector2 = Vector2(3.0, 6.0)
## When it lets go it backs off to this far beyond its own radius from the player's centre.
@export_range(0.2, 3.0, 0.05) var latch_clearance: float = 0.7
## Seconds after letting go before it can latch again.
@export_range(0.0, 60.0, 0.5) var relatch_cooldown: float = 8.0

@export_group("Float")
## Sideways wobble while it moves (m/s).
@export_range(0.0, 5.0, 0.1) var wobble_speed: float = 1.0
## Seconds per wobble back and forth.
@export_range(0.2, 10.0, 0.1) var wobble_period: float = 1.6
## Height of its visual bob (m).
@export_range(0.0, 1.0, 0.01) var bob_height: float = 0.12
