class_name CritHealItem
extends ItemDef
## Adds some crit chance once, and critical hits heal `amount` HP (linear) times the hit's proc
## coefficient (§7c, §7d).

@export_group("Crit")
## Crit chance points added by the first copy (more copies don't add more).
@export_range(0.0, 100.0, 0.5) var crit_bonus: float = 5.0


func apply(inv: Inventory, count: int) -> void:
	inv.owner_actor.stats.set_modifier(id, Stats.CRIT_CHANCE, crit_bonus if count > 0 else 0.0)


func on_hit(inv: Inventory, info: DamageInfo, _victim: Actor, _dealt: float, count: int) -> void:
	if not info.crit or not inv.can_proc(self, info) or inv.owner_actor.health >= inv.owner_actor.max_health():
		return
	inv.owner_actor.heal(stacked(count) * info.proc_coefficient, "%s crit" % display_name)


func effect_text(inv: Inventory, count: int) -> String:
	return "crit +%s (now %s), crits heal %s HP" % [num(crit_bonus), num(inv.owner_actor.stats.value(Stats.CRIT_CHANCE)), num(stacked(count))]
