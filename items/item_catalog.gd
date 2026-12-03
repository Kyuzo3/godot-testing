class_name ItemCatalog
extends Resource
## Every item that can drop, and the colors of each rarity. Chests pick from here.
## items/item_catalog.tres is the one the game uses.

## All droppable items. Add a new item's .tres here.
@export var items: Array[ItemDef] = []

@export_group("Rarity colors")
## Glow and frame color of common items.
@export var common_color: Color = Color(0.92, 0.92, 0.9)
## Glow and frame color of uncommon items.
@export var uncommon_color: Color = Color(0.45, 0.95, 0.35)
## Glow and frame color of legendary items.
@export var legendary_color: Color = Color(1.0, 0.3, 0.25)


func color_of(rarity: ItemDef.Rarity) -> Color:
	return [common_color, uncommon_color, legendary_color][rarity]


func of_rarity(rarity: ItemDef.Rarity) -> Array[ItemDef]:
	var found: Array[ItemDef] = []
	for def in items:
		if def != null and def.rarity == rarity:
			found.append(def)
	return found


## A random item of `rarity`. With none of that rarity, steps down one rarity and logs it.
func pick(rarity: ItemDef.Rarity, rng: RandomNumberGenerator) -> ItemDef:
	var wanted := rarity
	var pool := of_rarity(rarity)
	while pool.is_empty() and rarity > ItemDef.Rarity.COMMON:
		rarity = (rarity - 1) as ItemDef.Rarity
		pool = of_rarity(rarity)
	if pool.is_empty():
		push_error("[items] the item catalog has no items")
		return null
	if rarity != wanted:
		Log.info("items", "no %s items yet: dropping %s instead" % [ItemDef.rarity_name(wanted), ItemDef.rarity_name(rarity)])
	return pool[rng.randi_range(0, pool.size() - 1)]
