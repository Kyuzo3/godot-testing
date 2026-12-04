class_name PlayerTuning
extends Resource
## Every number of the player's body, beam and senses.

@export_group("Movement")
## Walking speed in m/s.
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 3.0
## Sprinting speed in m/s.
@export_range(0.5, 15.0, 0.1) var sprint_speed: float = 5.5
## Crouched speed in m/s.
@export_range(0.2, 5.0, 0.1) var crouch_speed: float = 1.5
## How fast the player reaches the wanted speed on the ground (m/s²).
@export_range(1.0, 100.0, 0.5) var acceleration: float = 30.0
## Same in the air.
@export_range(0.0, 100.0, 0.5) var air_acceleration: float = 6.0
## Upward speed of a jump in m/s.
@export_range(0.0, 15.0, 0.1) var jump_velocity: float = 4.9
## Gravity on the player in m/s².
@export_range(1.0, 40.0, 0.1) var gravity: float = 12.0

@export_group("Stamina")
## Full stamina.
@export_range(1.0, 500.0, 1.0) var stamina_max: float = 40.0
## Stamina spent per second of sprinting.
@export_range(0.0, 100.0, 0.5) var sprint_drain: float = 4.0
## Stamina spent by a jump.
@export_range(0.0, 50.0, 0.5) var jump_cost: float = 0.0
## Stamina regained per second when not sprinting.
@export_range(0.0, 100.0, 0.5) var stamina_regen: float = 8.0
## Seconds after sprinting before stamina comes back.
@export_range(0.0, 5.0, 0.1) var stamina_regen_delay: float = 1.0
## After running dry, sprinting comes back when stamina refills to this share.
@export_range(0.0, 1.0, 0.05) var stamina_recover_share: float = 0.2

@export_group("Body")
## Capsule height standing and crouched, in metres.
@export_range(0.5, 3.0, 0.05) var stand_height: float = 1.7
@export_range(0.3, 2.0, 0.05) var crouch_height: float = 1.0
## Eye height below the top of the capsule.
@export_range(0.0, 0.5, 0.01) var eye_below_top: float = 0.12
## Falls shorter than this (metres) do not hurt.
@export_range(0.5, 20.0, 0.1) var fall_safe_height: float = 4.0
## Damage per metre fallen beyond fall_safe_height.
@export_range(0.0, 50.0, 0.5) var fall_damage_per_metre: float = 10.0

@export_group("Grab beam")
## How far the beam reaches, in metres.
@export_range(0.5, 10.0, 0.1) var grab_range: float = 4.0
## Closest and farthest hold distance; the wheel moves between them.
@export_range(0.3, 5.0, 0.05) var hold_min: float = 1.0
@export_range(0.5, 10.0, 0.1) var hold_max: float = 4.0
## Metres per wheel notch.
@export_range(0.05, 1.0, 0.05) var hold_step: float = 0.25
## Mass the beam lifts cleanly (REFERENCE §2.4). Up to 1.5× this it sags and drags; above, push only.
@export_range(0.5, 20.0, 0.1) var lift_capacity: float = 3.6
## Fastest throw (m/s) for items of mass 1 or less; heavier items are capped at this ÷ mass.
@export_range(1.0, 40.0, 0.5) var throw_speed_cap: float = 12.0
## How eagerly the held point follows the hold target (1/s).
@export_range(1.0, 50.0, 0.5) var hold_gain: float = 12.0
## How eagerly the item turns to its held orientation (1/s).
@export_range(1.0, 50.0, 0.5) var hold_turn_gain: float = 10.0
## The beam lets go when the held point is this far from the hold target (stuck behind a wall).
@export_range(0.5, 10.0, 0.1) var break_distance: float = 2.5
## Degrees the item turns per pixel of mouse while R is held.
@export_range(0.05, 2.0, 0.05) var rotate_sensitivity: float = 0.4
## Holding slows the player down: speed × this at the strength limit.
@export_range(0.1, 1.0, 0.05) var heavy_slowdown: float = 0.5

@export_group("Senses and noise")
## Valuables in view within this distance count as discovered.
@export_range(1.0, 40.0, 0.5) var discover_range: float = 15.0
## Distance walked between footstep sounds.
@export_range(0.3, 4.0, 0.05) var step_length: float = 1.6
## Radius monsters hear a step: walking, sprinting. Crouched steps make none.
@export_range(0.0, 30.0, 0.5) var walk_step_noise: float = 2.0
@export_range(0.0, 40.0, 0.5) var sprint_step_noise: float = 5.0
## Radius monsters hear a landing from a jump or fall.
@export_range(0.0, 40.0, 0.5) var landing_noise: float = 10.0
## How far the interact key reaches.
@export_range(0.5, 6.0, 0.1) var interact_range: float = 2.5
