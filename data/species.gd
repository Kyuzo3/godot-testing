class_name Species
extends Resource
## One kind of creature. One .tres per species in data/species/. Stats follow design/REFERENCE.md.

enum GrowthRate { FAST, MEDIUM_FAST, MEDIUM_SLOW, SLOW }

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var type_1: Types.Type = Types.Type.NORMAL
@export var type_2: Types.Type = Types.Type.NONE

@export_group("Base stats")
@export_range(1, 255) var base_hp: int = 45
@export_range(1, 255) var base_attack: int = 45
@export_range(1, 255) var base_defense: int = 45
@export_range(1, 255) var base_sp_attack: int = 45
@export_range(1, 255) var base_sp_defense: int = 45
@export_range(1, 255) var base_speed: int = 45

@export_group("Growth and rewards")
@export var growth_rate: GrowthRate = GrowthRate.MEDIUM_FAST
## Base experience given when defeated.
@export_range(1, 400) var base_exp: int = 60
## Effort values given when defeated, in stat order (HP, Atk, Def, SpA, SpD, Spe).
@export var ev_yield: PackedInt32Array = [0, 0, 0, 0, 0, 1]
## 3 (hardest) to 255 (easiest) to catch.
@export_range(1, 255) var catch_rate: int = 255

@export_group("Moves")
@export var learnset: Array[LearnEntry] = []

@export_group("Art")
## Battle picture facing the player (foe side).
@export var front_texture: Texture2D
## Battle picture from behind (player side).
@export var back_texture: Texture2D
## Small picture for menus and the party screen.
@export var icon_texture: Texture2D


func base_stat(stat: Types.Stat) -> int:
	return [base_hp, base_attack, base_defense, base_sp_attack, base_sp_defense, base_speed][stat]


func has_type(type: Types.Type) -> bool:
	return type_1 == type or type_2 == type


## Moves learned at exactly `level`.
func moves_at(level: int) -> Array[MoveData]:
	var found: Array[MoveData] = []
	for entry in learnset:
		if entry.level == level and entry.move != null:
			found.append(entry.move)
	return found
