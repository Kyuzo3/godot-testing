class_name Scenario
extends Node
## Base for scenario scripts: helpers to wait, press actions, aim, spawn test targets and check results.
## A scenario extends this, writes its steps in run(), and the base quits with 1 if any check failed.
##   powershell -File .claude/scripts/play.ps1 -Scenario res://tools/scenarios/<name>.gd -Seconds 60

const DUMMY_SCENE := preload("res://tools/arena/target_dummy.tscn")

var failures: int = 0


func _ready() -> void:
	await frames(10)
	await run()
	Log.info("scenario", "finished with %d failures" % failures)
	get_tree().quit(1 if failures > 0 else 0)


## Override with the scenario's steps.
func run() -> void:
	pass


func main() -> Main:
	return get_tree().current_scene as Main


func hero() -> Hero:
	return main().hero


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


## Puts a standing target at `position` and returns it.
func spawn_dummy(position: Vector3, health: float = 200.0) -> TargetDummy:
	var dummy := DUMMY_SCENE.instantiate() as TargetDummy
	main().add_child(dummy)
	dummy.global_position = position
	if health != dummy.max_health():
		dummy.stats.set_modifier(&"scenario", Stats.MAX_HEALTH, health - dummy.max_health())
		dummy.health = dummy.max_health()
	Log.info("scenario", "dummy spawned at (%.0f, %.0f, %.0f) with %.0f health" % [position.x, position.y, position.z, dummy.health])
	return dummy
