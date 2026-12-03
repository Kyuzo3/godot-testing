## Writes the battle's own test moves and species to battle/test_data/ (the real ones come from
## the creatures agent). Run once headless as a scenario node so autoload names compile:
##   powershell -File .claude/scripts/play.ps1 -Scenario res://battle/test_data/build_test_data.gd
extends Node

const DIR := "res://battle/test_data/"
const P := MoveData.Category.PHYSICAL
const S := MoveData.Category.SPECIAL
const ST := MoveData.Category.STATUS
const T := Types.Type


func _ready() -> void:
	var m := {}
	m.strike = _move("t_strike", "Strike", T.NORMAL, P, 40, 100, 35)
	m.quick = _move("t_quick", "Quick Jab", T.NORMAL, P, 40, 100, 30, {"priority": 1})
	m.water_jet = _move("t_water_jet", "Water Jet", T.WATER, S, 40, 100, 25)
	m.ember = _move("t_ember", "Cinder", T.FIRE, S, 40, 100, 25, {"effect": MoveData.Effect.INFLICT_STATUS, "status": MoveData.Status.BURN, "effect_chance": 10})
	m.growl = _move("t_growl", "Snarl", T.NORMAL, ST, 0, 100, 40, {"effect": MoveData.Effect.STAT_CHANGE, "stat_changes": {Types.Stat.ATTACK: -1}})
	m.harden = _move("t_harden", "Brace", T.NORMAL, ST, 0, 0, 30, {"effect": MoveData.Effect.STAT_CHANGE, "effect_target": MoveData.EffectTarget.SELF, "stat_changes": {Types.Stat.DEFENSE: 1}})
	m.sleep_dust = _move("t_sleep_dust", "Doze Dust", T.GRASS, ST, 0, 75, 15, {"effect": MoveData.Effect.INFLICT_STATUS, "status": MoveData.Status.SLEEP})
	m.toxic = _move("t_toxic", "Venom Mist", T.POISON, ST, 0, 85, 10, {"effect": MoveData.Effect.INFLICT_STATUS, "status": MoveData.Status.BAD_POISON})
	m.shock_wave = _move("t_shock_wave", "Static Pulse", T.ELECTRIC, ST, 0, 100, 20, {"effect": MoveData.Effect.INFLICT_STATUS, "status": MoveData.Status.PARALYSIS})
	m.confuse = _move("t_confuse", "Dizzy Light", T.GHOST, ST, 0, 100, 10, {"effect": MoveData.Effect.CONFUSE})
	m.headbutt = _move("t_headbutt", "Head Knock", T.NORMAL, P, 70, 100, 15, {"effect": MoveData.Effect.FLINCH, "effect_chance": 30})
	m.drain = _move("t_drain", "Sap", T.GRASS, S, 20, 100, 25, {"effect": MoveData.Effect.DRAIN, "effect_amount": 50})
	m.take_down = _move("t_take_down", "Ram", T.NORMAL, P, 90, 85, 20, {"effect": MoveData.Effect.RECOIL, "effect_amount": 25})
	m.fury = _move("t_fury", "Peck Flurry", T.NORMAL, P, 15, 85, 20, {"effect": MoveData.Effect.MULTI_HIT, "effect_amount": 5})
	m.focus = _move("t_focus", "Focus", T.NORMAL, ST, 0, 0, 30, {"crit_stage": 2, "effect_target": MoveData.EffectTarget.SELF})
	m.seed = _move("t_seed", "Leech Sprout", T.GRASS, ST, 0, 90, 10, {"effect": MoveData.Effect.LEECH_SEED})
	m.mega = _move("t_mega", "Test Smash", T.NORMAL, P, 250, 0, 40)
	m.rollout = _move("t_rollout", "Tumble", T.ROCK, P, 30, 90, 20, {"effect": MoveData.Effect.ROLLOUT})
	m.recover = _move("t_recover", "Mend", T.NORMAL, ST, 0, 0, 10, {"effect": MoveData.Effect.HEAL, "effect_amount": 50, "effect_target": MoveData.EffectTarget.SELF})
	m.sonic = _move("t_sonic", "Sonic Ping", T.NORMAL, S, 0, 90, 20, {"effect": MoveData.Effect.FIXED_DAMAGE, "effect_amount": 20})

	_species("t_aqua", "Aquatest", T.WATER, T.NONE, [50, 65, 64, 44, 48, 43], Species.GrowthRate.MEDIUM_SLOW, 63, 45,
		[1, m.strike, 1, m.growl, 1, m.water_jet, 1, m.mega, 6, m.headbutt], [0, 0, 0, 0, 0, 1])
	_species("t_flare", "Flaretest", T.FIRE, T.NONE, [39, 52, 43, 60, 50, 65], Species.GrowthRate.MEDIUM_SLOW, 62, 45,
		[1, m.strike, 1, m.ember], [0, 0, 0, 0, 0, 1])
	_species("t_pup", "Puptest", T.NORMAL, T.NONE, [35, 46, 34, 35, 45, 20], Species.GrowthRate.MEDIUM_FAST, 50, 255,
		[1, m.strike, 3, m.growl], [0, 1, 0, 0, 0, 0])
	_species("t_mole", "Moletest", T.GROUND, T.ROCK, [40, 50, 50, 30, 30, 30], Species.GrowthRate.MEDIUM_FAST, 55, 190,
		[1, m.strike], [0, 0, 1, 0, 0, 0])
	print("battle test data: built")
	get_tree().quit()


func _move(id: String, display: String, type: Types.Type, category: MoveData.Category, power: int,
		accuracy: int, pp: int, extra: Dictionary = {}) -> MoveData:
	var move := MoveData.new()
	move.id = StringName(id)
	move.display_name = display
	move.type = type
	move.category = category
	move.power = power
	move.accuracy = accuracy
	move.pp = pp
	for key: String in extra:
		move.set(key, extra[key])
	var path := DIR + "moves/" + id + ".tres"
	ResourceSaver.save(move, path)
	return load(path) as MoveData


func _species(id: String, display: String, type_1: Types.Type, type_2: Types.Type, stats: Array, growth: Species.GrowthRate,
		base_exp: int, catch_rate: int, learn: Array, evs: Array) -> void:
	var s := Species.new()
	s.id = StringName(id)
	s.display_name = display
	s.type_1 = type_1
	s.type_2 = type_2
	s.base_hp = stats[0]
	s.base_attack = stats[1]
	s.base_defense = stats[2]
	s.base_sp_attack = stats[3]
	s.base_sp_defense = stats[4]
	s.base_speed = stats[5]
	s.growth_rate = growth
	s.base_exp = base_exp
	s.catch_rate = catch_rate
	s.ev_yield = PackedInt32Array(evs)
	var entries: Array[LearnEntry] = []
	for i in range(0, learn.size(), 2):
		var e := LearnEntry.new()
		e.level = learn[i]
		e.move = learn[i + 1]
		entries.append(e)
	s.learnset = entries
	ResourceSaver.save(s, DIR + "species/" + id + ".tres")
