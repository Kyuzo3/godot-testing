class_name MoveData
extends Resource
## One move. One .tres per move in data/moves/. The battle system reads these numbers and nothing else.

enum Category { PHYSICAL, SPECIAL, STATUS }
## What a move's effect does besides damage.
enum Effect { NONE, STAT_CHANGE, INFLICT_STATUS, CONFUSE, FLINCH, DRAIN, RECOIL, MULTI_HIT, LEECH_SEED, ROLLOUT, HEAL, FIXED_DAMAGE }
## Who the effect lands on.
enum EffectTarget { FOE, SELF }
enum Status { NONE, SLEEP, POISON, BAD_POISON, BURN, PARALYSIS, FREEZE }

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var type: Types.Type = Types.Type.NORMAL
@export var category: Category = Category.PHYSICAL

@export_group("Numbers")
## Base power. 0 for moves that deal no damage.
@export_range(0, 250) var power: int = 40
## Hit chance in percent. 0 means it never misses.
@export_range(0, 100) var accuracy: int = 100
## Power points: uses before it needs healing.
@export_range(1, 64) var pp: int = 35
## Higher priority moves go first regardless of speed.
@export_range(-7, 5) var priority: int = 0
## Critical hit stage added (0 normal, 1 high crit ratio).
@export_range(0, 4) var crit_stage: int = 0

@export_group("Effect")
@export var effect: Effect = Effect.NONE
## Chance in percent the effect happens (100 for status moves).
@export_range(0, 100) var effect_chance: int = 100
@export var effect_target: EffectTarget = EffectTarget.FOE
## For STAT_CHANGE: stat (Types.Stat, or 6 accuracy, 7 evasion) -> stages (-6..6).
@export var stat_changes: Dictionary = {}
## For INFLICT_STATUS.
@export var status: Status = Status.NONE
## Extra number some effects use: drain or recoil percent, hits for MULTI_HIT max, fixed damage.
@export var effect_amount: int = 0
