extends Node
## Autoload `Controls`: every input action, in one readable place. Handheld layout:
## a d-pad, A (confirm, talk), B (cancel, hold to run), Start (menu).

const KEYS := {
	&"move_up": [KEY_UP, KEY_W],
	&"move_down": [KEY_DOWN, KEY_S],
	&"move_left": [KEY_LEFT, KEY_A],
	&"move_right": [KEY_RIGHT, KEY_D],
	&"a": [KEY_Z, KEY_SPACE, KEY_ENTER],
	&"b": [KEY_X, KEY_SHIFT, KEY_BACKSPACE],
	&"start": [KEY_ESCAPE, KEY_TAB],
}

const PAD := {
	&"move_up": JOY_BUTTON_DPAD_UP,
	&"move_down": JOY_BUTTON_DPAD_DOWN,
	&"move_left": JOY_BUTTON_DPAD_LEFT,
	&"move_right": JOY_BUTTON_DPAD_RIGHT,
	&"a": JOY_BUTTON_A,
	&"b": JOY_BUTTON_B,
	&"start": JOY_BUTTON_START,
}


func _ready() -> void:
	for action: StringName in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for code: int in KEYS[action]:
			var key := InputEventKey.new()
			key.physical_keycode = code as Key
			InputMap.action_add_event(action, key)
		if PAD.has(action):
			var button := InputEventJoypadButton.new()
			button.button_index = PAD[action]
			InputMap.action_add_event(action, button)
