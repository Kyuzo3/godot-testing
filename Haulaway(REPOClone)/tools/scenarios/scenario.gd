class_name Scenario
extends Node
## Base for scenario scripts: helpers to wait, aim, walk, grab and check results.
## A scenario extends this, writes its steps in run(), and the base quits with 1 if any check failed.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/<name>.gd -Seconds 60
## Scenarios that need exact positions run on the arena: -Scene res://tools/arena/arena_main.tscn

var failures: int = 0


func _ready() -> void:
	await frames(5)
	while Haul.state == Haul.State.NONE:
		await frames(1)
	await run()
	Log.info("scenario", "finished with %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## Override with the scenario's steps.
func run() -> void:
	pass


func main() -> Main:
	return get_tree().current_scene as Main


func player() -> Player:
	return main().player


func level() -> Level:
	return main().level


func step(text: String) -> void:
	Log.info("scenario", "--- %s" % text)


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	Log.info("scenario", "%s: %s" % ["PASS" if ok else "FAIL", what])


func seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Holds an action for `hold` seconds, then releases it.
func press(action: StringName, hold: float = 0.1) -> void:
	Input.action_press(action)
	await seconds(hold)
	Input.action_release(action)


## Waits until `condition` returns true or `timeout` seconds pass. Returns whether it came true.
func wait_until(condition: Callable, timeout: float) -> bool:
	var waited := 0.0
	while not condition.call() and waited < timeout:
		await seconds(0.1)
		waited += 0.1
	return condition.call()


## Walks the player toward `point` (ground distance) with the move keys until within `near` metres.
func walk_to(point: Vector3, near: float = 0.6, timeout: float = 15.0) -> bool:
	var p := player()
	var waited := 0.0
	Input.action_press(&"move_forward")
	while waited < timeout:
		var flat := Vector3(point.x, p.global_position.y, point.z)
		if p.global_position.distance_to(flat) <= near:
			break
		var pitch := p.head.rotation_degrees.x
		var dir := flat - p.global_position
		p.rotation.y = atan2(-dir.x, -dir.z)
		p.head.rotation_degrees.x = pitch
		await frames(1)
		waited += get_physics_process_delta_time()
	Input.action_release(&"move_forward")
	await frames(10)
	var ok := Vector2(p.global_position.x - point.x, p.global_position.z - point.z).length() <= near + 0.3
	Log.info("scenario", "walked to (%.1f, %.1f): %s at %s" % [point.x, point.z, "arrived" if ok else "did not arrive", p.global_position])
	return ok


## Aims at `item` and holds the grab button. Returns whether the beam holds it.
func grab(item: Grabbable) -> bool:
	player().look_toward(item.global_position)
	await frames(2)
	Input.action_press(&"grab")
	await frames(3)
	return player().beam.held == item


func let_go() -> void:
	Input.action_release(&"grab")
	await frames(2)
