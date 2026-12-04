class_name HeroTuning
extends Resource
## How the hero moves and how the camera follows. Health, damage and speed are in BaseStats.

@export_group("Ground")
## Seconds to reach full speed from standing.
@export_range(0.0, 1.0, 0.01) var time_to_full_speed: float = 0.08
## Seconds to stop from full speed with no input.
@export_range(0.0, 1.0, 0.01) var time_to_stop: float = 0.06
## Sprint speed as a multiple of move speed.
@export_range(1.0, 3.0, 0.01) var sprint_multiplier: float = 1.45
## Sprinting stops if the move direction is more than this many degrees from where the camera faces.
@export_range(0, 180) var sprint_max_angle: float = 60.0

@export_group("Air")
## Height of a full jump in meters.
@export_range(0.1, 20.0, 0.05) var jump_height: float = 3.75
## Seconds to reach the top of a jump.
@export_range(0.1, 2.0, 0.01) var time_to_apex: float = 0.5
## Falling gravity as a multiple of rising gravity. Above 1 falls faster than it rises.
@export_range(0.5, 4.0, 0.05) var fall_gravity_multiplier: float = 1.0
## Fastest fall in meters per second.
@export_range(5, 200) var max_fall_speed: float = 60.0
## Seconds to reach full speed in the air.
@export_range(0.0, 2.0, 0.01) var air_time_to_full_speed: float = 0.25
## Below this height (meters) the hero is put back on the last ground it stood on.
@export_range(-1000, 0) var kill_height: float = -60.0

@export_group("Tracking")
## Farthest an enemy can be and still be tracked for auto-aim, in meters.
@export_range(5, 200) var track_range: float = 60.0
## Widest angle from the crosshair, in degrees, at which an enemy can be tracked.
@export_range(1, 90) var track_angle: float = 20.0

@export_group("Facing")
## Seconds the body keeps facing the crosshair after using a skill.
@export_range(0.0, 5.0, 0.1) var face_aim_after_skill: float = 1.0
## Degrees per second the body turns toward where it faces.
@export_range(90, 3600) var turn_speed: float = 900.0

@export_group("Camera")
## Distance behind the hero in meters.
@export_range(1.0, 15.0, 0.1) var camera_distance: float = 5.0
## Sideways shift so the hero is not under the crosshair, in meters.
@export_range(-3.0, 3.0, 0.05) var shoulder_offset: float = 0.8
## Height of the camera pivot above the feet.
@export_range(0.0, 5.0, 0.05) var pivot_height: float = 1.7
@export_range(30, 120) var field_of_view: float = 70.0
## Field of view added while sprinting.
@export_range(0, 30) var sprint_fov_boost: float = 8.0
@export_range(-89, 0) var pitch_min: float = -75.0
@export_range(0, 89) var pitch_max: float = 70.0
