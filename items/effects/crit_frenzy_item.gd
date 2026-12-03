class_name CritFrenzyItem
extends ItemDef
## Adds some crit chance once, and each critical hit adds a stack of attack speed for a few seconds.
## `amount` is the most attack speed in percent (linear: 36%, +24% per extra copy, §7c).
## The buff uses its own modifier source, apart from the crit bonus.

@export_group("Crit")
## Crit chance points added by the first copy (more copies don't add more). Unconfirmed in the reference.
@export_range(0.0, 100.0, 0.5) var crit_bonus: float = 5.0

@export_group("Frenzy")
## Attack speed percent per stack.
@export_range(0.0, 100.0, 0.5) var per_stack_bonus: float = 12.0
## Seconds the stacks last after the last crit. Not in the reference sheet: tune in play.
@export_range(0.1, 20.0, 0.1) var buff_duration: float = 3.0


func wants_tick() -> bool:
	return true


func max_stacks(count: int) -> int:
	return int(stacked(count) / per_stack_bonus)


func apply(inv: Inventory, count: int) -> void:
	inv.owner_actor.stats.set_modifier(id, Stats.CRIT_CHANCE, crit_bonus if count > 0 else 0.0)
	if count <= 0:
		inv.owner_actor.stats.set_modifier(StringName(String(id) + "_buff"), Stats.ATTACK_SPEED, 0.0, 0.0)


func on_hit(inv: Inventory, info: DamageInfo, _victim: Actor, _dealt: float, count: int) -> void:
	if not info.crit or not inv.can_proc(self, info):
		return
	var buff: Dictionary = inv.state.get_or_add(id, {"stacks": 0, "left": 0.0})
	buff["left"] = buff_duration
	var stacks := mini(int(buff["stacks"]) + 1, max_stacks(count))
	if stacks != buff["stacks"]:
		buff["stacks"] = stacks
		_set_buff(inv, stacks, "crit")


func tick(inv: Inventory, delta: float, _count: int) -> void:
	var buff: Dictionary = inv.state.get(id, {})
	if buff.is_empty() or int(buff["stacks"]) <= 0:
		return
	buff["left"] = float(buff["left"]) - delta
	if float(buff["left"]) <= 0.0:
		buff["stacks"] = 0
		_set_buff(inv, 0, "%.1f s without a crit" % buff_duration)


func _set_buff(inv: Inventory, stacks: int, reason: String) -> void:
	inv.owner_actor.stats.set_modifier(StringName(String(id) + "_buff"), Stats.ATTACK_SPEED, 0.0, per_stack_bonus * stacks)
	Log.info("item", "%s: %d stacks (%s), attack speed now %.2f" % [display_name, stacks, reason, inv.owner_actor.stats.value(Stats.ATTACK_SPEED)])


func effect_text(inv: Inventory, count: int) -> String:
	return "crit +%s (now %s), crits stack attack speed up to +%s%%" % [num(crit_bonus), num(inv.owner_actor.stats.value(Stats.CRIT_CHANCE)), num(stacked(count))]
