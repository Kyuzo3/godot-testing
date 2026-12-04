class_name BattleScene
extends CanvasLayer
## A single 1v1 battle, wild or trainer, run as one coroutine by Battles.start():
##   var result := await battle.run(request)
## The rules follow design/REFERENCE.md §1–§9 through BattleRules; the screen is BattleUI.
## Every decision is logged under [battle] with its reason.
##
## Scenarios can make the player's choices without the menus by setting BattleScene.driver
## before starting a battle (see _ask()). BattleScene.autopilot() gives a ready-made one.

enum ActionKind { FIGHT, ITEM, SWITCH, RUN }

## Returned by the turn steps while the battle goes on.
const CONTINUE := -1

## Test and scenario hook: func(kind: StringName, context: Dictionary) -> Variant.
## kinds: &"action" -> {kind: ActionKind, move: int, item: StringName, target: int, party: int},
##        &"replace" -> party index after a faint, &"learn" -> move slot to forget or -1.
## Returning null falls back to the menus. Cleared by the scenario that set it.
static var driver: Callable = Callable()

@export var tuning: BattleTuning

var request: BattleRequest
var player: Battler
var foe: Battler
var foe_index: int = 0
var escape_attempts: int = 0
var ui: BattleUI
## Player creatures that were out against the current foe (§6.1 participants).
var _participants: Array[Creature] = []
var _fast: bool = false
## Damage of every hit this battle, in order (read by scenarios; the log has the same numbers).
var hit_damage: Array[int] = []


## A driver that fights with the strongest usable move, sends out the next creature and
## always learns new moves over the first slot. For scenarios that only need a battle done.
static func autopilot() -> Callable:
	return func(kind: StringName, context: Dictionary) -> Variant:
		var battle: BattleScene = context.battle
		match kind:
			&"action":
				var best := -1
				for i in battle.player.usable_moves():
					if best < 0 or battle.player.creature.moves[i].power > battle.player.creature.moves[best].power:
						best = i
				return {"kind": ActionKind.FIGHT, "move": maxi(best, 0)}
			&"replace":
				for i in GameState.party.size():
					if not GameState.party[i].is_fainted():
						return i
			&"learn":
				return 0
		return null


func run(req: BattleRequest) -> Battles.Result:
	request = req
	_fast = Dialog.auto_advance
	if tuning == null:
		push_error("[battle] no BattleTuning set on the battle scene")
		tuning = BattleTuning.new()
	ui = BattleUI.new()
	ui.name = "BattleUI"
	add_child(ui)
	ui.setup(tuning, _fast)
	var result := await _battle()
	_after_battle(result)
	await ui.transition_out()
	return result


func _battle() -> Battles.Result:
	if req_foes().is_empty():
		push_error("[battle] request has no foes")
		return Battles.Result.WON
	var lead := GameState.lead_creature()
	if lead == null:
		push_warning("[battle] the player has no creature able to fight: battle skipped, counts as WON")
		Log.info("battle", "skipped: party has no creature that can fight (%d in party)" % GameState.party.size())
		return Battles.Result.WON
	Log.info("battle", "begin %s; player party: %s" % [request.describe(),
		", ".join(GameState.party.map(func(c: Creature) -> String: return c.describe()))])
	await ui.transition_in(request.kind == BattleRequest.Kind.TRAINER)
	await _intro(lead)
	while true:
		var outcome := await _turn()
		if outcome != CONTINUE:
			return outcome as Battles.Result
	return Battles.Result.WON


func req_foes() -> Array[Creature]:
	return request.foes


func is_trainer() -> bool:
	return request.kind == BattleRequest.Kind.TRAINER


# --- Intro and send-outs -----------------------------------------------------------------------

func _intro(lead: Creature) -> void:
	foe = Battler.new(request.foes[0], Battler.Side.FOE, not is_trainer())
	if is_trainer():
		ui.show_trainer_now(request.trainer_texture, request.foes.size())
		await ui.slide_in_trainer_and_player()
		await _say("You are challenged by %s!" % request.trainer_name)
		if not request.intro_line.is_empty():
			await _say(request.intro_line)
		await ui.hide_trainer()
		await _say("%s sent out %s!" % [request.trainer_name, foe.creature.display_name()])
		await ui.foe_appear(foe, false)
	else:
		await ui.foe_appear(foe, true)
		await _say("A wild %s appeared!" % foe.creature.display_name())
	Log.info("battle", "foe out: %s" % foe.creature.describe())
	await _send_out_player(GameState.party.find(lead))


func _send_out_player(party_index: int) -> void:
	var c: Creature = GameState.party[party_index]
	player = Battler.new(c, Battler.Side.PLAYER)
	if c.status == MoveData.Status.BAD_POISON:
		c.status_turns = 0
	if not _participants.has(c):
		_participants.append(c)
	Log.info("battle", "player sends out %s" % c.describe())
	await _say("Go! %s!" % c.display_name())
	await ui.player_appear(player)


func _send_next_foe() -> void:
	foe_index += 1
	foe = Battler.new(request.foes[foe_index], Battler.Side.FOE, false)
	_participants.clear()
	if not player.is_fainted():
		_participants.append(player.creature)
	Log.info("battle", "%s sends out foe %d/%d: %s" % [request.trainer_name, foe_index + 1, request.foes.size(), foe.creature.describe()])
	await _say("%s sent out %s!" % [request.trainer_name, foe.creature.display_name()])
	await ui.foe_appear(foe, false)


# --- Choosing actions --------------------------------------------------------------------------

## Asks the driver first; null means "use the menus".
func _ask(kind: StringName, context: Dictionary = {}) -> Variant:
	if driver.is_valid():
		context.battle = self
		return driver.call(kind, context)
	return null


func _choose_player_action() -> Dictionary:
	if player.rollout_hits > 0 and player.rollout_move != null:
		Log.info("battle", "%s is locked into %s (hit %d)" % [player.label(), player.rollout_move.display_name, player.rollout_hits + 1])
		return {"kind": ActionKind.FIGHT, "move": player.creature.moves.find(player.rollout_move), "locked": true}
	while true:
		var picked: Variant = _ask(&"action")
		var action: Dictionary
		if picked != null:
			action = picked
			Log.info("battle", "driver picks %s" % [action])
		else:
			action = await _menu_action()
			if action.is_empty():
				continue
		if await _action_allowed(action):
			return action
	return {}


## The menus: FIGHT, BAG, PARTY, RUN and their sub-menus. Empty means "go back to the top".
func _menu_action() -> Dictionary:
	var top := await ui.choose_action(player.creature.display_name())
	match top:
		0:
			if player.usable_moves().is_empty():
				return {"kind": ActionKind.FIGHT, "move": -1}
			var m := await ui.choose_move(player)
			return {} if m < 0 else {"kind": ActionKind.FIGHT, "move": m}
		1:
			var ids := _bag_ids()
			if ids.is_empty():
				await _say("The bag has nothing to use in battle.")
				return {}
			var labels: PackedStringArray = []
			for id in ids:
				labels.append("%s ×%d" % [BattleItem.find(id).display_name, GameState.bag[id]])
			var i := await ui.choose_list("Use which item?", labels, true)
			if i < 0:
				return {}
			var item := BattleItem.find(ids[i])
			if item.kind == BattleItem.Kind.HEAL:
				var t := await ui.choose_party("Use on which creature?", true, player.creature)
				return {} if t < 0 else {"kind": ActionKind.ITEM, "item": ids[i], "target": t}
			return {"kind": ActionKind.ITEM, "item": ids[i]}
		2:
			var p := await ui.choose_party("Switch to which creature?", true, player.creature)
			return {} if p < 0 else {"kind": ActionKind.SWITCH, "party": p}
		3:
			return {"kind": ActionKind.RUN}
	return {}


## Refusals that don't use the turn: no PP, a fainted or active creature, running from a trainer.
func _action_allowed(action: Dictionary) -> bool:
	match int(action.kind):
		ActionKind.FIGHT:
			var m: int = action.get("move", -1)
			if action.get("locked", false):
				return true
			if player.usable_moves().is_empty():
				Log.info("battle", "%s has no PP left: Struggle" % player.label())
				await _say("%s has no moves left!" % player.creature.display_name())
				action.move = -1
				return true
			if m < 0 or m >= player.creature.moves.size():
				return false
			if player.creature.move_pp[m] <= 0:
				Log.info("battle", "move %d refused: no PP" % m)
				await _say("There's no PP left for this move!")
				return false
		ActionKind.ITEM:
			var item := BattleItem.find(action.get("item", &""))
			if item == null or GameState.bag.get(item.id, 0) <= 0:
				Log.info("battle", "item %s refused: not in the bag" % action.get("item", &""))
				return false
			if item.kind == BattleItem.Kind.HEAL:
				var t: int = action.get("target", GameState.party.find(player.creature))
				var c: Creature = GameState.party[t]
				if c.is_fainted() or c.hp >= c.max_hp():
					Log.info("battle", "%s refused on %s: %s" % [item.id, c.display_name(), "fainted" if c.is_fainted() else "HP full"])
					await _say("It won't have any effect.")
					return false
		ActionKind.SWITCH:
			var p: int = action.get("party", -1)
			if p < 0 or p >= GameState.party.size():
				return false
			var c: Creature = GameState.party[p]
			if c == player.creature:
				Log.info("battle", "switch refused: %s is already out" % c.display_name())
				await _say("%s is already in battle!" % c.display_name())
				return false
			if c.is_fainted():
				Log.info("battle", "switch refused: %s has fainted" % c.display_name())
				await _say("%s has no energy left to battle!" % c.display_name())
				return false
		ActionKind.RUN:
			if is_trainer():
				Log.info("battle", "run refused: trainer battle (turn not used)")
				await _say("No! There's no running from a Trainer battle!")
				return false
	return true


func _bag_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in GameState.bag:
		if GameState.bag[id] > 0 and BattleItem.find(id) != null:
			ids.append(id)
	return ids


## Foes pick a random move with PP (Struggle if none), or keep rolling.
func _choose_foe_move() -> MoveData:
	if foe.rollout_hits > 0 and foe.rollout_move != null:
		return foe.rollout_move
	var usable := foe.usable_moves()
	if usable.is_empty():
		Log.info("battle", "%s has no PP left: Struggle" % foe.label())
		return BattleRules.struggle()
	var i := usable[BattleRules.roll(&"foe_move", 0, usable.size() - 1)]
	return foe.creature.moves[i]


# --- One turn ----------------------------------------------------------------------------------

func _turn() -> int:
	var action := await _choose_player_action()
	var foe_move := _choose_foe_move()
	player.moved_this_turn = false
	foe.moved_this_turn = false
	player.flinched = false
	foe.flinched = false
	Log.info("battle", "turn: player %s, foe %s" % [_action_text(action), foe_move.display_name])

	# §3.1 running, items and switching come before any move.
	match int(action.kind):
		ActionKind.RUN:
			if await _try_run():
				return Battles.Result.RAN
		ActionKind.ITEM:
			var r := await _use_item(action)
			if r != CONTINUE:
				return r
		ActionKind.SWITCH:
			await _switch_player(int(action.party))

	var movers: Array = []
	if int(action.kind) == ActionKind.FIGHT:
		var player_move: MoveData = BattleRules.struggle() if int(action.move) < 0 else player.creature.moves[int(action.move)]
		movers.append([player, player_move])
	movers.append([foe, foe_move])
	if movers.size() == 2:
		movers = _order(movers)
	for m: Array in movers:
		var user: Battler = m[0]
		var target: Battler = foe if user == player else player
		if user.is_fainted():
			continue
		if target.is_fainted():
			Log.info("battle", "%s's move skipped: no target left" % user.label())
			continue
		await _use_move(user, target, m[1])
	await _end_of_turn()
	return await _resolve_faints()


func _action_text(action: Dictionary) -> String:
	match int(action.kind):
		ActionKind.FIGHT:
			var m := int(action.move)
			return "Struggle" if m < 0 else player.creature.moves[m].display_name
		ActionKind.ITEM:
			return "item %s" % action.item
		ActionKind.SWITCH:
			return "switch to %s" % GameState.party[int(action.party)].display_name()
	return "run"


## §3 order: priority bracket, then speed (paralysis ÷4), then a coin flip.
func _order(movers: Array) -> Array:
	var a: Battler = movers[0][0]
	var b: Battler = movers[1][0]
	var ma: MoveData = movers[0][1]
	var mb: MoveData = movers[1][1]
	var first_a: bool
	var reason: String
	if ma.priority != mb.priority:
		first_a = ma.priority > mb.priority
		reason = "priority %+d vs %+d" % [ma.priority, mb.priority]
	else:
		var sa := a.turn_speed()
		var sb := b.turn_speed()
		if sa != sb:
			first_a = sa > sb
			reason = "speed %d vs %d%s" % [sa, sb, " (paralysis ÷4)" if a.creature.status == MoveData.Status.PARALYSIS or b.creature.status == MoveData.Status.PARALYSIS else ""]
		else:
			var coin := BattleRules.roll(&"speed_tie", 0, 1)
			first_a = coin == 0
			reason = "speed tie %d, coin %d" % [sa, coin]
	var ordered: Array = movers if first_a else [movers[1], movers[0]]
	Log.info("battle", "order: %s first (%s)" % [(ordered[0][0] as Battler).label(), reason])
	return ordered


# --- Moves -------------------------------------------------------------------------------------

func _use_move(user: Battler, target: Battler, move: MoveData) -> void:
	user.moved_this_turn = true
	if not await _can_act(user):
		_stop_rollout(user)
		return
	if user.is_fainted():
		return
	var is_struggle := move == BattleRules.struggle()
	var continuing_rollout := move.effect == MoveData.Effect.ROLLOUT and user.rollout_hits > 0
	if not is_struggle and not continuing_rollout:
		var slot := user.creature.moves.find(move)
		if slot >= 0:
			user.creature.move_pp[slot] = maxi(user.creature.move_pp[slot] - 1, 0)
	await _say("%s used %s!" % [user.label(true), move.display_name])
	if move.category == MoveData.Category.STATUS:
		await _use_status_move(user, target, move)
	else:
		await _use_damaging_move(user, target, move, is_struggle)
	if move.id in [&"defense_curl", &"curl_up"]:
		user.curled = true


## §4 checks before acting: sleep, freeze, flinch, confusion, paralysis. Logs each roll.
func _can_act(user: Battler) -> bool:
	var c := user.creature
	match c.status:
		MoveData.Status.SLEEP:
			c.status_turns -= 1
			if c.status_turns <= 0:
				c.status = MoveData.Status.NONE
				c.status_turns = 0
				Log.info("battle", "%s woke up (sleep counter reached 0)" % user.label())
				ui.refresh_info(user)
				await _say("%s woke up!" % user.label(true))
			else:
				Log.info("battle", "%s is asleep (counter %d left)" % [user.label(), c.status_turns])
				await _say("%s is fast asleep." % user.label(true))
				return false
		MoveData.Status.FREEZE:
			var r := BattleRules.roll(&"thaw", 0, 99)
			if r < BattleRules.FREEZE_THAW_PERCENT:
				c.status = MoveData.Status.NONE
				Log.info("battle", "%s thawed (roll %d < %d)" % [user.label(), r, BattleRules.FREEZE_THAW_PERCENT])
				ui.refresh_info(user)
				await _say("%s thawed out!" % user.label(true))
			else:
				Log.info("battle", "%s stays frozen (roll %d >= %d)" % [user.label(), r, BattleRules.FREEZE_THAW_PERCENT])
				await _say("%s is frozen solid!" % user.label(true))
				return false
	if user.flinched:
		Log.info("battle", "%s flinched" % user.label())
		await _say("%s flinched!" % user.label(true))
		return false
	if user.confusion_turns > 0:
		user.confusion_turns -= 1
		if user.confusion_turns == 0:
			Log.info("battle", "%s snapped out of confusion" % user.label())
			await _say("%s snapped out of confusion!" % user.label(true))
		else:
			await _say("%s is confused!" % user.label(true))
			var r := BattleRules.roll(&"confusion", 0, 99)
			if r < BattleRules.CONFUSION_SELF_HIT_PERCENT:
				var rand := BattleRules.roll(&"damage_random", BattleRules.RANDOM_MIN, BattleRules.RANDOM_MAX)
				var d := BattleRules.calc_damage(c.level, BattleRules.CONFUSION_SELF_HIT_POWER,
					user.battle_stat(Types.Stat.ATTACK), user.battle_stat(Types.Stat.DEFENSE), false, false, rand, false, 10, 10)
				Log.info("battle", "%s hits itself in confusion (roll %d < %d): damage %d = %s" % [user.label(), r, BattleRules.CONFUSION_SELF_HIT_PERCENT, d.damage, d.steps])
				await _deal(user, int(d.damage))
				await _say("It hurt itself in its confusion!")
				await _check_faint(user)
				return false
			Log.info("battle", "%s acts through confusion (roll %d >= %d)" % [user.label(), r, BattleRules.CONFUSION_SELF_HIT_PERCENT])
	if c.status == MoveData.Status.PARALYSIS:
		var r := BattleRules.roll(&"paralysis", 0, 99)
		if r < BattleRules.PARALYSIS_FULL_STOP_PERCENT:
			Log.info("battle", "%s is fully paralyzed (roll %d < %d)" % [user.label(), r, BattleRules.PARALYSIS_FULL_STOP_PERCENT])
			await _say("%s is paralyzed! It can't move!" % user.label(true))
			return false
		Log.info("battle", "%s moves through paralysis (roll %d >= %d)" % [user.label(), r, BattleRules.PARALYSIS_FULL_STOP_PERCENT])
	return true


## §1.4 accuracy check. Moves with accuracy 0 never miss.
func _hits(user: Battler, target: Battler, move: MoveData) -> bool:
	if move.accuracy <= 0:
		Log.info("battle", "%s's %s: no accuracy check" % [user.label(), move.display_name])
		return true
	var threshold := BattleRules.accuracy_threshold(move.accuracy, user.stages[BattleRules.STAGE_ACCURACY], target.stages[BattleRules.STAGE_EVASION])
	var r := BattleRules.roll(&"accuracy", 0, 99)
	var hit := r < threshold
	Log.info("battle", "%s's %s: %s (roll %d %s %d; acc %d, stages acc %+d eva %+d)" % [user.label(), move.display_name,
		"hit" if hit else "miss", r, "<" if hit else ">=", threshold, move.accuracy,
		user.stages[BattleRules.STAGE_ACCURACY], target.stages[BattleRules.STAGE_EVASION]])
	return hit


func _use_damaging_move(user: Battler, target: Battler, move: MoveData, is_struggle: bool) -> void:
	if not _hits(user, target, move):
		_stop_rollout(user)
		await _say("%s's attack missed!" % user.label(true))
		return
	var eff := BattleRules.effectiveness(move.type, target.creature.species)
	if eff == 0:
		_stop_rollout(user)
		Log.info("battle", "%s's %s: no effect on %s (type chart)" % [user.label(), move.display_name, target.label()])
		await _say("It doesn't affect %s..." % target.label())
		return
	var hits := 1
	if move.effect == MoveData.Effect.MULTI_HIT:
		if move.effect_amount == 2:
			hits = 2
		else:
			hits = BattleRules.MULTI_HIT_TABLE[BattleRules.roll(&"multi_hit", 0, BattleRules.MULTI_HIT_TABLE.size() - 1)]
		Log.info("battle", "%s will hit %d times" % [move.display_name, hits])
	var dealt_total := 0
	var landed := 0
	for i in hits:
		if target.is_fainted():
			break
		var dealt := await _strike(user, target, move, eff)
		dealt_total += dealt
		landed += 1
	if move.effect == MoveData.Effect.FIXED_DAMAGE:
		pass  # Fixed damage ignores effectiveness beyond immunity, so it says nothing.
	elif eff > 100:
		await _say("It's super effective!")
	elif eff < 100:
		await _say("It's not very effective...")
	if move.effect == MoveData.Effect.MULTI_HIT:
		await _say("Hit %d time%s!" % [landed, "" if landed == 1 else "s"])
	# A damaging Fire move thaws a frozen target (§4).
	if move.type == Types.Type.FIRE and target.creature.status == MoveData.Status.FREEZE and not target.is_fainted():
		target.creature.status = MoveData.Status.NONE
		Log.info("battle", "%s thawed: hit by a Fire move" % target.label())
		ui.refresh_info(target)
		await _say("%s thawed out!" % target.label(true))
	await _after_hit(user, target, move, dealt_total, is_struggle)
	await _check_faint(target)
	await _check_faint(user)


## One hit: crit roll, random roll, the formula, the HP change and its animation.
func _strike(user: Battler, target: Battler, move: MoveData, eff: int) -> int:
	var power := move.power
	if move.effect == MoveData.Effect.ROLLOUT:
		power = move.power * (1 << user.rollout_hits) * (2 if user.curled else 1)
	var dmg: int
	var crit := false
	var steps: String
	if move.effect == MoveData.Effect.FIXED_DAMAGE:
		dmg = move.effect_amount if move.effect_amount > 0 else user.creature.level
		steps = "fixed %d" % dmg
	else:
		var odds := BattleRules.crit_odds(user.crit_stage + move.crit_stage)
		var crit_roll := BattleRules.roll(&"crit", 0, odds - 1)
		crit = crit_roll == 0
		var physical := move.category == MoveData.Category.PHYSICAL
		var atk_stat := Types.Stat.ATTACK if physical else Types.Stat.SP_ATTACK
		var def_stat := Types.Stat.DEFENSE if physical else Types.Stat.SP_DEFENSE
		var a := user.battle_stat(atk_stat, crit, false)
		var d := target.battle_stat(def_stat, false, crit)
		var rand := BattleRules.roll(&"damage_random", BattleRules.RANDOM_MIN, BattleRules.RANDOM_MAX)
		var burned := physical and user.creature.status == MoveData.Status.BURN
		var stab := move.type != Types.Type.NONE and user.has_type(move.type)
		var r := BattleRules.calc_damage(user.creature.level, power, a, d, burned, crit, rand, stab,
			BattleRules.type_tenths(move.type, target.creature.species.type_1),
			BattleRules.type_tenths(move.type, target.creature.species.type_2))
		dmg = r.damage
		steps = "%s; crit %s (roll %d of 1/%d, stage %d)" % [r.steps, "YES" if crit else "no", crit_roll, odds, user.crit_stage + move.crit_stage]
	var dealt := mini(dmg, target.creature.hp)
	hit_damage.append(dmg)
	Log.info("battle", "%s's %s on %s (%s): damage %d = %s; HP %d -> %d" % [user.label(), move.display_name,
		target.label(), "physical" if move.category == MoveData.Category.PHYSICAL else "special", dmg, steps,
		target.creature.hp, target.creature.hp - dealt])
	await ui.hit(target.side)
	await _deal(target, dmg)
	if crit:
		await _say("A critical hit!")
	return dealt


## Effects after a damaging hit: drain, recoil, Rollout, then the chance-based secondaries (§5).
func _after_hit(user: Battler, target: Battler, move: MoveData, dealt: int, is_struggle: bool) -> void:
	if is_struggle:
		var recoil := maxi(user.creature.max_hp() / BattleRules.STRUGGLE_RECOIL_DIVISOR, 1)
		Log.info("battle", "%s takes Struggle recoil %d (1/%d max HP)" % [user.label(), recoil, BattleRules.STRUGGLE_RECOIL_DIVISOR])
		await _deal(user, recoil)
		await _say("%s is hit with recoil!" % user.label(true))
		return
	match move.effect:
		MoveData.Effect.DRAIN:
			var pct := move.effect_amount if move.effect_amount > 0 else BattleRules.DEFAULT_DRAIN_PERCENT
			var heal := maxi(dealt * pct / 100, 1)
			Log.info("battle", "%s drains %d HP (%d%% of %d)" % [user.label(), heal, pct, dealt])
			await _heal(user, heal)
			await _say("%s had its energy drained!" % target.label(true))
		MoveData.Effect.RECOIL:
			var pct := move.effect_amount if move.effect_amount > 0 else BattleRules.DEFAULT_RECOIL_PERCENT
			var recoil := maxi(dealt * pct / 100, 1)
			Log.info("battle", "%s takes recoil %d (%d%% of %d)" % [user.label(), recoil, pct, dealt])
			await _deal(user, recoil)
			await _say("%s is hit with recoil!" % user.label(true))
		MoveData.Effect.ROLLOUT:
			user.rollout_hits += 1
			user.rollout_move = move
			if user.rollout_hits >= BattleRules.ROLLOUT_TURNS:
				Log.info("battle", "%s's Rollout ends after %d hits" % [user.label(), user.rollout_hits])
				_stop_rollout(user)
			else:
				Log.info("battle", "%s's Rollout continues (%d/%d)" % [user.label(), user.rollout_hits, BattleRules.ROLLOUT_TURNS])
		MoveData.Effect.STAT_CHANGE, MoveData.Effect.INFLICT_STATUS, MoveData.Effect.CONFUSE, MoveData.Effect.FLINCH:
			var on_self := move.effect_target == MoveData.EffectTarget.SELF
			if not on_self and target.is_fainted():
				return
			var r := BattleRules.roll(&"effect_chance", 0, 99)
			if r >= move.effect_chance:
				Log.info("battle", "%s's %s secondary effect: no (roll %d >= %d%%)" % [user.label(), move.display_name, r, move.effect_chance])
				return
			Log.info("battle", "%s's %s secondary effect: yes (roll %d < %d%%)" % [user.label(), move.display_name, r, move.effect_chance])
			var who := user if on_self else target
			match move.effect:
				MoveData.Effect.STAT_CHANGE:
					await _change_stages(who, move.stat_changes, false)
				MoveData.Effect.INFLICT_STATUS:
					await _inflict_status(who, move.status, move, false)
				MoveData.Effect.CONFUSE:
					await _confuse(who, false)
				MoveData.Effect.FLINCH:
					if who.moved_this_turn:
						Log.info("battle", "%s can't flinch: it already moved this turn" % who.label())
					else:
						who.flinched = true
						Log.info("battle", "%s will flinch" % who.label())


func _use_status_move(user: Battler, target: Battler, move: MoveData) -> void:
	var on_self := move.effect_target == MoveData.EffectTarget.SELF or move.effect == MoveData.Effect.HEAL
	if not on_self and not _hits(user, target, move):
		await _say("%s's attack missed!" % user.label(true))
		return
	var who := user if on_self else target
	match move.effect:
		MoveData.Effect.STAT_CHANGE:
			await _change_stages(who, move.stat_changes, true)
		MoveData.Effect.INFLICT_STATUS:
			# Thunder Wave-style: an Electric status move can't touch a type it has no effect on (§4).
			if move.type == Types.Type.ELECTRIC and BattleRules.effectiveness(move.type, who.creature.species) == 0:
				Log.info("battle", "%s: no effect on %s (type chart)" % [move.display_name, who.label()])
				await _say("It doesn't affect %s..." % who.label())
				return
			await _inflict_status(who, move.status, move, true)
		MoveData.Effect.CONFUSE:
			await _confuse(who, true)
		MoveData.Effect.LEECH_SEED:
			if who.has_type(Types.Type.GRASS) or who.seeded:
				Log.info("battle", "Leech Seed fails on %s: %s" % [who.label(), "Grass type" if not who.seeded else "already seeded"])
				await _say("%s evaded the attack!" % who.label(true) if who.has_type(Types.Type.GRASS) else "But it failed!")
				return
			who.seeded = true
			Log.info("battle", "%s is seeded" % who.label())
			await _say("%s was seeded!" % who.label(true))
		MoveData.Effect.HEAL:
			var c := user.creature
			if c.hp >= c.max_hp():
				Log.info("battle", "%s fails: HP full" % move.display_name)
				await _say("But it failed!")
				return
			var pct := move.effect_amount if move.effect_amount > 0 else BattleRules.DEFAULT_HEAL_PERCENT
			var amount := maxi(c.max_hp() * pct / 100, 1)
			Log.info("battle", "%s heals %d (%d%% of max)" % [user.label(), amount, pct])
			await _heal(user, amount)
			await _say("%s regained health!" % user.label(true))
		_:
			# Focus Energy-style: a status move with a crit stage raises the user's crit stage.
			if move.crit_stage > 0:
				if user.crit_stage > 0:
					Log.info("battle", "%s fails: crit stage already raised" % move.display_name)
					await _say("But it failed!")
					return
				user.crit_stage = move.crit_stage
				Log.info("battle", "%s's crit stage is now %d" % [user.label(), user.crit_stage])
				await _say("%s is getting pumped!" % user.label(true))
				return
			Log.info("battle", "%s has no effect to apply" % move.display_name)
			await _say("But nothing happened!")


## Applies stage changes, capped at ±6 (§1.3), with Gen IV wording.
func _change_stages(who: Battler, changes: Dictionary, from_status_move: bool) -> void:
	for key: Variant in changes:
		var stat := int(key)
		var delta := int(changes[key])
		if stat < 1 or stat > 7 or delta == 0:
			push_warning("[battle] bad stat change %s: %s" % [key, changes[key]])
			continue
		var before := who.stages[stat]
		var after := clampi(before + delta, -BattleRules.STAGE_LIMIT, BattleRules.STAGE_LIMIT)
		var stat_name: String = BattleRules.STAGE_NAMES[stat]
		if after == before:
			Log.info("battle", "%s's %s stays %+d (cap ±%d)" % [who.label(), stat_name, before, BattleRules.STAGE_LIMIT])
			if from_status_move:
				await _say("%s's %s won't go any %s!" % [who.label(true), stat_name, "higher" if delta > 0 else "lower"])
			continue
		who.stages[stat] = after
		Log.info("battle", "%s's %s %+d -> stage %+d" % [who.label(), stat_name, after - before, after])
		await ui.stat_flash(who.side, delta > 0)
		var how := ""
		if absi(after - before) >= 2:
			how = "sharply " if delta > 0 else "harshly "
		await _say("%s's %s %s%s!" % [who.label(true), stat_name, how, "rose" if delta > 0 else "fell"])


## Major status with Gen IV immunities (§4). Status moves say why they fail; secondaries stay quiet.
func _inflict_status(who: Battler, status: MoveData.Status, move: MoveData, from_status_move: bool) -> void:
	var c := who.creature
	var refusal := ""
	if c.status != MoveData.Status.NONE:
		refusal = "already has %s" % BattleRules.status_name(c.status)
	elif (status == MoveData.Status.POISON or status == MoveData.Status.BAD_POISON) and (who.has_type(Types.Type.POISON) or who.has_type(Types.Type.STEEL)):
		refusal = "Poison/Steel can't be poisoned"
	elif status == MoveData.Status.BURN and who.has_type(Types.Type.FIRE):
		refusal = "Fire can't be burned"
	elif status == MoveData.Status.FREEZE and who.has_type(Types.Type.ICE):
		refusal = "Ice can't be frozen"
	if not refusal.is_empty():
		Log.info("battle", "%s: %s not inflicted on %s (%s)" % [move.display_name, BattleRules.status_name(status), who.label(), refusal])
		if from_status_move:
			if c.status == status or (c.status == MoveData.Status.BAD_POISON and status == MoveData.Status.POISON):
				await _say("%s is already %s." % [who.label(true), _status_adjective(c.status)])
			else:
				await _say("But it failed!")
		return
	c.status = status
	c.status_turns = 0
	if status == MoveData.Status.SLEEP:
		c.status_turns = BattleRules.roll(&"sleep_turns", BattleRules.SLEEP_COUNTER_MIN, BattleRules.SLEEP_COUNTER_MAX)
	Log.info("battle", "%s is now %s%s" % [who.label(), BattleRules.status_name(status),
		(" (sleep counter %d)" % c.status_turns) if status == MoveData.Status.SLEEP else ""])
	ui.refresh_info(who)
	var text := {
		MoveData.Status.SLEEP: "%s fell asleep!",
		MoveData.Status.POISON: "%s was poisoned!",
		MoveData.Status.BAD_POISON: "%s was badly poisoned!",
		MoveData.Status.BURN: "%s was burned!",
		MoveData.Status.PARALYSIS: "%s is paralyzed! It may be unable to move!",
		MoveData.Status.FREEZE: "%s was frozen solid!",
	}
	await _say(text[status] % who.label(true))


func _status_adjective(status: MoveData.Status) -> String:
	return ["fine", "asleep", "poisoned", "poisoned", "burned", "paralyzed", "frozen"][status]


func _confuse(who: Battler, from_status_move: bool) -> void:
	if who.confusion_turns > 0:
		Log.info("battle", "%s is already confused" % who.label())
		if from_status_move:
			await _say("%s is already confused!" % who.label(true))
		return
	who.confusion_turns = BattleRules.roll(&"confusion_turns", BattleRules.CONFUSION_COUNTER_MIN, BattleRules.CONFUSION_COUNTER_MAX)
	Log.info("battle", "%s is confused (counter %d)" % [who.label(), who.confusion_turns])
	await _say("%s became confused!" % who.label(true))


func _stop_rollout(user: Battler) -> void:
	if user.rollout_hits > 0:
		Log.info("battle", "%s's Rollout stops" % user.label())
	user.rollout_hits = 0
	user.rollout_move = null


# --- HP changes and fainting -------------------------------------------------------------------

func _deal(who: Battler, amount: int) -> void:
	var before := who.creature.hp
	who.creature.hp = maxi(before - amount, 0)
	await ui.drain_hp(who, before, who.creature.hp)


func _heal(who: Battler, amount: int) -> void:
	var before := who.creature.hp
	who.creature.hp = mini(before + amount, who.creature.max_hp())
	await ui.drain_hp(who, before, who.creature.hp)


## Shows the faint once, and gives experience when a foe faints (§6).
var _fainted_shown: Array[Creature] = []


func _check_faint(who: Battler) -> void:
	if not who.is_fainted() or _fainted_shown.has(who.creature):
		return
	_fainted_shown.append(who.creature)
	_stop_rollout(who)
	who.confusion_turns = 0
	Log.info("battle", "%s fainted" % who.label())
	await ui.faint(who.side)
	await _say("%s fainted!" % who.label(true))
	if who.side == Battler.Side.FOE:
		await _give_exp(who.creature)
	else:
		_participants.erase(who.creature)


## §4 end of turn: poison, bad poison, burn, then Leech Seed, faster creature first.
func _end_of_turn() -> void:
	var order: Array[Battler] = [player, foe]
	if foe.turn_speed() > player.turn_speed():
		order = [foe, player]
	for b in order:
		if b.is_fainted():
			continue
		var c := b.creature
		var dmg := 0
		var text := ""
		match c.status:
			MoveData.Status.POISON:
				dmg = maxi(c.max_hp() / BattleRules.RESIDUAL_DIVISOR, 1)
				text = "%s is hurt by poison!"
			MoveData.Status.BAD_POISON:
				c.status_turns = mini(c.status_turns + 1, BattleRules.TOXIC_CAP)
				dmg = maxi(c.max_hp() * c.status_turns / BattleRules.TOXIC_DIVISOR, 1)
				text = "%s is hurt by poison!"
			MoveData.Status.BURN:
				dmg = maxi(c.max_hp() / BattleRules.RESIDUAL_DIVISOR, 1)
				text = "%s is hurt by its burn!"
		if dmg > 0:
			Log.info("battle", "%s takes %d from %s%s" % [b.label(), dmg, BattleRules.status_name(c.status),
				(" (toxic n=%d/16)" % c.status_turns) if c.status == MoveData.Status.BAD_POISON else " (1/8 max HP)"])
			await ui.hit(b.side)
			await _deal(b, dmg)
			await _say(text % b.label(true))
			await _check_faint(b)
	for b in order:
		var other := foe if b == player else player
		if b.seeded and not b.is_fainted():
			var sap := mini(maxi(b.creature.max_hp() / BattleRules.RESIDUAL_DIVISOR, 1), b.creature.hp)
			Log.info("battle", "Leech Seed saps %d from %s%s" % [sap, b.label(), "" if other.is_fainted() else " to " + other.label()])
			await _deal(b, sap)
			if not other.is_fainted():
				await _heal(other, sap)
			await _say("%s's health is sapped by Leech Seed!" % b.label(true))
			await _check_faint(b)


## After a turn: lose when nobody can fight, win when the last foe is down, else bring in replacements.
func _resolve_faints() -> int:
	if GameState.lead_creature() == null:
		return await _lose()
	if foe.is_fainted():
		if not is_trainer() or foe_index + 1 >= request.foes.size():
			return await _win()
	if player.is_fainted():
		await _replace_fainted_player()
	if foe.is_fainted():
		await _send_next_foe()
	return CONTINUE


func _replace_fainted_player() -> void:
	var picked: Variant = _ask(&"replace")
	var index: int
	while true:
		if picked != null:
			index = int(picked)
			picked = null
		else:
			index = await ui.choose_party("Choose a creature to send out.", false, null)
		if index >= 0 and index < GameState.party.size() and not GameState.party[index].is_fainted():
			break
		Log.info("battle", "replacement %d refused: fainted or out of range" % index)
		await _say("There's no will to battle!")
	await _send_out_player(index)


func _switch_player(party_index: int) -> void:
	Log.info("battle", "switch: %s out (stages reset from: %s), %s in" % [player.label(), player.describe_stages(),
		GameState.party[party_index].display_name()])
	if player.creature.status == MoveData.Status.BAD_POISON:
		player.creature.status_turns = 0
	await _say("Come back, %s!" % player.creature.display_name())
	await ui.withdraw(Battler.Side.PLAYER)
	await _send_out_player(party_index)


# --- Experience --------------------------------------------------------------------------------

func _give_exp(defeated: Creature) -> void:
	var takers: Array[Creature] = []
	for c in _participants:
		if not c.is_fainted() and GameState.party.has(c):
			takers.append(c)
	if takers.is_empty():
		Log.info("battle", "no experience: no participant still standing")
		return
	for c in takers:
		var traded := not c.original_trainer.is_empty() and c.original_trainer != GameState.player_name
		var gain := BattleRules.exp_gain(defeated.species.base_exp, defeated.level, is_trainer(), traded, takers.size())
		Log.info("battle", "%s gains %d exp = floor(%s%s × b %d × L %d / (7 × s %d))" % [c.display_name(), gain,
			"1.5 trainer" if is_trainer() else "1 wild", " × 1.5 traded" if traded else "",
			defeated.species.base_exp, defeated.level, takers.size()])
		_gain_evs(c, defeated.species)
		await _say("%s gained%s %d Exp. Points!" % [c.display_name(), " a boosted" if traded else "", gain])
		await _add_exp(c, gain)


## §6.3 EVs: the full yield to each participant, capped 255 per stat and 510 total.
func _gain_evs(c: Creature, from: Species) -> void:
	var gained: PackedStringArray = []
	for i in 6:
		if i >= from.ev_yield.size():
			break
		var total := 0
		for v in c.evs:
			total += v
		var add := mini(mini(from.ev_yield[i], BattleRules.EV_STAT_CAP - c.evs[i]), BattleRules.EV_TOTAL_CAP - total)
		if add > 0:
			c.evs[i] += add
			gained.append("%s +%d" % [Types.STAT_NAMES[i], add])
	Log.info("battle", "%s EVs: %s (now %s)" % [c.display_name(), ", ".join(gained) if not gained.is_empty() else "none (capped or no yield)", c.evs])


func _add_exp(c: Creature, gain: int) -> void:
	var cap := Growth.exp_for_level(c.species.growth_rate, 100)
	var target_exp := mini(c.exp + gain, cap)
	var active := player != null and player.creature == c
	while c.level < 100:
		var next := Growth.exp_for_level(c.species.growth_rate, c.level + 1)
		if target_exp < next:
			break
		if active:
			await ui.fill_exp(player, c.exp, next)
		c.exp = next
		await _level_up(c)
	if active:
		await ui.fill_exp(player, c.exp, target_exp)
	c.exp = target_exp


## §6.4 one level at a time: stats, HP gained, new moves.
func _level_up(c: Creature) -> void:
	var old: Array[int] = []
	for s in 6:
		old.append(c.stat(s as Types.Stat))
	c.level += 1
	var new: Array[int] = []
	for s in 6:
		new.append(c.stat(s as Types.Stat))
	c.hp = mini(c.hp + new[0] - old[0], new[0])
	Log.info("battle", "%s grew to Lv%d: %s" % [c.display_name(), c.level,
		", ".join(range(6).map(func(s: int) -> String: return "%s %d (%+d)" % [Types.STAT_NAMES[s], new[s], new[s] - old[s]]))])
	if player != null and player.creature == c:
		ui.refresh_info(player)
	await _say("%s grew to Lv. %d!" % [c.display_name(), c.level])
	await ui.show_stats(old, new)
	for move in c.species.moves_at(c.level):
		await _learn(c, move)


func _learn(c: Creature, move: MoveData) -> void:
	if c.moves.has(move):
		Log.info("battle", "%s already knows %s" % [c.display_name(), move.display_name])
		return
	if c.moves.size() < Creature.MAX_MOVES:
		c.moves.append(move)
		c.move_pp.append(move.pp)
		Log.info("battle", "%s learned %s (slot %d)" % [c.display_name(), move.display_name, c.moves.size()])
		await _say("%s learned %s!" % [c.display_name(), move.display_name])
		return
	var n := c.display_name()
	while true:
		await _say("%s is trying to learn %s." % [n, move.display_name])
		await _say("But %s can't learn more than four moves." % n)
		var slot: int
		var picked: Variant = _ask(&"learn", {"creature": c, "move": move})
		if picked != null:
			slot = int(picked)
		elif await ui.confirm("Delete an older move to make room for %s?" % move.display_name):
			var names: PackedStringArray = []
			for m in c.moves:
				names.append(m.display_name)
			slot = await ui.choose_list("Which move should be forgotten?", names, true)
		else:
			slot = -1
		if slot >= 0 and slot < c.moves.size():
			var old := c.moves[slot]
			c.moves[slot] = move
			c.move_pp[slot] = move.pp
			Log.info("battle", "%s forgot %s (slot %d) and learned %s" % [n, old.display_name, slot + 1, move.display_name])
			await _say("1, 2 and... ... Poof!")
			await _say("%s forgot %s." % [n, old.display_name])
			await _say("And... %s learned %s!" % [n, move.display_name])
			return
		if picked != null or await ui.confirm("Stop learning %s?" % move.display_name):
			Log.info("battle", "%s did not learn %s" % [n, move.display_name])
			await _say("%s did not learn %s." % [n, move.display_name])
			return


# --- Bag, catching and running -----------------------------------------------------------------

func _use_item(action: Dictionary) -> int:
	var item := BattleItem.find(action.item)
	if item.kind == BattleItem.Kind.HEAL:
		var c: Creature = GameState.party[int(action.get("target", GameState.party.find(player.creature)))]
		GameState.use_item(item.id)
		var before := c.hp
		c.hp = mini(c.hp + item.heal_hp, c.max_hp())
		Log.info("battle", "%s used on %s: HP %d -> %d (left in bag: %d)" % [item.display_name, c.display_name(), before, c.hp, GameState.bag.get(item.id, 0)])
		await _say("%s used a %s." % [GameState.player_name, item.display_name])
		if c == player.creature:
			await ui.drain_hp(player, before, c.hp)
		await _say("%s's HP was restored by %d point%s." % [c.display_name(), c.hp - before, "" if c.hp - before == 1 else "s"])
		return CONTINUE
	return await _throw_ball(item)


## §8 catch: X, then four shake checks against Y. The capsule wobbles 0–3 times.
func _throw_ball(item: BattleItem) -> int:
	GameState.use_item(item.id)
	await _say("%s threw a %s!" % [GameState.player_name, item.display_name])
	if is_trainer():
		Log.info("battle", "%s blocked: trainer-owned creature (capsule used up)" % item.display_name)
		await ui.throw_ball(item, -1, false)
		await _say("The Trainer blocked the %s!" % item.display_name)
		await _say("Don't be a thief!")
		return CONTINUE
	var c := foe.creature
	var x := BattleRules.catch_value(c.max_hp(), c.hp, c.species.catch_rate, item.ball_tenths, c.status)
	var shakes := 0
	var rolls: PackedStringArray = []
	if x >= BattleRules.CATCH_GUARANTEED:
		shakes = BattleRules.CATCH_SHAKE_CHECKS
		Log.info("battle", "catch %s with %s: X %d >= 255, caught outright (HP %d/%d, rate %d, ball ×%.1f, %s)" % [c.display_name(),
			item.display_name, x, c.hp, c.max_hp(), c.species.catch_rate, item.ball_tenths / 10.0, BattleRules.status_name(c.status)])
	else:
		var y := BattleRules.shake_threshold(x)
		for i in BattleRules.CATCH_SHAKE_CHECKS:
			var r := BattleRules.roll(&"catch_shake", 0, BattleRules.CATCH_SHAKE_ROLL_MAX)
			rolls.append("%d%s" % [r, "<" if r < y else ">="])
			if r >= y:
				break
			shakes += 1
		Log.info("battle", "catch %s with %s: X %d, Y %d, shake rolls [%s] -> %d/4 (HP %d/%d, rate %d, ball ×%.1f, %s)" % [c.display_name(),
			item.display_name, x, y, ", ".join(rolls), shakes, c.hp, c.max_hp(), c.species.catch_rate, item.ball_tenths / 10.0, BattleRules.status_name(c.status)])
	var caught := shakes >= BattleRules.CATCH_SHAKE_CHECKS
	await ui.throw_ball(item, mini(shakes, 3), caught)
	if not caught:
		await _say(["Oh, no! The creature broke free!", "Aww! It appeared to be caught!",
			"Aargh! Almost had it!", "Shoot! It was so close, too!"][mini(shakes, 3)])
		return CONTINUE
	await _say("Gotcha! %s was caught!" % c.display_name())
	_clear_battle_status(c)
	if GameState.add_to_party(c):
		Log.info("battle", "caught %s joins the party" % c.describe())
	else:
		Log.info("battle", "caught %s, but the party is full: no storage yet, it is let go" % c.display_name())
		await _say("But the party is full! %s can't come along yet." % c.display_name())
	return Battles.Result.CAUGHT


## §7.4 running away from a wild battle.
func _try_run() -> bool:
	escape_attempts += 1
	var a := player.creature.stat(Types.Stat.SPEED)
	var b := foe.creature.stat(Types.Stat.SPEED)
	var f := BattleRules.escape_threshold(a, b, escape_attempts)
	var ok: bool
	if f < 0:
		ok = true
		Log.info("battle", "run: escaped for sure (speed %d vs %d, attempt %d)" % [a, b, escape_attempts])
	else:
		var r := BattleRules.roll(&"escape", 0, BattleRules.ESCAPE_ROLL_MAX)
		ok = r < f
		Log.info("battle", "run: %s (roll %d %s F %d = %d×128/%d + 30×%d)" % ["escaped" if ok else "failed", r,
			"<" if ok else ">=", f, a, b, escape_attempts])
	if ok:
		await _say("Got away safely!")
	else:
		await _say("Can't escape!")
	return ok


# --- Ending ------------------------------------------------------------------------------------

func _win() -> int:
	if is_trainer():
		var prize := BattleRules.prize_money(request.prize_base, request.foes)
		Log.info("battle", "won against %s: prize %d = base %d × Lv%d (last creature)" % [request.trainer_name, prize,
			request.prize_base, request.foes[request.foes.size() - 1].level])
		await ui.show_trainer_again()
		await _say("%s defeated %s!" % [GameState.player_name, request.trainer_name])
		if not request.defeat_line.is_empty():
			await _say(request.defeat_line)
		if prize > 0:
			GameState.add_money(prize, "beat %s" % request.trainer_name)
			await _say("%s got $%d for winning!" % [GameState.player_name, prize])
	else:
		Log.info("battle", "won: the wild %s fainted" % foe.creature.display_name())
	return Battles.Result.WON


func _lose() -> int:
	Log.info("battle", "lost: no creature left that can fight")
	await _say("%s is out of usable creatures!" % GameState.player_name)
	if request.loss_continues:
		Log.info("battle", "loss continues the story: no money lost, no whiteout; party healed")
		GameState.heal_party("story battle lost")
		return Battles.Result.LOST
	var badges := int(GameState.flags.get(&"badges", 0))
	var highest := 0
	for c in GameState.party:
		highest = maxi(highest, c.level)
	var lost := BattleRules.whiteout_money(badges, highest, GameState.money)
	Log.info("battle", "whiteout: lose %d = base %d (%d badges) × Lv%d, capped at %d" % [lost,
		BattleRules.WHITEOUT_BASE[clampi(badges, 0, 8)], badges, highest, GameState.money])
	if lost > 0:
		GameState.add_money(-lost, "whiteout")
		await _say("%s panicked and lost $%d..." % [GameState.player_name, lost])
	await _say("... ... ... %s whited out!" % GameState.player_name)
	GameState.heal_party("whiteout")
	GameState.set_flag(&"whited_out", true)
	return Battles.Result.LOST


## After any battle: volatile state is gone and bad poison turns into plain poison (Gen IV).
func _after_battle(result: Battles.Result) -> void:
	for c in GameState.party:
		_clear_battle_status(c)
	Log.info("battle", "result %s; party: %s" % [Battles.Result.keys()[result],
		", ".join(GameState.party.map(func(c: Creature) -> String: return "%s %s" % [c.describe(), BattleRules.status_name(c.status)]))])


func _clear_battle_status(c: Creature) -> void:
	if c.status == MoveData.Status.BAD_POISON:
		c.status = MoveData.Status.POISON
		c.status_turns = 0


func _say(text: String) -> void:
	Log.info("battle", "say: \"%s\"" % text)
	await ui.say(text)
