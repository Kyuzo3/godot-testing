extends Node
## Autoload `Controls`: every input action, defined in code so they are all in one readable place.
## Keyboard and mouse follow the game we follow; a pad layout is included.

const KEYS := {
	&"move_forward": KEY_W,
	&"move_back": KEY_S,
	&"move_left": KEY_A,
	&"move_right": KEY_D,
	&"jump": KEY_SPACE,
	&"sprint": KEY_CTRL,
	&"utility": KEY_SHIFT,
	&"special": KEY_R,
	&"interact": KEY_E,
	&"use_equipment": KEY_Q,
	&"info": KEY_TAB,
	&"pause": KEY_ESCAPE,
}

const MOUSE := {
	&"primary": MOUSE_BUTTON_LEFT,
	&"secondary": MOUSE_BUTTON_RIGHT,
}

const PAD := {
	&"jump": JOY_BUTTON_A,
	&"sprint": JOY_BUTTON_LEFT_STICK,
	&"secondary": JOY_BUTTON_LEFT_SHOULDER,
	&"utility": JOY_BUTTON_RIGHT_SHOULDER,
	&"special": JOY_BUTTON_Y,
	&"interact": JOY_BUTTON_X,
	&"pause": JOY_BUTTON_START,
}

## Mouse look speed in degrees per pixel.
@export_range(0.01, 1.0, 0.01) var mouse_sensitivity: float = 0.12
## Pad look speed in degrees per second at full stick.
@export_range(10, 720) var pad_look_speed: float = 220.0


func _ready() -> void:
	for action: StringName in KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[action]
		_add(action, key)
	for action: StringName in MOUSE:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE[action]
		_add(action, mouse)
	for action: StringName in PAD:
		var button := InputEventJoypadButton.new()
		button.button_index = PAD[action]
		_add(action, button)
	_add_axis(&"move_left", JOY_AXIS_LEFT_X, -1.0)
	_add_axis(&"move_right", JOY_AXIS_LEFT_X, 1.0)
	_add_axis(&"move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_add_axis(&"move_back", JOY_AXIS_LEFT_Y, 1.0)
	_add_axis(&"look_left", JOY_AXIS_RIGHT_X, -1.0)
	_add_axis(&"look_right", JOY_AXIS_RIGHT_X, 1.0)
	_add_axis(&"look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_add_axis(&"look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_add_axis(&"primary", JOY_AXIS_TRIGGER_RIGHT, 1.0)


func _add(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_add_event(action, event)


func _add_axis(action: StringName, axis: JoyAxis, direction: float) -> void:
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = direction
	_add(action, motion)
