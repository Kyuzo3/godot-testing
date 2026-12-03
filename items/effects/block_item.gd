class_name BlockItem
extends ItemDef
## A chance to block a hit the hero takes. Hyperbolic: chance = 1 - 1 / (1 + amount% * count) (§7b).
## Not scaled by proc coefficient. Blocks before the damage lands, so it also saves a killing hit.


func block_chance(count: int) -> float:
	return ItemDef.stack_value(amount, amount_per_stack, count, Stacking.HYPERBOLIC)


func before_owner_hit(inv: Inventory, info: DamageInfo, count: int) -> void:
	if inv.roll(block_chance(count)):
		info.canceled = true
		info.cancel_reason = "%s blocked it (%s%% chance)" % [display_name, num(block_chance(count))]


func effect_text(_inv: Inventory, count: int) -> String:
	return "block chance %s%%" % num(block_chance(count))
