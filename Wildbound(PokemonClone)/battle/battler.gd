class_name Battler
extends RefCounted
## A creature while it is out in battle: its stat stages and volatile state (confusion, flinch,
## Leech Seed, Rollout). Major status, HP and PP live on the Creature and outlast the battle.
## A new Battler is made at each send-out, so switching out resets everything here (§1.3).

enum Side { PLAYER, FOE }

var creature: Creature
var side: int
var wild: bool = false
## Stages by key: 1..5 = Types.Stat, 6 accuracy, 7 evasion (index 0 unused).
var stages: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0, 0]
var crit_stage: int = 0
var confusion_turns: int = 0
var flinched: bool = false
var seeded: bool = false
var curled: bool = false
## Rollout: consecutive hits so far, and the move locked in while > 0.
var rollout_hits: int = 0
var rollout_move: MoveData
var moved_this_turn: bool = false


func _init(c: Creature, s: int, is_wild: bool = false) -> void:
	creature = c
	side = s
	wild = is_wild


## Name as the text box says it: "Ripplet", "the wild Nibblet", "the foe's Peckit".
func label(capital: bool = false) -> String:
	var n := creature.display_name()
	if side == Side.PLAYER:
		return n
	var prefix := "wild " if wild else "foe's "
	return ("The " if capital else "the ") + prefix + n


func is_fainted() -> bool:
	return creature.is_fainted()


## A stat with its stage applied. A crit ignores the attacker's drops and the defender's boosts (§2.2).
func battle_stat(which: Types.Stat, ignore_drops: bool = false, ignore_boosts: bool = false) -> int:
	var stage := stages[which]
	if ignore_drops and stage < 0:
		stage = 0
	if ignore_boosts and stage > 0:
		stage = 0
	return BattleRules.apply_stage(creature.stat(which), stage)


func turn_speed() -> int:
	return BattleRules.turn_speed(creature.stat(Types.Stat.SPEED), stages[Types.Stat.SPEED],
		creature.status == MoveData.Status.PARALYSIS)


func has_type(type: Types.Type) -> bool:
	return creature.species.has_type(type)


## Moves that still have PP, by index.
func usable_moves() -> Array[int]:
	var found: Array[int] = []
	for i in creature.moves.size():
		if creature.move_pp[i] > 0:
			found.append(i)
	return found


func describe_stages() -> String:
	var parts: PackedStringArray = []
	for i in range(1, 8):
		if stages[i] != 0:
			parts.append("%s %+d" % [BattleRules.STAGE_NAMES[i], stages[i]])
	return ", ".join(parts) if not parts.is_empty() else "no stages"
