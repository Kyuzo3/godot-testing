@tool
class_name Lamp
extends Node3D
## A light fitting: a glowing Shade and an OmniLight3D. Group "level_lights".
## When the final extraction starts (Haul.all_extracted) the level's Blackout turns it off,
## unless it is an emergency light, which stays on.

## Colour of the light: warm for old bulbs, cold for fluorescent tubes and moonlight.
@export var light_color: Color = Color(1.0, 0.72, 0.45):
	set(value):
		light_color = value
		_apply()
## Brightness.
@export_range(0.0, 8.0, 0.05) var energy: float = 1.2:
	set(value):
		energy = value
		_apply()
## Reach in metres.
@export_range(0.5, 40.0, 0.5) var light_range: float = 7.0:
	set(value):
		light_range = value
		_apply()
## Casts shadows. Keep it on for most lamps; it is what makes the dark pools.
@export var shadows: bool = true:
	set(value):
		shadows = value
		_apply()
## Stays lit during the final extraction (exit signs, emergency lamps).
@export var emergency: bool = false
## Flickers now and then, like a failing bulb.
@export var flicker: bool = false
## Mean seconds between flickers.
@export_range(0.2, 30.0, 0.1) var flicker_interval: float = 4.0

var _off: bool = false
var _next_flicker: float = 0.0


func _ready() -> void:
	add_to_group(&"level_lights")
	_apply()
	_next_flicker = randf_range(0.5, flicker_interval * 2.0)


func _apply() -> void:
	var light := get_node_or_null(^"Light") as OmniLight3D
	if light == null:
		return
	light.light_color = light_color
	light.light_energy = 0.0 if _off else energy
	light.omni_range = light_range
	light.shadow_enabled = shadows
	var shade := get_node_or_null(^"Shade") as GeometryInstance3D
	if shade != null:
		var glow := StandardMaterial3D.new()
		glow.albedo_color = light_color
		glow.emission_enabled = not _off
		glow.emission = light_color
		glow.emission_energy_multiplier = 1.5
		shade.material_override = glow


## Turns the lamp off for good (final extraction). Emergency lamps ignore it.
func black_out() -> bool:
	if emergency or _off:
		return false
	_off = true
	_apply()
	return true


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not flicker or _off:
		return
	_next_flicker -= delta
	if _next_flicker > 0.0:
		return
	_next_flicker = randf_range(0.3, flicker_interval * 2.0)
	var light := $Light as OmniLight3D
	light.light_energy = energy * randf_range(0.05, 0.4)
	await get_tree().create_timer(randf_range(0.04, 0.2)).timeout
	if not _off:
		light.light_energy = energy
