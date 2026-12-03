class_name BattleItem
extends Resource
## An item that can be used in battle. One .tres per item in battle/items/, named after its bag id
## (GameState.bag holds id -> count). BattleItem.find(&"potion") loads battle/items/potion.tres.

enum Kind { BALL, HEAL }

const DIR := "res://battle/items/"

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var kind: Kind = Kind.HEAL

@export_group("Ball")
## Catch multiplier in tenths (§8): 10 = ×1, 15 = ×1.5, 20 = ×2.
@export_range(1, 255) var ball_tenths: int = 10
## Colour of the top half of the ball in the throw animation.
@export var ball_color: Color = Color("d84848")

@export_group("Heal")
## HP restored. A Potion restores 20.
@export_range(0, 999) var heal_hp: int = 20


static func find(item_id: StringName) -> BattleItem:
	var path := DIR + String(item_id) + ".tres"
	if not ResourceLoader.exists(path):
		return null
	return load(path) as BattleItem
