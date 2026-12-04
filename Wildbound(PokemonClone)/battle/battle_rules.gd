class_name BattleRules
extends RefCounted
## The Gen IV battle math: type chart, stat stages, accuracy, damage, crits, catching, running,
## experience and money. Pure functions over integers; every random draw goes through roll().
## Numbers follow design/REFERENCE.md; each constant names its section.

## §1.3 stat stages and §1.4 accuracy/evasion stages are capped at ±6.
const STAGE_LIMIT := 6
## stat_changes keys besides Types.Stat (MoveData.stat_changes).
const STAGE_ACCURACY := 6
const STAGE_EVASION := 7
const STAGE_NAMES := ["HP", "Attack", "Defense", "Sp. Atk", "Sp. Def", "Speed", "accuracy", "evasiveness"]
## §1.4 combined accuracy stage −6..+6 → multiplier ×/100 (Gen III–IV: +4 is 250).
const ACCURACY_TABLE := [33, 36, 43, 50, 60, 75, 100, 133, 166, 200, 250, 266, 300]
## §2.3 crit chance 1/n by crit stage 0, 1, 2, 3, 4+.
const CRIT_ODDS := [16, 8, 4, 3, 2]
## §2.2 critical hit multiplier (Gen II–V).
const CRIT_MULTIPLIER := 2
## §2.1 random factor R, integer percent.
const RANDOM_MIN := 85
const RANDOM_MAX := 100
## §2.2 STAB ×1.5, in tenths.
const STAB_TENTHS := 15
## §4 status numbers.
const PARALYSIS_FULL_STOP_PERCENT := 25
const PARALYSIS_SPEED_DIVISOR := 4
const FREEZE_THAW_PERCENT := 20
const CONFUSION_SELF_HIT_PERCENT := 50
const CONFUSION_SELF_HIT_POWER := 40
## Sleep and confusion counters 2–5 (1–4 turns unable to act / confused).
const SLEEP_COUNTER_MIN := 2
const SLEEP_COUNTER_MAX := 5
const CONFUSION_COUNTER_MIN := 2
const CONFUSION_COUNTER_MAX := 5
## Poison and burn 1/8 max HP; bad poison n/16, n capped at 15. Leech Seed 1/8.
const RESIDUAL_DIVISOR := 8
const TOXIC_DIVISOR := 16
const TOXIC_CAP := 15
## §5 Struggle: typeless 50 power, recoil 1/4 of max HP (Gen IV, unconfirmed).
const STRUGGLE_POWER := 50
const STRUGGLE_RECOIL_DIVISOR := 4
## §5 multi-hit 2–5: 2 = 37.5 %, 3 = 37.5 %, 4 = 12.5 %, 5 = 12.5 % (rolled 0..7).
const MULTI_HIT_TABLE := [2, 2, 2, 3, 3, 3, 4, 5]
## Defaults when a move leaves effect_amount at 0: drain 50 %, recoil 25 % (Take Down), heal 50 %.
const DEFAULT_DRAIN_PERCENT := 50
const DEFAULT_RECOIL_PERCENT := 25
const DEFAULT_HEAL_PERCENT := 50
## §4 Rollout: 5 turns, power doubles each hit, ×2 after Defense Curl.
const ROLLOUT_TURNS := 5
## §7.4 running away.
const ESCAPE_SCALE := 128
const ESCAPE_PER_ATTEMPT := 30
const ESCAPE_ROLL_MAX := 255
## §8 catching.
const CATCH_GUARANTEED := 255
const CATCH_SHAKE_CHECKS := 4
const CATCH_SHAKE_ROLL_MAX := 65535
## §8 status bonus in tenths: sleep/freeze ×2, paralysis/poison/burn ×1.5.
const CATCH_STATUS_SLEEP_TENTHS := 20
const CATCH_STATUS_OTHER_TENTHS := 15
## §6.1 experience: trainer-owned ×1.5, traded ×1.5 (written as halves).
const EXP_TRAINER_HALVES := 3
const EXP_TRADED_HALVES := 3
const EXP_DIVISOR := 7
## §1.1 EV caps (Gen IV).
const EV_STAT_CAP := 255
const EV_TOTAL_CAP := 510
## §9.3 whiteout money base by badge count.
const WHITEOUT_BASE := [8, 16, 24, 36, 48, 60, 80, 100, 120]

## §2.4 type chart, attacker → {defender: tenths}. Keyed by enum name so the order never matters.
## Only non-normal entries: 20 super effective, 5 not very effective, 0 no effect.
const CHART := {
	"NORMAL": {"ROCK": 5, "GHOST": 0, "STEEL": 5},
	"FIRE": {"FIRE": 5, "WATER": 5, "GRASS": 20, "ICE": 20, "BUG": 20, "ROCK": 5, "DRAGON": 5, "STEEL": 20},
	"WATER": {"FIRE": 20, "WATER": 5, "GRASS": 5, "GROUND": 20, "ROCK": 20, "DRAGON": 5},
	"ELECTRIC": {"WATER": 20, "ELECTRIC": 5, "GRASS": 5, "GROUND": 0, "FLYING": 20, "DRAGON": 5},
	"GRASS": {"FIRE": 5, "WATER": 20, "GRASS": 5, "POISON": 5, "GROUND": 20, "FLYING": 5, "BUG": 5, "ROCK": 20, "DRAGON": 5, "STEEL": 5},
	"ICE": {"FIRE": 5, "WATER": 5, "GRASS": 20, "ICE": 5, "GROUND": 20, "FLYING": 20, "DRAGON": 20, "STEEL": 5},
	"FIGHTING": {"NORMAL": 20, "ICE": 20, "POISON": 5, "FLYING": 5, "PSYCHIC": 5, "BUG": 5, "ROCK": 20, "GHOST": 0, "DARK": 20, "STEEL": 20},
	"POISON": {"GRASS": 20, "POISON": 5, "GROUND": 5, "ROCK": 5, "GHOST": 5, "STEEL": 0},
	"GROUND": {"FIRE": 20, "ELECTRIC": 20, "GRASS": 5, "POISON": 20, "FLYING": 0, "BUG": 5, "ROCK": 20, "STEEL": 20},
	"FLYING": {"ELECTRIC": 5, "GRASS": 20, "FIGHTING": 20, "BUG": 20, "ROCK": 5, "STEEL": 5},
	"PSYCHIC": {"FIGHTING": 20, "POISON": 20, "PSYCHIC": 5, "DARK": 0, "STEEL": 5},
	"BUG": {"FIRE": 5, "GRASS": 20, "FIGHTING": 5, "POISON": 5, "FLYING": 5, "PSYCHIC": 20, "GHOST": 5, "DARK": 20, "STEEL": 5},
	"ROCK": {"FIRE": 20, "ICE": 20, "FIGHTING": 5, "GROUND": 5, "FLYING": 20, "BUG": 20, "STEEL": 5},
	"GHOST": {"NORMAL": 0, "PSYCHIC": 20, "GHOST": 20, "DARK": 5, "STEEL": 5},
	"DRAGON": {"DRAGON": 20, "STEEL": 5},
	"DARK": {"FIGHTING": 5, "PSYCHIC": 20, "GHOST": 20, "DARK": 5, "STEEL": 5},
	"STEEL": {"FIRE": 5, "WATER": 5, "ELECTRIC": 5, "ICE": 20, "ROCK": 20, "STEEL": 5},
}

## Test hook: roll name -> value or Array of values used instead of the RNG (consumed in order).
## Scenarios set it and must clear it (clear_forced()).
static var forced: Dictionary = {}

static var _struggle: MoveData


## A random integer lo..hi from GameState.rng, unless a scenario forced this roll.
static func roll(roll_name: StringName, lo: int, hi: int) -> int:
	if forced.has(roll_name):
		var value: Variant = forced[roll_name]
		if value is Array:
			var queue: Array = value
			var v: int = int(queue.pop_front())
			if queue.is_empty():
				forced.erase(roll_name)
			Log.info("battle", "roll %s forced to %d" % [roll_name, v])
			return v
		Log.info("battle", "roll %s forced to %d" % [roll_name, int(value)])
		return int(value)
	return GameState.rng.randi_range(lo, hi)


static func clear_forced() -> void:
	forced.clear()


## Type effectiveness of one attacking type on one defending type, in tenths (20, 10, 5, 0).
static func type_tenths(attack: Types.Type, defend: Types.Type) -> int:
	if attack == Types.Type.NONE or defend == Types.Type.NONE:
		return 10
	var row: Dictionary = CHART.get(Types.Type.keys()[attack], {})
	return int(row.get(Types.Type.keys()[defend], 10))


## Combined effectiveness on a creature's two types, in hundredths (400, 200, 100, 50, 25, 0).
static func effectiveness(attack: Types.Type, species: Species) -> int:
	return type_tenths(attack, species.type_1) * type_tenths(attack, species.type_2)


static func effectiveness_word(hundredths: int) -> String:
	if hundredths == 0:
		return "no effect"
	if hundredths > 100:
		return "super effective"
	if hundredths < 100:
		return "not very effective"
	return "normal"


## §1.3 stat stage multiplier as [numerator, denominator].
static func stage_ratio(stage: int) -> Vector2i:
	return Vector2i(maxi(2, 2 + stage), maxi(2, 2 - stage))


static func apply_stage(value: int, stage: int) -> int:
	var r := stage_ratio(stage)
	return value * r.x / r.y


## §1.4 hit threshold: the move hits if roll(0..99) < this.
static func accuracy_threshold(move_accuracy: int, accuracy_stage: int, evasion_stage: int) -> int:
	var combined := clampi(accuracy_stage - evasion_stage, -STAGE_LIMIT, STAGE_LIMIT)
	return move_accuracy * ACCURACY_TABLE[combined + STAGE_LIMIT] / 100


static func crit_odds(stage: int) -> int:
	return CRIT_ODDS[clampi(stage, 0, CRIT_ODDS.size() - 1)]


## §2.1 Gen IV damage, floor after every step. Returns {damage, steps (text)}.
## type_1_tenths/type_2_tenths: effectiveness on each defender type (10 when it has none).
static func calc_damage(level: int, power: int, attack: int, defense: int, burned: bool, crit: bool,
		random_percent: int, stab: bool, type_1_tenths: int, type_2_tenths: int) -> Dictionary:
	var defense_safe := maxi(defense, 1)
	var base := ((level * 2 / 5 + 2) * power * attack / 50) / defense_safe
	var dmg := base
	if burned:
		dmg = dmg / 2
	dmg += 2
	var steps := "base %d (L%d P%d A%d D%d)" % [base, level, power, attack, defense_safe]
	if burned:
		steps += " × burn 0.5"
	steps += " +2 = %d" % dmg
	if crit:
		dmg *= CRIT_MULTIPLIER
		steps += " × crit 2 = %d" % dmg
	dmg = dmg * random_percent / 100
	steps += " × random %d%% = %d" % [random_percent, dmg]
	if stab:
		dmg = dmg * STAB_TENTHS / 10
		steps += " × STAB 1.5 = %d" % dmg
	dmg = dmg * type_1_tenths / 10
	dmg = dmg * type_2_tenths / 10
	var hundredths := type_1_tenths * type_2_tenths
	if hundredths != 100:
		steps += " × type %.2f (%s) = %d" % [hundredths / 100.0, effectiveness_word(hundredths), dmg]
	if dmg == 0 and hundredths > 0:
		dmg = 1
		steps += " → min 1"
	return {"damage": dmg, "steps": steps}


## §4 Speed used for turn order: stat × stage, paralysis quarters it.
static func turn_speed(raw_speed: int, stage: int, paralyzed: bool) -> int:
	var s := apply_stage(raw_speed, stage)
	if paralyzed:
		s /= PARALYSIS_SPEED_DIVISOR
	return s


## §7.4 escape odds: -1 when escape is certain, else the threshold F for roll(0..255) < F.
static func escape_threshold(player_speed: int, foe_speed: int, attempts: int) -> int:
	var b := maxi(foe_speed, 1)
	if player_speed >= b:
		return -1
	var f := player_speed * ESCAPE_SCALE / b + ESCAPE_PER_ATTEMPT * attempts
	return -1 if f > ESCAPE_ROLL_MAX else f


## §8 catch value X. ball_tenths: Capsule 10, Great Capsule 15.
static func catch_value(max_hp: int, hp: int, catch_rate: int, ball_tenths: int, status: MoveData.Status) -> int:
	var x := (3 * max_hp - 2 * hp) * catch_rate * ball_tenths / 10 / (3 * max_hp)
	match status:
		MoveData.Status.SLEEP, MoveData.Status.FREEZE:
			x = x * CATCH_STATUS_SLEEP_TENTHS / 10
		MoveData.Status.PARALYSIS, MoveData.Status.POISON, MoveData.Status.BAD_POISON, MoveData.Status.BURN:
			x = x * CATCH_STATUS_OTHER_TENTHS / 10
	return maxi(x, 1)


## §8 shake threshold Y: each of 4 checks passes if roll(0..65535) < Y.
static func shake_threshold(x: int) -> int:
	var inner := int(sqrt(float(16711680 / x)))
	var outer := int(sqrt(float(inner)))
	return 1048560 / maxi(outer, 1)


## §6.1 experience for one participant: floor(a·t·b·e·L / (7·s)), a and t as halves.
static func exp_gain(base_exp: int, foe_level: int, trainer: bool, traded: bool, participants: int) -> int:
	var a := EXP_TRAINER_HALVES if trainer else 2
	var t := EXP_TRADED_HALVES if traded else 2
	return base_exp * foe_level * a * t / (EXP_DIVISOR * maxi(participants, 1) * 4)


## §9.2 prize = base payout × the level of the trainer's LAST creature.
static func prize_money(prize_base: int, foes: Array[Creature]) -> int:
	if foes.is_empty():
		return 0
	return prize_base * foes[foes.size() - 1].level


## §9.3 money lost on whiteout: badge base × highest party level, capped at what the player has.
static func whiteout_money(badges: int, highest_level: int, money: int) -> int:
	return mini(WHITEOUT_BASE[clampi(badges, 0, WHITEOUT_BASE.size() - 1)] * highest_level, money)


## §5 Struggle, used when no move has PP left.
static func struggle() -> MoveData:
	if _struggle == null:
		_struggle = MoveData.new()
		_struggle.id = &"struggle"
		_struggle.display_name = "Struggle"
		_struggle.type = Types.Type.NONE
		_struggle.category = MoveData.Category.PHYSICAL
		_struggle.power = STRUGGLE_POWER
		_struggle.accuracy = 0
		_struggle.pp = 1
	return _struggle


static func status_name(status: MoveData.Status) -> String:
	return ["OK", "SLP", "PSN", "PSN", "BRN", "PAR", "FRZ"][status]
