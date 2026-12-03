class_name DamageBonusItem
extends ItemDef
## More damage against some targets: healthy ones, bosses, or close ones (§7b). `amount` is the bonus
## in percent of the hit, linear.
##
## Workaround: core has no hook before damage lands, so the bonus lands as a second hit right after
## the first, sized from the first hit's damage (crit included), with proc coefficient 0.
## Bonus hits never get bonuses themselves.

enum Condition { HEALTHY_TARGET, BOSS, CLOSE_TARGET }

@export_group("Condition")
## Which targets take the bonus.
@export var condition: Condition = Condition.HEALTHY_TARGET
## HEALTHY_TARGET: the target's health before the hit must be at least this fraction of its max.
@export_range(0.0, 1.0, 0.01) var healthy_fraction: float = 0.9
## CLOSE_TARGET: the target must be within this many meters of the hero.
@export_range(1.0, 100.0, 0.5) var close_range: float = 13.0


func on_hit(inv: Inventory, info: DamageInfo, victim: Actor, _dealt: float, count: int) -> void:
	if info.has_meta(Inventory.BONUS_META) or info.amount <= 0.0:
		return
	if not _applies(inv, victim):
		return
	var bonus := inv.item_hit(self, info, info.amount * stacked(count) / 100.0, 0.0)
	bonus.set_meta(Inventory.BONUS_META, true)
	bonus.position = info.position
	Combat.deal(bonus, victim)


func _applies(inv: Inventory, victim: Actor) -> bool:
	match condition:
		Condition.HEALTHY_TARGET:
			return inv.victim_health_before >= victim.max_health() * healthy_fraction
		Condition.BOSS:
			return victim.is_boss
		Condition.CLOSE_TARGET:
			return inv.owner_actor.global_position.distance_to(victim.global_position) <= close_range
	return false


func effect_text(_inv: Inventory, count: int) -> String:
	var against: String = ["targets above %s%% health" % num(healthy_fraction * 100.0), "bosses", "targets within %s m" % num(close_range)][condition]
	return "+%s%% damage to %s" % [num(stacked(count)), against]
