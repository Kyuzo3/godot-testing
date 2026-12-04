class_name PlayerTuning
extends Resource
## Everything about how the hero moves and feels. Speeds are in pixels per second (a tile is 16 pixels).

@export_group("Body")
## Body height after collecting a sprout. The small body is the Shape node in player.tscn.
@export_range(14, 48) var big_height: float = 26.0

@export_group("Ground")
## Top speed while walking.
@export_range(20, 300) var walk_speed: float = 90.0
## Top speed while holding run.
@export_range(20, 400) var run_speed: float = 150.0
## How fast the hero speeds up on the ground.
@export_range(50, 2000) var ground_accel: float = 380.0
## How fast the hero slows down with no input on the ground.
@export_range(50, 2000) var ground_decel: float = 420.0
## How fast the hero turns around when pressing the other way on the ground.
@export_range(50, 3000) var skid_decel: float = 900.0

@export_group("Air")
## Steering in the air.
@export_range(0, 2000) var air_accel: float = 260.0
## Gravity while falling or after letting go of jump.
@export_range(100, 4000) var gravity: float = 1400.0
## Gravity while rising with jump held. Lower means higher jumps when holding.
@export_range(100, 4000) var jump_hold_gravity: float = 560.0
## Fastest fall speed.
@export_range(100, 1000) var max_fall_speed: float = 420.0

@export_group("Jump")
## Jump speed from standing.
@export_range(100, 800) var jump_velocity: float = 290.0
## Extra jump speed at full run speed.
@export_range(0, 300) var run_jump_bonus: float = 40.0
## Seconds after walking off a ledge when jump still works.
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.08
## Seconds a jump press is remembered before landing.
@export_range(0.0, 0.3, 0.01) var jump_buffer: float = 0.1

@export_group("Combat")
## How many pixels the feet may already be inside an enemy's hitbox and still count as a stomp.
## Higher is more forgiving.
@export_range(0.0, 16.0, 0.5) var stomp_tolerance: float = 8.0
## Bounce after stomping an enemy.
@export_range(50, 600) var stomp_bounce: float = 220.0
## Bounce after stomping an enemy with jump held.
@export_range(50, 800) var stomp_bounce_held: float = 320.0
## Seconds of safety after being hurt.
@export_range(0.0, 5.0, 0.1) var invulnerable_time: float = 1.6
## Upward pop when the hero dies.
@export_range(0, 800) var death_pop: float = 320.0

@export_group("Goal")
## Slide speed down the goal pole.
@export_range(20, 400) var pole_slide_speed: float = 140.0
## Walk speed from the pole to the fort.
@export_range(20, 300) var fort_walk_speed: float = 70.0
