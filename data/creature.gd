class_name Creature
extends Resource
## One owned or wild creature: its species, level, hidden values, current HP, moves and status.
## Stat formulas follow design/REFERENCE.md §1. Experience curves are in Growth.

const MAX_MOVES := 4

@export var species: Species
@export var nickname: String = ""
@export_range(1, 100) var level: int = 5
@export var exp: int = 0
## Individual values 0..31 per stat, in stat order.
@export var ivs: PackedInt32Array = [0, 0, 0, 0, 0, 0]
## Effort values per stat, in stat order (510 total, 255 each at most).
@export var evs: PackedInt32Array = [0, 0, 0, 0, 0, 0]
## Nature index 0..24: raises stat (index / 5) and lowers stat (index % 5) in the order Atk, Def, Spe, SpA, SpD.
@export_range(0, 24) var nature: int = 0
@export var hp: int = 1
@export var moves: Array[MoveData] = []
@export var move_pp: PackedInt32Array = []
@export var status: MoveData.Status = MoveData.Status.NONE
## Turns of sleep left, or turns since badly poisoned.
@export var status_turns: int = 0
## Trainer who caught it ("" for wild).
@export var original_trainer: String = ""

const NATURE_NAMES := ["Hardy", "Lonely", "Brave", "Adamant", "Naughty", "Bold", "Docile", "Relaxed", "Impish", "Lax",
	"Timid", "Hasty", "Serious", "Jolly", "Naive", "Modest", "Mild", "Quiet", "Bashful", "Rash",
	"Calm", "Gentle", "Sassy", "Careful", "Quirky"]
## Nature stat order (Atk, Def, Spe, SpA, SpD) mapped to Types.Stat.
const NATURE_STATS := [Types.Stat.ATTACK, Types.Stat.DEFENSE, Types.Stat.SPEED, Types.Stat.SP_ATTACK, Types.Stat.SP_DEFENSE]


## A new creature at `level` with random IVs and nature, knowing the last four moves it learned by then.
static func create(kind: Species, at_level: int, rng: RandomNumberGenerator) -> Creature:
	var c := Creature.new()
	c.species = kind
	c.level = at_level
	c.exp = Growth.exp_for_level(kind.growth_rate, at_level)
	for i in 6:
		c.ivs[i] = rng.randi_range(0, 31)
	c.nature = rng.randi_range(0, 24)
	var known: Array[MoveData] = []
	for entry in kind.learnset:
		if entry.level <= at_level and entry.move != null and not known.has(entry.move):
			known.append(entry.move)
	while known.size() > MAX_MOVES:
		known.pop_front()
	for move in known:
		c.moves.append(move)
		c.move_pp.append(move.pp)
	c.hp = c.max_hp()
	return c


func display_name() -> String:
	return nickname if not nickname.is_empty() else species.display_name


func nature_name() -> String:
	return NATURE_NAMES[nature]


func nature_multiplier(stat: Types.Stat) -> float:
	var raised: int = NATURE_STATS[nature / 5]
	var lowered: int = NATURE_STATS[nature % 5]
	if raised == lowered:
		return 1.0
	if stat == raised:
		return 1.1
	if stat == lowered:
		return 0.9
	return 1.0


func max_hp() -> int:
	var base := species.base_hp
	return int((2 * base + ivs[0] + evs[0] / 4) * level / 100) + level + 10


## A stat other than HP at the current level.
func stat(which: Types.Stat) -> int:
	if which == Types.Stat.HP:
		return max_hp()
	var base := species.base_stat(which)
	var raw := int((2 * base + ivs[which] + evs[which] / 4) * level / 100) + 5
	return int(raw * nature_multiplier(which))


func is_fainted() -> bool:
	return hp <= 0


func heal_fully() -> void:
	hp = max_hp()
	status = MoveData.Status.NONE
	status_turns = 0
	for i in moves.size():
		move_pp[i] = moves[i].pp


func describe() -> String:
	return "%s Lv%d HP %d/%d (%s) [%s]" % [display_name(), level, hp, max_hp(), nature_name(),
		", ".join(moves.map(func(m: MoveData) -> String: return m.display_name))]
