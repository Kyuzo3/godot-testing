extends Node
## Run state that survives level reloads: score, gems, lives and the level timer.
## Also registers the input actions, so keys live in one place.

signal score_changed(score: int)
signal gems_changed(gems: int)
signal lives_changed(lives: int)
signal time_changed(time_left: int)
signal time_up

const RULES: GameRules = preload("res://game/game_rules.tres")

var score: int = 0
var gems: int = 0
var lives: int = 0
var time_left: int = 0
var timer_running: bool = false
var _tick_accum: float = 0.0


func _ready() -> void:
	_setup_input()
	new_game()


func new_game() -> void:
	score = 0
	gems = 0
	lives = RULES.start_lives
	Log.info("game", "new game: %d lives" % lives)


func start_level() -> void:
	time_left = RULES.level_time
	_tick_accum = 0.0
	timer_running = true
	Log.info("game", "level start: time %d, score %d, gems %d, lives %d" % [time_left, score, gems, lives])
	score_changed.emit(score)
	gems_changed.emit(gems)
	lives_changed.emit(lives)
	time_changed.emit(time_left)


func stop_timer(reason: String) -> void:
	if timer_running:
		timer_running = false
		Log.info("game", "timer stopped at %d: %s" % [time_left, reason])


func _process(delta: float) -> void:
	if not timer_running:
		return
	_tick_accum += delta
	while timer_running and _tick_accum >= RULES.time_tick_seconds:
		_tick_accum -= RULES.time_tick_seconds
		time_left -= 1
		time_changed.emit(time_left)
		if time_left <= 0:
			timer_running = false
			Log.info("game", "time up")
			time_up.emit()


func add_score(points: int, reason: String) -> void:
	score += points
	Log.info("score", "+%d for %s, total %d" % [points, reason, score])
	score_changed.emit(score)


func add_gem() -> void:
	gems += 1
	Log.info("game", "gem collected: %d" % gems)
	add_score(RULES.gem_score, "gem")
	if gems >= RULES.gems_per_life:
		gems -= RULES.gems_per_life
		add_life("%d gems" % RULES.gems_per_life)
	gems_changed.emit(gems)


func add_life(reason: String) -> void:
	lives += 1
	Log.info("game", "extra life for %s: %d lives" % [reason, lives])
	lives_changed.emit(lives)


## Takes a life. Returns true while lives remain.
func lose_life() -> bool:
	lives -= 1
	Log.info("game", "life lost: %d left" % lives)
	lives_changed.emit(lives)
	return lives > 0


## Converts one timer unit into bonus score. Returns false when no time is left.
func drain_time_bonus() -> bool:
	if time_left <= 0:
		return false
	time_left -= 1
	score += RULES.time_bonus_per_unit
	time_changed.emit(time_left)
	score_changed.emit(score)
	return true


func _setup_input() -> void:
	_add_action("move_left", [KEY_LEFT, KEY_A], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_action("move_right", [KEY_RIGHT, KEY_D], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_add_action("jump", [KEY_SPACE, KEY_Z, KEY_W, KEY_UP, KEY_K], [JOY_BUTTON_A])
	_add_action("run", [KEY_SHIFT, KEY_X, KEY_J], [JOY_BUTTON_X])
	_add_action("confirm", [KEY_ENTER, KEY_SPACE], [JOY_BUTTON_START, JOY_BUTTON_A])


func _add_action(action: StringName, keys: Array, buttons: Array, axis: JoyAxis = JOY_AXIS_INVALID, axis_value: float = 0.0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.3)
	for key: Key in keys:
		var key_event := InputEventKey.new()
		key_event.physical_keycode = key
		InputMap.action_add_event(action, key_event)
	for button: JoyButton in buttons:
		var button_event := InputEventJoypadButton.new()
		button_event.button_index = button
		InputMap.action_add_event(action, button_event)
	if axis != JOY_AXIS_INVALID:
		var axis_event := InputEventJoypadMotion.new()
		axis_event.axis = axis
		axis_event.axis_value = axis_value
		InputMap.action_add_event(action, axis_event)
