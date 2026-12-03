class_name BlinkDef
extends AbilityDef
## Blink numbers: a very fast dash along the camera direction, up and down included.

@export_group("Dash")
## Dash speed as a multiple of the user's move speed.
@export_range(1.0, 50.0, 0.5) var speed_multiplier: float = 14.0
## Seconds the dash lasts. Distance = move speed x speed_multiplier x duration (about 20 m at base).
@export_range(0.02, 1.0, 0.01) var duration: float = 0.2
## Hide the hero's model while dashing.
@export var hide_model: bool = true
