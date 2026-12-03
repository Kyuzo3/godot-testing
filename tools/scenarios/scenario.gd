class_name Scenario
extends Node
## Base for scenario scripts: helpers to wait, press buttons, walk the player and check results.
## A scenario extends this, writes its steps in run(), and the base quits with 1 if any check failed.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/<name>.gd -Seconds 60
## Text boxes advance by themselves during scenarios (Dialog.auto_advance).

var failures: int = 0


func _ready() -> void:
	Dialog.auto_advance = true
	await frames(10)
	while World.map == null:
		await frames(1)
	await run()
	Log.info("scenario", "finished with %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## Override with the scenario's steps.
func run() -> void:
	pass


func player() -> Player:
	return World.player


func step(text: String) -> void:
	Log.info("scenario", "--- %s" % text)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	Log.info("scenario", "%s: %s" % ["PASS" if ok else "FAIL", what])


func seconds(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Presses and releases an action, then gives the game a frame to react.
func tap(action: StringName) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)


## Holds a direction until the player has walked `tiles` tiles (or `timeout` seconds pass).
func walk(direction: Vector2i, tiles: int, timeout: float = 10.0) -> int:
	var action: StringName = {Vector2i.UP: &"move_up", Vector2i.DOWN: &"move_down", Vector2i.LEFT: &"move_left", Vector2i.RIGHT: &"move_right"}[direction]
	var counted := [0]
	var counter := func(_cell: Vector2i) -> void: counted[0] += 1
	player().stepped.connect(counter)
	Input.action_press(action)
	var waited := 0.0
	while counted[0] < tiles and waited < timeout:
		await frames(1)
		waited += get_process_delta_time()
	Input.action_release(action)
	player().stepped.disconnect(counter)
	while player().moving:
		await frames(1)
	await frames(2)
	return counted[0]


## Waits until World lets the player act again (after a text box, a battle or a map change).
func wait_free(timeout: float = 10.0) -> bool:
	var waited := 0.0
	while not World.input_free() and waited < timeout:
		await frames(1)
		waited += get_process_delta_time()
	return World.input_free()


## Puts the player on `cell` of the current map facing `facing`.
func place(cell: Vector2i, facing: GridWalker.Facing) -> void:
	player().set_cell(cell)
	player().facing = facing
	await frames(2)
