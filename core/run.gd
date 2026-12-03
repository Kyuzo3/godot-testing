extends Node
## Autoload `Run`: the state of one run and the signals parts of the game use to talk.
## Gold, team experience and level, elapsed time and difficulty, and the stage objective.
## The teleporter, the director and the HUD never call each other: they go through these signals.

signal gold_changed(gold: int)
signal xp_changed(xp: float, needed: float, level: int)
signal leveled_up(level: int)
signal difficulty_changed(coefficient: float, tier: String)
signal objective_changed(text: String)
## The hero is in the scene and ready. Items, the HUD and the camera hook up here.
signal hero_spawned(hero: Actor)
## The teleporter started charging. The director spawns the boss and keeps spawning.
signal teleporter_event_started(teleporter: Node3D)
## The director spawned a boss for the teleporter event.
signal boss_spawned(boss: Actor)
## All bosses of the event are dead.
signal bosses_defeated
## The teleporter is fully charged.
signal teleporter_charged
## The hero used the charged teleporter with the bosses dead. In this prototype that wins the run.
signal stage_cleared
signal run_ended(won: bool)

const RULES: RunRules = preload("res://core/run_rules.tres")

var hero: Actor
var gold: int = 0
var xp: float = 0.0
var level: int = 1
var elapsed: float = 0.0
var stages_completed: int = 0
var player_count: int = 1
var running: bool = false
var difficulty: float = 1.0
var _tier: String = ""


func start_run() -> void:
	gold = RULES.starting_gold
	xp = 0.0
	level = 1
	elapsed = 0.0
	stages_completed = 0
	running = true
	_tier = ""
	_update_difficulty()
	Log.info("run", "started: gold %d, difficulty %.2f (%s)" % [gold, difficulty, _tier])
	gold_changed.emit(gold)
	xp_changed.emit(xp, xp_needed(), level)


func register_hero(new_hero: Actor) -> void:
	hero = new_hero
	hero.stats.level = level
	Log.info("run", "hero spawned: %s, %s" % [hero.display_name, hero.stats.describe()])
	hero_spawned.emit(hero)


func _process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	_update_difficulty()


func _player_factor() -> float:
	return 1.0 + 0.3 * (player_count - 1)


func _update_difficulty() -> void:
	var time_factor := RULES.time_factor_per_minute * RULES.difficulty_value
	difficulty = (_player_factor() + time_factor * elapsed / 60.0) * pow(RULES.stage_factor, stages_completed)
	var minutes_per_tier := RULES.minutes_per_tier * 2.0 / RULES.difficulty_value
	var tier_index := int(elapsed / 60.0 / minutes_per_tier)
	var tier: String = RULES.tier_names[mini(tier_index, RULES.tier_names.size() - 1)]
	if tier != _tier:
		_tier = tier
		Log.info("run", "difficulty tier %s at %.0f s (coefficient %.2f, monster level %d)" % [tier, elapsed, difficulty, monster_level()])
		difficulty_changed.emit(difficulty, tier)


func tier_name() -> String:
	return _tier


## Level monsters spawn at, from difficulty.
func monster_level() -> int:
	return 1 + int((difficulty - _player_factor()) / RULES.coefficient_per_monster_level)


## Price of an interactable with this base cost at the current difficulty.
func scaled_cost(base_cost: int) -> int:
	return int(round(base_cost * pow(difficulty, RULES.cost_scaling_exponent)))


func add_gold(amount: int, reason: String) -> void:
	if amount <= 0:
		return
	gold += amount
	Log.info("run", "gold +%d (%s), now %d" % [amount, reason, gold])
	gold_changed.emit(gold)


## Spends gold if there is enough. Logs either way.
func spend_gold(amount: int, reason: String) -> bool:
	if gold < amount:
		Log.info("run", "gold refused for %s: costs %d, have %d" % [reason, amount, gold])
		return false
	gold -= amount
	Log.info("run", "gold -%d (%s), now %d" % [amount, reason, gold])
	gold_changed.emit(gold)
	return true


func xp_needed() -> float:
	return RULES.xp_first_level * pow(RULES.xp_growth, level - 1)


func add_xp(amount: float, reason: String) -> void:
	if amount <= 0.0:
		return
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		Log.info("run", "level up to %d (%s)" % [level, reason])
		if hero != null:
			hero.stats.level = level
			Log.info("run", "hero stats now %s" % hero.stats.describe())
		leveled_up.emit(level)
	xp_changed.emit(xp, xp_needed(), level)


func set_objective(text: String) -> void:
	Log.info("run", "objective: %s" % text)
	objective_changed.emit(text)


func end_run(won: bool, reason: String) -> void:
	if not running:
		return
	running = false
	Log.info("run", "ended (%s): %s at %.0f s, level %d, gold %d" % ["win" if won else "loss", reason, elapsed, level, gold])
	run_ended.emit(won)
