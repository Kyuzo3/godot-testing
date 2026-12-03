## Drives Meadow 1 headless: gem block, sprout, brick, stomp, a run, then the goal and the victory screen.
## Prints PASS or FAIL lines and quits with 1 if any check failed.
extends Node

var _failures: int = 0


func _ready() -> void:
	await _frames(10)
	var main: Main = _main()
	var player: Player = main.player
	var ground := 12.0 * Level.TILE

	_log("stomp")
	var walker := _nearest_walker(main.level, player.global_position)
	_teleport(player, walker.global_position + Vector2(0, -40))
	await _seconds(0.35)
	_check(is_instance_valid(walker) and not walker.is_alive(), "stomp squashed %s" % walker.name)
	_check(player.state == Player.State.PLAY, "hero survived the stomp")

	_log("gem block")
	_teleport(player, Vector2(14 * 16 + 8, ground))
	await _jump(0.3)
	await _seconds(0.6)
	_check(Game.gems == 1, "gem block gave a gem (gems %d)" % Game.gems)

	_log("power block and sprout")
	_teleport(player, Vector2(21 * 16 + 8, ground))
	await _jump(0.3)
	await _seconds(1.0)
	var sprout := _find(main.level, Sprout) as Sprout
	_check(sprout != null, "power block grew a sprout")
	if sprout != null:
		_teleport(player, sprout.global_position + Vector2(0, 6))
		await _seconds(0.2)
	_check(player.is_big, "hero is big after the sprout")

	_log("brick")
	var bricks_before := _count_bricks(main.level)
	_teleport(player, Vector2(19 * 16 + 8, ground))
	await _jump(0.3)
	await _seconds(0.6)
	_check(_count_bricks(main.level) == bricks_before - 1, "big hero broke a brick (%d -> %d)" % [bricks_before, _count_bricks(main.level)])

	_log("run right for 5 seconds")
	Input.action_press("move_right")
	Input.action_press("run")
	for i in 10:
		await _jump(0.25)
		await _seconds(0.25)
		Log.info("scenario", "run: x %.0f, state %s, big %s" % [player.global_position.x, Player.State.keys()[player.state], player.is_big])
		if player.state != Player.State.PLAY:
			break
	Input.action_release("run")

	main = _main()
	player = main.player
	if player.state == Player.State.DEAD:
		_log("hero died during the run, waiting for the reload")
		await _seconds(3.5)
		main = _main()
		player = main.player

	_log("goal")
	var pole: GoalPole = main.level.pole
	_teleport(player, Vector2(pole.global_position.x - 30, pole.top_y + 40))
	Input.action_press("move_right")
	var waited := 0.0
	while main.phase != Main.Phase.VICTORY and waited < 20.0:
		await _seconds(0.5)
		waited += 0.5
	Input.action_release("move_right")
	_check(main.phase == Main.Phase.VICTORY, "victory screen after %.1f s, score %d" % [waited, Game.score])

	Log.info("scenario", "finished with %d failures" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


func _main() -> Main:
	return get_tree().current_scene as Main


func _teleport(player: Player, feet: Vector2) -> void:
	player.global_position = feet
	player.velocity = Vector2.ZERO
	Log.info("scenario", "teleport hero to (%.0f, %.0f)" % [feet.x, feet.y])


func _jump(hold: float) -> void:
	Input.action_press("jump")
	await _seconds(hold)
	Input.action_release("jump")


func _seconds(s: float) -> void:
	await get_tree().create_timer(s, true, true).timeout


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _find(root: Node, type: Variant) -> Node:
	for child in root.find_children("*", "", true, false):
		if is_instance_of(child, type):
			return child
	return null


func _count_bricks(level: Level) -> int:
	var n := 0
	for child in level.find_children("*", "", true, false):
		if child is Block and (child as Block).kind == Block.Kind.BRICK and not child.is_queued_for_deletion():
			n += 1
	return n


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failures += 1
	Log.info("scenario", "%s: %s" % ["PASS" if ok else "FAIL", what])


func _log(step: String) -> void:
	Log.info("scenario", "--- %s" % step)


func _nearest_walker(level: Level, from: Vector2) -> Walker:
	var best: Walker = null
	for node in level.find_children("*", "", true, false):
		var walker := node as Walker
		if walker != null and (best == null or walker.global_position.distance_to(from) < best.global_position.distance_to(from)):
			best = walker
	return best
