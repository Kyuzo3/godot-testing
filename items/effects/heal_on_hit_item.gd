class_name HealOnHitItem
extends ItemDef
## Every hit heals the hero `amount` HP (linear) times the hit's proc coefficient (§7c, §7d).


func on_hit(inv: Inventory, info: DamageInfo, _victim: Actor, _dealt: float, count: int) -> void:
	if not inv.can_proc(self, info) or inv.owner_actor.health >= inv.owner_actor.max_health():
		return
	inv.owner_actor.heal(stacked(count) * info.proc_coefficient, display_name)


func effect_text(_inv: Inventory, count: int) -> String:
	return "hits heal %s HP times proc coefficient" % num(stacked(count))
