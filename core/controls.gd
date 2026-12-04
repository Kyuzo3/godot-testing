extends Node
## Autoload `Controls`: every input action, defined in code so they are all in one readable place.

const KEYS := {
	&"move_forward": KEY_W,
	&"move_back": KEY_S,
	&"move_left": KEY_A,
	&"move_right": KEY_D,
	&"jump": KEY_SPACE,
	&"sprint": KEY_SHIFT,
	&"crouch": KEY_CTRL,
	&"interact": KEY_E,
	&"rotate_item": KEY_R,
	&"map": KEY_TAB,
	&"pause": KEY_ESCAPE,
}

const MOUSE := {
	&"grab": MOUSE_BUTTON_LEFT,
	&"grab_farther": MOUSE_BUTTON_WHEEL_UP,
	&"grab_nearer": MOUSE_BUTTON_WHEEL_DOWN,
}

## Mouse look speed in degrees per pixel.
@export_range(0.01, 1.0, 0.01) var mouse_sensitivity: float = 0.12


func _ready() -> void:
	for action: StringName in KEYS:
		var key := InputEventKey.new()
		key.physical_keycode = KEYS[action]
		_add(action, key)
	for action: StringName in MOUSE:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE[action]
		_add(action, mouse)


func _add(action: StringName, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	InputMap.action_add_event(action, event)
