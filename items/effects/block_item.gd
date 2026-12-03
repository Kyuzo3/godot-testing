class_name BlockItem
extends ItemDef
## A chance to block a hit the hero takes. Hyperbolic: chance = 1 - 1 / (1 + amount% * count) (§7b).
## Not scaled by proc coefficient.
##
## Workaround: core has no hook before damage lands, so a blocked hit is healed back right after it.
## A hit that kills the hero can't be blocked this way. See the items report to the lead.


func block_chance(count: int) -> float:
	return ItemDef.stack_value(amount, amount_per_stack, count, Stacking.HYPERBOLIC)


func on_owner_hit(inv: Inventory, info: DamageInfo, dealt: float, count: int) -> void:
	if dealt <= 0.0 or not inv.owner_actor.alive:
		return
	if inv.roll(block_chance(count)):
		inv.owner_actor.heal(dealt, "%s blocked %s" % [display_name, info.source])


func effect_text(_inv: Inventory, count: int) -> String:
	return "block chance %s%%" % num(block_chance(count))
