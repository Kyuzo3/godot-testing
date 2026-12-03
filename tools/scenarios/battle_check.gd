## The battle's checks: Gen IV formulas by hand, then real battles driven by inputs or by
## BattleScene.driver with forced rolls (BattleRules.forced).
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/battle_check.gd -Seconds 120
extends Scenario

const TD := "res://battle/test_data/"


func run() -> void:
	GameState.rng.seed = 12345
	_check_formulas()
	_check_turn_order()
	await _check_wild_by_input()
	await _check_effects_battle()
	await _check_residual_battle()
	await _check_more_effects()
	await _check_lock_heal_fixed_struggle()
	await _check_menus_by_input()
	await _check_faint_replacement_by_input()
	await _check_level_up()
	await _check_catch()
	await _check_run()
	await _check_trainer()
	await _check_loss()
	BattleScene.driver = Callable()
	BattleRules.clear_forced()


# --- helpers ------------------------------------------------------------------------------------

func species(id: String) -> Species:
	return load(TD + "species/" + id + ".tres") as Species


func move(id: String) -> MoveData:
	return load(TD + "moves/" + id + ".tres") as MoveData


## A creature with fixed IVs (15) and a neutral nature, so numbers don't depend on the seed.
func make(id: String, level: int, move_ids: Array = []) -> Creature:
	var c := Creature.create(species(id), level, GameState.rng)
	c.ivs = PackedInt32Array([15, 15, 15, 15, 15, 15])
	c.nature = 0
	if not move_ids.is_empty():
		c.moves.clear()
		c.move_pp = PackedInt32Array()
		for m: String in move_ids:
			c.moves.append(move(m))
			c.move_pp.append(move(m).pp)
	c.hp = c.max_hp()
	return c


func party(creatures: Array) -> void:
	GameState.party.clear()
	for c: Creature in creatures:
		GameState.party.append(c)


## Runs one battle to its end; `script` maps the driver's nth action to an action dictionary.
func battle(request: BattleRequest, script: Callable) -> Battles.Result:
	var n := [0]
	BattleScene.driver = func(kind: StringName, context: Dictionary) -> Variant:
		if kind == &"action":
			var a: Variant = script.call(n[0], context.battle)
			n[0] += 1
			return a
		return BattleScene.autopilot().call(kind, context)
	var result: Battles.Result = await Battles.start(request)
	BattleScene.driver = Callable()
	BattleRules.clear_forced()
	return result


func fight(slot: int) -> Dictionary:
	return {"kind": BattleScene.ActionKind.FIGHT, "move": slot}


func force(rolls: Dictionary) -> void:
	for k: StringName in rolls:
		BattleRules.forced[k] = rolls[k]


# --- formulas -----------------------------------------------------------------------------------

func _check_formulas() -> void:
	step("type chart (REFERENCE §2.4)")
	var T := Types.Type
	var pairs := [[T.ELECTRIC, T.WATER, 20], [T.ELECTRIC, T.GROUND, 0], [T.GRASS, T.GROUND, 20], [T.GRASS, T.WATER, 20],
		[T.FIRE, T.GRASS, 20], [T.WATER, T.FIRE, 20], [T.NORMAL, T.GHOST, 0], [T.GHOST, T.NORMAL, 0], [T.FIRE, T.WATER, 5],
		[T.GRASS, T.FIRE, 5], [T.ELECTRIC, T.GRASS, 5], [T.GROUND, T.FLYING, 0], [T.PSYCHIC, T.DARK, 0], [T.DARK, T.STEEL, 5],
		[T.GHOST, T.STEEL, 5], [T.BUG, T.DARK, 20], [T.ICE, T.DRAGON, 20], [T.NORMAL, T.NORMAL, 10], [T.FIGHTING, T.NORMAL, 20]]
	var bad: Array = []
	for p: Array in pairs:
		if BattleRules.type_tenths(p[0], p[1]) != p[2]:
			bad.append("%s→%s = %d (want %d)" % [Types.type_name(p[0]), Types.type_name(p[1]), BattleRules.type_tenths(p[0], p[1]), p[2]])
	check(bad.is_empty(), "%d type pairs match the chart %s" % [pairs.size(), bad])
	var mole := species("t_mole")
	check(BattleRules.effectiveness(T.WATER, mole) == 400 and BattleRules.effectiveness(T.ELECTRIC, mole) == 0
		and BattleRules.effectiveness(T.FIRE, mole) == 50, "dual type Ground/Rock: Water ×4, Electric ×0, Fire ×0.5")

	step("damage by hand (REFERENCE §2.1)")
	# L5, P40, A11, D10, STAB, ×2, random 100: floor(2*5/5)+2 = 4; 4*40*11/50 = 35; /10 = 3; +2 = 5; ×1.5 = 7; ×2 = 14.
	var d1: Dictionary = BattleRules.calc_damage(5, 40, 11, 10, false, false, 100, true, 20, 10)
	check(d1.damage == 14, "L5 P40 A11 D10 STAB super effective = %d (hand: 14) [%s]" % [d1.damage, d1.steps])
	# L10, P40, A20, D15, burned, crit, random 85, ×0.5: 6*40*20/50 = 96; /15 = 6; burn 3; +2 = 5; crit 10; ×0.85 = 8; ×0.5 = 4.
	var d2: Dictionary = BattleRules.calc_damage(10, 40, 20, 15, true, true, 85, false, 5, 10)
	check(d2.damage == 4, "L10 P40 A20 D15 burn crit random 85 resisted = %d (hand: 4) [%s]" % [d2.damage, d2.steps])
	var d3: Dictionary = BattleRules.calc_damage(2, 10, 5, 50, false, false, 85, false, 5, 5)
	check(d3.damage == 1, "a tiny resisted hit still does 1 (got %d)" % d3.damage)
	check(BattleRules.calc_damage(50, 100, 100, 100, false, false, 100, false, 0, 10).damage == 0, "an immune hit does 0")

	step("stages, accuracy, crit odds (§1.3, §1.4, §2.3)")
	check(BattleRules.apply_stage(11, -1) == 7 and BattleRules.apply_stage(10, 2) == 20 and BattleRules.apply_stage(12, -6) == 3,
		"stage ×2/3, ×2, ×1/4: 11→%d 10→%d 12→%d" % [BattleRules.apply_stage(11, -1), BattleRules.apply_stage(10, 2), BattleRules.apply_stage(12, -6)])
	check(BattleRules.accuracy_threshold(100, 0, 1) == 75 and BattleRules.accuracy_threshold(95, 4, 0) == 237
		and BattleRules.accuracy_threshold(100, -6, 6) == 33, "accuracy: 100 vs +1 eva = 75, 95 at +4 = 237, clamp −6 = 33")
	check(BattleRules.crit_odds(0) == 16 and BattleRules.crit_odds(1) == 8 and BattleRules.crit_odds(2) == 4
		and BattleRules.crit_odds(3) == 3 and BattleRules.crit_odds(9) == 2, "crit odds 1/16, 1/8, 1/4, 1/3, 1/2")
	check(BattleRules.turn_speed(40, 0, true) == 10 and BattleRules.turn_speed(40, 1, false) == 60, "speed: paralysis ÷4, +1 ×1.5")

	step("catch, run, exp, money (§6–§9)")
	check(BattleRules.catch_value(20, 20, 255, 10, MoveData.Status.NONE) == 85, "catch X at full HP, rate 255, Capsule = 85")
	check(BattleRules.shake_threshold(85) == 49931, "shake Y for X 85 = %d (hand: 49931)" % BattleRules.shake_threshold(85))
	check(BattleRules.catch_value(20, 1, 255, 15, MoveData.Status.NONE) >= 255, "1 HP + Great Capsule → X ≥ 255, caught outright")
	check(BattleRules.catch_value(30, 15, 45, 10, MoveData.Status.SLEEP) == 2 * (60 * 45 / 90), "sleep doubles X")
	check(BattleRules.escape_threshold(10, 20, 1) == 94 and BattleRules.escape_threshold(20, 20, 1) == -1
		and BattleRules.escape_threshold(10, 20, 7) == -1, "escape F: 10 vs 20 → 94; equal speed always; >255 always")
	check(BattleRules.exp_gain(55, 3, false, false, 1) == 23 and BattleRules.exp_gain(55, 3, true, false, 1) == 35
		and BattleRules.exp_gain(55, 3, false, false, 2) == 11, "exp: wild Lv3 b55 = 23, trainer = 35, split in two = 11")
	var team: Array[Creature] = [make("t_pup", 7), make("t_pup", 4)]
	check(BattleRules.prize_money(16, team) == 64, "prize uses the LAST creature's level: 16 × 4 = 64")
	check(BattleRules.whiteout_money(0, 5, 3000) == 40 and BattleRules.whiteout_money(1, 10, 100) == 100,
		"whiteout: 8 × Lv5 = 40; capped at the money held")


func _check_turn_order() -> void:
	step("turn order (§3)")
	var scene := BattleScene.new()
	var fast := Battler.new(make("t_flare", 10), Battler.Side.PLAYER)
	var slow := Battler.new(make("t_pup", 10), Battler.Side.FOE, true)
	var strike := move("t_strike")
	var quick := move("t_quick")
	var first: Battler = scene._order([[fast, strike], [slow, strike]])[0][0]
	check(first == fast, "faster creature moves first (%d vs %d)" % [fast.turn_speed(), slow.turn_speed()])
	first = scene._order([[fast, strike], [slow, quick]])[0][0]
	check(first == slow, "priority +1 beats speed")
	fast.creature.status = MoveData.Status.PARALYSIS
	first = scene._order([[fast, strike], [slow, strike]])[0][0]
	check(first == slow, "paralysis quarters speed (%d vs %d)" % [fast.turn_speed(), slow.turn_speed()])
	fast.creature.status = MoveData.Status.NONE
	var twin := Battler.new(make("t_flare", 10), Battler.Side.FOE, true)
	force({&"speed_tie": [1]})
	first = scene._order([[fast, strike], [twin, strike]])[0][0]
	check(first == twin, "speed tie goes by coin (forced 1 → second listed first)")
	BattleRules.clear_forced()
	scene.free()


# --- battles ------------------------------------------------------------------------------------

func _check_wild_by_input() -> void:
	step("a wild battle won by pressing A")
	var mine := make("t_aqua", 5, ["t_mega", "t_strike"])
	party([mine])
	var foe := make("t_pup", 3, ["t_growl"])
	var exp_before := mine.exp
	var done: Array = [null]
	var runner := func() -> void: done[0] = await Battles.start(BattleRequest.wild(foe))
	runner.call()
	var taps := 0
	while done[0] == null and taps < 200:
		await tap(&"a")
		taps += 1
	check(done[0] == Battles.Result.WON, "won by %d taps of A: %s" % [taps, Battles.Result.keys()[done[0]] if done[0] != null else "not finished"])
	check(mine.exp == exp_before + BattleRules.exp_gain(50, 3, false, false, 1), "gained %d exp (b50 × L3 / 7 = 21)" % (mine.exp - exp_before))
	check(mine.evs[Types.Stat.ATTACK] == 1, "gained the foe's EV yield (Attack +1): %s" % mine.evs)


func _check_effects_battle() -> void:
	step("stat stages, flinch, sleep, stage cap")
	var mine := make("t_flare", 12, ["t_growl", "t_headbutt", "t_sleep_dust", "t_mega"])
	party([mine])
	var foe := make("t_pup", 12, ["t_strike"])
	var seen := {}
	var result := await battle(BattleRequest.wild(foe), func(n: int, b: BattleScene) -> Variant:
		match n:
			0:
				force({&"accuracy": [0, 99]})
				return fight(0)
			1:
				seen.atk_stage = b.foe.stages[Types.Stat.ATTACK]
				seen.hp_before_flinch = b.player.creature.hp
				force({&"accuracy": [0], &"effect_chance": [0], &"crit": [1]})
				return fight(1)
			2:
				seen.hp_after_flinch = b.player.creature.hp
				force({&"accuracy": [0], &"sleep_turns": [3]})
				return fight(2)
			3:
				seen.status = b.foe.creature.status
				seen.sleep_left = b.foe.creature.status_turns
				seen.hp_while_asleep = b.player.creature.hp
				b.foe.stages[Types.Stat.ATTACK] = -6
				force({&"accuracy": [0]})
				return fight(0)
			4:
				seen.capped = b.foe.stages[Types.Stat.ATTACK]
		return fight(3))
	check(result == Battles.Result.WON, "effects battle won")
	check(seen.get("atk_stage") == -1, "Snarl lowered the foe's Attack to -1 (got %s)" % seen.get("atk_stage"))
	check(seen.get("hp_after_flinch") == seen.get("hp_before_flinch"), "the foe flinched and did not hit (HP %s → %s)" % [seen.get("hp_before_flinch"), seen.get("hp_after_flinch")])
	check(seen.get("status") == MoveData.Status.SLEEP and seen.get("sleep_left") == 2, "foe asleep, counter 3 → 2 after its first try (got %s)" % seen.get("sleep_left"))
	check(seen.get("hp_while_asleep") == seen.get("hp_after_flinch"), "a sleeping foe does not attack")
	check(seen.get("capped") == -6, "Attack stays at -6 at the cap (got %s)" % seen.get("capped"))


func _check_residual_battle() -> void:
	step("bad poison, burn, confusion, paralysis, freeze")
	var mine := make("t_flare", 12, ["t_confuse", "t_growl", "t_mega"])
	mine.status = MoveData.Status.BAD_POISON
	party([mine])
	var foe := make("t_pup", 12, ["t_growl"])
	foe.status = MoveData.Status.BURN
	var seen := {}
	var result := await battle(BattleRequest.wild(foe), func(n: int, b: BattleScene) -> Variant:
		match n:
			0:
				seen.foe_hp0 = b.foe.creature.hp
				seen.my_hp0 = b.player.creature.hp
				force({&"accuracy": [0], &"confusion_turns": [3], &"confusion": [0]})
				return fight(0)
			1:
				seen.confusion = b.foe.confusion_turns
				seen.foe_hp1 = b.foe.creature.hp
				seen.my_hp1 = b.player.creature.hp
				b.foe.creature.status = MoveData.Status.PARALYSIS
				force({&"accuracy": [0], &"confusion": [99], &"paralysis": [0]})
				return fight(1)
			2:
				seen.foe_hp2 = b.foe.creature.hp
				seen.my_hp2 = b.player.creature.hp
				seen.toxic_n = b.player.creature.status_turns
				b.foe.creature.status = MoveData.Status.FREEZE
				force({&"accuracy": [0], &"thaw": [99]})
				return fight(1)
			3:
				seen.frozen = b.foe.creature.status
				seen.confusion3 = b.foe.confusion_turns
				seen.foe_atk = b.foe.stages[Types.Stat.ATTACK]
		return fight(2))
	var my_max := mine.max_hp()
	var foe_max := foe.max_hp()
	check(result == Battles.Result.WON, "status battle won")
	check(seen.get("my_hp0") - seen.get("my_hp1") == maxi(my_max / 16, 1), "bad poison turn 1 = 1/16 max HP (%d)" % (seen.get("my_hp0") - seen.get("my_hp1")))
	check(seen.get("my_hp1") - seen.get("my_hp2") == maxi(my_max * 2 / 16, 1) and seen.get("toxic_n") == 2, "bad poison turn 2 = 2/16 max HP")
	check(seen.get("confusion") == 2, "foe confused, counter 3 → 2 (got %s)" % seen.get("confusion"))
	check(seen.get("foe_hp0") - seen.get("foe_hp1") > maxi(foe_max / 8, 1), "foe hurt itself in confusion and took burn 1/8 (lost %d)" % (seen.get("foe_hp0") - seen.get("foe_hp1")))
	check(seen.get("foe_hp1") == seen.get("foe_hp2") and seen.get("my_hp1") - seen.get("my_hp2") == maxi(my_max * 2 / 16, 1), "fully paralyzed foe did nothing")
	check(seen.get("frozen") == MoveData.Status.FREEZE and seen.get("confusion3") == 1, "frozen foe stayed frozen (thaw roll 99)")
	check(seen.get("foe_atk") == -2, "player's Snarl landed twice (-2)")
	check(mine.status == MoveData.Status.POISON, "bad poison becomes plain poison after battle")


func _check_level_up() -> void:
	step("experience, level up, learning a move over the 4-move limit")
	var mine := make("t_aqua", 5, ["t_strike", "t_growl", "t_water_jet", "t_mega"])
	party([mine])
	var foe := make("t_pup", 10, ["t_growl"])
	foe.species = foe.species.duplicate()
	foe.species.base_exp = 200
	check(mine.exp == 135, "Lv5 Medium Slow starts at 135 exp (got %d)" % mine.exp)
	var hp_gap := mine.max_hp() - mine.hp
	var result := await battle(BattleRequest.wild(foe), func(_n: int, _b: BattleScene) -> Variant: return fight(3))
	# 200 × 10 / 7 = 285 → 420 total; Medium Slow Lv9 = 419, Lv10 = 560.
	check(result == Battles.Result.WON and mine.exp == 420 and mine.level == 9, "gained 285 exp → %d exp, Lv%d (hand: 420, Lv9)" % [mine.exp, mine.level])
	check(mine.moves[0] == move("t_headbutt") and mine.moves.size() == 4, "learned Head Knock at Lv6 over slot 1: %s" % [mine.moves.map(func(m: MoveData) -> String: return m.display_name)])
	check(mine.max_hp() - mine.hp == hp_gap, "HP rose with max HP on level up (gap %d)" % (mine.max_hp() - mine.hp))


func _check_catch() -> void:
	step("potion and catching")
	var mine := make("t_aqua", 8, ["t_strike"])
	mine.hp = 5
	party([mine])
	GameState.bag.clear()
	GameState.add_item(&"capsule", 3)
	GameState.add_item(&"potion", 1)
	var foe := make("t_pup", 4, ["t_growl"])
	var seen := {}
	var result := await battle(BattleRequest.wild(foe), func(n: int, b: BattleScene) -> Variant:
		match n:
			0:
				return {"kind": BattleScene.ActionKind.ITEM, "item": &"potion", "target": 0}
			1:
				seen.hp = b.player.creature.hp
				force({&"catch_shake": [0, 0, 65535]})
				return {"kind": BattleScene.ActionKind.ITEM, "item": &"capsule"}
			2:
				seen.after_fail = GameState.party.size()
				force({&"catch_shake": [0, 0, 0, 0]})
		return {"kind": BattleScene.ActionKind.ITEM, "item": &"capsule"})
	check(seen.get("hp") == 25 and not GameState.bag.has(&"potion"), "Potion healed 20 (5 → %s) and was used up" % seen.get("hp"))
	check(seen.get("after_fail") == 1, "the first capsule broke free after 2 shakes")
	check(result == Battles.Result.CAUGHT and GameState.party.size() == 2 and GameState.party[1] == foe, "second capsule caught it: %s, party %d" % [Battles.Result.keys()[result], GameState.party.size()])
	check(GameState.bag.get(&"capsule", 0) == 1, "two capsules used (%d left)" % GameState.bag.get(&"capsule", 0))
	check(foe.original_trainer == GameState.player_name, "caught creature belongs to the player")


func _check_run() -> void:
	step("running from a wild battle")
	var mine := make("t_pup", 5, ["t_strike"])
	party([mine])
	var foe := make("t_flare", 5, ["t_growl"])
	var result := await battle(BattleRequest.wild(foe), func(n: int, _b: BattleScene) -> Variant:
		force({&"escape": [255 if n == 0 else 0]})
		return {"kind": BattleScene.ActionKind.RUN})
	check(result == Battles.Result.RAN, "slower creature failed once (roll 255), then got away: %s" % Battles.Result.keys()[result])


func _check_trainer() -> void:
	step("trainer battle: no running, a switch, two foes, prize money")
	var a := make("t_flare", 10, ["t_mega"])
	var b := make("t_aqua", 10, ["t_mega"])
	party([a, b])
	var team: Array[Creature] = [make("t_pup", 7, ["t_strike"]), make("t_pup", 5, ["t_strike"])]
	var req := BattleRequest.trainer("Scout Test", team, 16)
	req.defeat_line = "You're tough!"
	var money_before := GameState.money
	var seen := {"asks": 0}
	var result := await battle(req, func(n: int, battle: BattleScene) -> Variant:
		seen.asks += 1
		match n:
			0:
				seen.hp0 = battle.player.creature.hp
				return {"kind": BattleScene.ActionKind.RUN}
			1:
				seen.hp1 = battle.player.creature.hp
				return {"kind": BattleScene.ActionKind.SWITCH, "party": 1}
			2:
				seen.active = battle.player.creature
		force({&"accuracy": [0]})
		return fight(0))
	check(seen.get("hp0") == seen.get("hp1"), "run refused without losing the turn (no foe attack in between)")
	check(seen.get("active") == b, "switched to the second creature")
	check(result == Battles.Result.WON and team[0].is_fainted() and team[1].is_fainted(), "beat both foes: %s" % Battles.Result.keys()[result])
	check(GameState.money - money_before == 80, "prize 16 × Lv5 (last creature) = 80, got %d" % (GameState.money - money_before))
	# Trainer ×1.5: Lv7 foe b50 split by two participants = floor(1.5×50×7/(7×2)) = 37 each;
	# Lv5 foe with only b out = floor(1.5×50×5/7) = 53.
	var a_gain := a.exp - Growth.exp_for_level(a.species.growth_rate, 10)
	var b_gain := b.exp - Growth.exp_for_level(b.species.growth_rate, 10)
	check(a_gain == 37 and b_gain == 90, "exp split: switched-out participant %d (hand: 37), fighter %d (hand: 37 + 53 = 90)" % [a_gain, b_gain])


func _check_loss() -> void:
	step("losing and whiting out")
	var mine := make("t_pup", 5, ["t_growl"])
	mine.hp = 1
	party([mine])
	GameState.money = 3000
	GameState.flags.erase(&"whited_out")
	var foe := make("t_flare", 5, ["t_mega"])
	var result := await battle(BattleRequest.wild(foe), func(_n: int, _b: BattleScene) -> Variant:
		force({&"accuracy": [99]})
		return fight(0))
	check(result == Battles.Result.LOST, "lost: %s" % Battles.Result.keys()[result])
	check(GameState.money == 2960, "lost 8 × Lv5 = 40 money (now %d)" % GameState.money)
	check(GameState.flag(&"whited_out") == true and mine.hp == mine.max_hp(), "whited_out flag set and party healed")

	step("a story loss that continues")
	mine.hp = 1
	GameState.flags.erase(&"whited_out")
	var rival_team: Array[Creature] = [make("t_flare", 5, ["t_mega"])]
	var req := BattleRequest.trainer("Rival", rival_team, 30)
	req.loss_continues = true
	result = await battle(req, func(_n: int, _b: BattleScene) -> Variant: return fight(0))
	check(result == Battles.Result.LOST and GameState.money == 2960 and not GameState.flag(&"whited_out") and mine.hp == mine.max_hp(),
		"LOST, no money lost, no whiteout flag, healed")


func _check_more_effects() -> void:
	step("drain, recoil, multi-hit, Leech Seed")
	var mine := make("t_flare", 20, ["t_drain", "t_take_down", "t_fury", "t_seed"])
	mine.hp = 20
	party([mine])
	var foe := make("t_aqua", 30, ["t_focus"])
	var foe_max := foe.max_hp()
	var s := {}
	var result := await battle(BattleRequest.wild(foe), func(n: int, b: BattleScene) -> Variant:
		s["ph%d" % n] = b.player.creature.hp
		s["fh%d" % n] = b.foe.creature.hp
		s["hits%d" % n] = b.hit_damage.size()
		s["seeded%d" % n] = b.foe.seeded
		match n:
			0, 1, 3:
				force({&"accuracy": [0]})
				return fight([0, 1, -1, 3][n])
			2:
				force({&"accuracy": [0], &"multi_hit": [7]})
				return fight(2)
		force({&"escape": [0]})
		return {"kind": BattleScene.ActionKind.RUN})
	check(result == Battles.Result.RAN, "effects battle ended by running")
	var drained: int = s.fh0 - s.fh1
	check(s.ph1 - s.ph0 == maxi(drained / 2, 1), "Sap dealt %d and healed %d (half)" % [drained, s.ph1 - s.ph0])
	var rammed: int = s.fh1 - s.fh2
	check(s.ph1 - s.ph2 == maxi(rammed / 4, 1), "Ram dealt %d, recoil %d (a quarter)" % [rammed, s.ph1 - s.ph2])
	check(s.hits3 - s.hits2 == 5, "Peck Flurry hit 5 times (multi-hit roll 7): %d" % (s.hits3 - s.hits2))
	check(s.seeded4 and s.fh3 - s.fh4 == maxi(foe_max / 8, 1) and s.ph4 > s.ph3, "Leech Seed sapped %d (1/8 of %d) to the player (+%d)" % [s.fh3 - s.fh4, foe_max, s.ph4 - s.ph3])


func _check_lock_heal_fixed_struggle() -> void:
	step("Focus, Rollout lock and doubling, heal, fixed damage, Struggle")
	var mine := make("t_pup", 20, ["t_focus", "t_rollout", "t_recover", "t_sonic"])
	party([mine])
	var foe := make("t_aqua", 40, ["t_focus"])
	var s := {}
	var result := await battle(BattleRequest.wild(foe), func(n: int, b: BattleScene) -> Variant:
		s["ph%d" % n] = b.player.creature.hp
		s["fh%d" % n] = b.foe.creature.hp
		match n:
			0:
				return fight(0)
			1:
				s.crit_stage = b.player.crit_stage
				s.hits_before = b.hit_damage.size()
				force({&"accuracy": [0, 0, 0, 0, 0], &"crit": [1, 1, 1, 1, 1], &"damage_random": [100, 100, 100, 100, 100]})
				return fight(1)
			2:
				s.rollout = b.hit_damage.slice(s.hits_before)
				s.rollout_pp = b.player.creature.move_pp[1]
				b.player.creature.hp = 10
				s.ph2 = 10
				return fight(2)
			3:
				for i in b.player.creature.move_pp.size():
					b.player.creature.move_pp[i] = 0
				return fight(0)
			4:
				b.player.creature.move_pp[3] = 20
				force({&"accuracy": [0]})
				return fight(3)
		s.last_hit = b.hit_damage[b.hit_damage.size() - 1]
		force({&"escape": [0]})
		return {"kind": BattleScene.ActionKind.RUN})
	var max_hp := mine.max_hp()
	check(s.get("crit_stage") == 2, "Focus raised the crit stage to 2")
	# Lv20 Atk 26 vs Def 62, power 30 doubling: 4, 7, 12, 22, 42 by hand (§2.1, random 100, no crit).
	check(s.get("rollout") == [4, 7, 12, 22, 42], "Tumble locked for 5 turns, doubling: %s (hand: [4, 7, 12, 22, 42])" % [s.get("rollout")])
	check(s.get("rollout_pp") == 19, "Rollout used 1 PP for the whole lock (%s left)" % s.get("rollout_pp"))
	check(s.get("ph3") == mini(10 + max_hp / 2, max_hp), "Mend healed half of max HP: 10 → %s" % s.get("ph3"))
	check(s.get("ph3") - s.get("ph4") == max_hp / 4 and s.get("fh4") < s.get("fh3"), "Struggle with no PP: hit the foe and recoiled %s (1/4 of %d)" % [s.get("ph3") - s.get("ph4"), max_hp])
	check(result == Battles.Result.WON or s.get("last_hit") == 20, "Sonic Ping did a fixed 20: %s" % Battles.Result.keys()[result])
	check(result == Battles.Result.WON, "the fixed 20 finished the foe (HP %s before)" % s.get("fh4"))


## Presses each action in turn, leaving the battle time to reach its next menu.
func press_all(actions: Array, done: Array) -> void:
	for action: StringName in actions:
		if done[0] != null:
			return
		await tap(action)
		await frames(2)


func _start_async(request: BattleRequest, done: Array) -> void:
	BattleScene.driver = Callable()
	var runner := func() -> void: done[0] = await Battles.start(request)
	runner.call()


func _check_menus_by_input() -> void:
	step("menus by input: bag and Potion target, party switches, move grid, forget-a-move prompt")
	var a := make("t_aqua", 5, ["t_strike", "t_growl", "t_water_jet", "t_mega"])
	a.exp = 178
	a.hp = 5
	var b := make("t_pup", 5, ["t_growl"])
	party([a, b])
	GameState.bag.clear()
	GameState.add_item(&"potion", 1)
	var b_exp := b.exp
	var done: Array = [null]
	_start_async(BattleRequest.wild(make("t_pup", 3, ["t_focus"])), done)
	await press_all([&"move_right", &"a", &"a", &"a",  # BAG, Potion, on the first creature
		&"move_down", &"a", &"move_down", &"a",         # PARTY, switch to the second
		&"a", &"a",                                     # FIGHT, Snarl
		&"move_down", &"a", &"a",                       # PARTY, back to the first
		&"a", &"move_down", &"move_right", &"a",        # FIGHT, bottom-right move (Test Smash)
		&"a", &"a"], done)                              # YES forget a move, forget Strike
	var waited := 0
	while done[0] == null and waited < 300:
		await frames(1)
		waited += 1
	check(done[0] == Battles.Result.WON, "menu battle won: %s" % (Battles.Result.keys()[done[0]] if done[0] != null else "stuck"))
	check(not GameState.bag.has(&"potion"), "the Potion was used from the bag")
	check(b.exp - b_exp == 10 and a.level == 6, "both participants got 10 exp (b50 × L3 / (7 × 2)); first reached Lv%d" % a.level)
	check(a.moves[0] == move("t_headbutt"), "forgot Strike for Head Knock through the menu: %s" % [a.moves.map(func(m: MoveData) -> String: return m.display_name)])


func _check_faint_replacement_by_input() -> void:
	step("faint and pick the next creature from the party screen")
	var a := make("t_pup", 5, ["t_growl"])
	a.hp = 1
	var b := make("t_aqua", 8, ["t_mega"])
	party([a, b])
	var done: Array = [null]
	_start_async(BattleRequest.wild(make("t_flare", 5, ["t_mega"])), done)
	await press_all([&"a", &"a",              # FIGHT, Snarl (the foe is faster and knocks it out)
		&"a", &"move_down", &"a",                # the fainted one is refused, then the second
		&"a", &"a"], done)                       # FIGHT, Test Smash
	var waited := 0
	while done[0] == null and waited < 300:
		await frames(1)
		waited += 1
	check(done[0] == Battles.Result.WON and a.is_fainted() and not b.is_fainted(), "the second creature came in and won: %s" % (Battles.Result.keys()[done[0]] if done[0] != null else "stuck"))
