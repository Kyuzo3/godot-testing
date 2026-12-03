class_name ChestDef
extends Resource
## Price and rarity odds of a kind of chest (design/REFERENCE.md §7a).

@export var display_name: String = "Chest"

@export_group("Price")
## Price at difficulty 1. The real price is Run.scaled_cost(base_cost).
@export_range(0, 1000) var base_cost: int = 25

@export_group("Rarity odds")
## Relative weight of a common drop.
@export_range(0.0, 100.0, 0.01) var common_weight: float = 79.2
## Relative weight of an uncommon drop.
@export_range(0.0, 100.0, 0.01) var uncommon_weight: float = 19.8
## Relative weight of a legendary drop.
@export_range(0.0, 100.0, 0.01) var legendary_weight: float = 0.99


## Rolls a rarity by the weights.
func roll_rarity(rng: RandomNumberGenerator) -> ItemDef.Rarity:
	var weights := [common_weight, uncommon_weight, legendary_weight]
	var total := 0.0
	for w: float in weights:
		total += w
	var pick := rng.randf() * total
	for i in weights.size():
		pick -= weights[i]
		if pick < 0.0:
			return i as ItemDef.Rarity
	return ItemDef.Rarity.COMMON


func odds_text() -> String:
	var total := common_weight + uncommon_weight + legendary_weight
	return "common %.1f%%, uncommon %.1f%%, legendary %.1f%%" % [100.0 * common_weight / total, 100.0 * uncommon_weight / total, 100.0 * legendary_weight / total]
