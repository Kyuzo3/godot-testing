## Runs battles with the real text, menus and animations (not scenario fast mode), pressing A
## through everything, so the animated UI paths run at least once and log no errors.
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/battle_ui_run.gd -Seconds 120
extends Scenario

const TD := "res://battle/test_data/"


func run() -> void:
	var tuning := load("res://battle/battle_tuning.tres") as BattleTuning
	# Quicker than play speed, but every animation still runs.
	tuning.message_hold_seconds = 0.05
	tuning.chars_per_second = 400.0
	Dialog.auto_advance = false
	GameState.rng.seed = 7

	step("animated wild battle: failed catch, a hit taken, a level up with stats shown")
	var mine := _make("t_aqua", 8, ["t_mega", "t_strike"])
	mine.exp = Growth.exp_for_level(mine.species.growth_rate, 9) - 1
	GameState.party.clear()
	GameState.party.append(mine)
	GameState.add_item(&"capsule", 2)
	var foe := _make("t_pup", 3, ["t_strike"])
	var n := [0]
	BattleScene.driver = func(kind: StringName, context: Dictionary) -> Variant:
		if kind == &"action":
			n[0] += 1
			if n[0] == 1:
				BattleRules.forced[&"catch_shake"] = [0, 0, 0, 65535]
				return {"kind": BattleScene.ActionKind.ITEM, "item": &"capsule"}
		return BattleScene.autopilot().call(kind, context)
	var result := await _run_tapping(BattleRequest.wild(foe))
	check(result == Battles.Result.WON and mine.level == 9, "animated wild battle: %s, Lv%d" % [Battles.Result.keys()[result], mine.level])

	step("animated trainer battle: blocked capsule, two foes, prize")
	var team: Array[Creature] = [_make("t_pup", 3, ["t_strike"]), _make("t_flare", 3, ["t_strike"])]
	var req := BattleRequest.trainer("Scout Ana", team, 16)
	req.intro_line = "My creatures are the best!"
	req.defeat_line = "Aww, I lost..."
	n[0] = 0
	result = await _run_tapping(req)
	check(result == Battles.Result.WON, "animated trainer battle: %s" % Battles.Result.keys()[result])

	BattleScene.driver = Callable()
	BattleRules.clear_forced()
	Dialog.auto_advance = true


func _run_tapping(request: BattleRequest) -> Battles.Result:
	var done: Array = [null]
	var runner := func() -> void: done[0] = await Battles.start(request)
	runner.call()
	var waited := 0.0
	while done[0] == null and waited < 50.0:
		await tap(&"a")
		await frames(3)
		waited += 6.0 / 60.0
	return done[0] if done[0] != null else Battles.Result.RAN


func _make(id: String, level: int, move_ids: Array) -> Creature:
	var c := Creature.create(load(TD + "species/" + id + ".tres") as Species, level, GameState.rng)
	c.moves.clear()
	c.move_pp = PackedInt32Array()
	for m: String in move_ids:
		var md := load(TD + "moves/" + m + ".tres") as MoveData
		c.moves.append(md)
		c.move_pp.append(md.pp)
	c.hp = c.max_hp()
	return c
