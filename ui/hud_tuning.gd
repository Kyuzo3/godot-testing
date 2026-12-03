class_name HudTuning
extends Resource
## Look and timing of the HUD: damage numbers, bar colors, the interact price.

@export_group("Damage numbers")
## Seconds a damage number stays on screen.
@export_range(0.1, 5.0, 0.05) var number_lifetime: float = 0.9
## Pixels per second a damage number rises.
@export_range(0, 400) var number_rise_speed: float = 70.0
## Random sideways spread of a new number, in pixels.
@export_range(0, 100) var number_spread: float = 18.0
## Font size of a normal hit.
@export_range(8, 96) var number_size: int = 22
## Font size of a critical hit.
@export_range(8, 96) var crit_number_size: int = 32
## Font size of item and damage-over-time hits (proc coefficient 0).
@export_range(8, 96) var minor_number_size: int = 16
## Color of a normal hit.
@export var number_color: Color = Color(1, 1, 1)
## Color of a critical hit.
@export var crit_number_color: Color = Color(1, 0.55, 0.15)
## Color of item and damage-over-time hits.
@export var minor_number_color: Color = Color(0.85, 0.85, 0.75)
## Color of damage the hero takes.
@export var hurt_number_color: Color = Color(1, 0.3, 0.3)

@export_group("Health")
## Below this fraction of max health the bar turns to the low color.
@export_range(0.0, 1.0, 0.01) var low_health_fraction: float = 0.3
## Health bar fill.
@export var health_color: Color = Color(0.35, 0.85, 0.35)
## Health bar fill when low.
@export var low_health_color: Color = Color(0.95, 0.3, 0.25)

@export_group("Prompt")
## Color of the price when the hero can't afford it.
@export var too_expensive_color: Color = Color(1, 0.4, 0.35)
## Color of the price when the hero can afford it.
@export var affordable_color: Color = Color(1, 0.85, 0.3)

@export_group("Items")
## Side of an item icon on the strip, in pixels.
@export_range(16, 128) var item_icon_size: float = 40.0
