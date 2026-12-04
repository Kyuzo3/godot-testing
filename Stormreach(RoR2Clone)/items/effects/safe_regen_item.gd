class_name SafeRegenItem
extends ItemDef
## Extra health regen, `amount` HP/s (linear), once the hero has gone a while without taking damage (§3, §7b).

@export_group("Safety")
## Seconds without damage before the regen starts.
@export_range(0.0, 30.0, 0.5) var safe_after: float = 7.0


func wants_tick() -> bool:
	return true


func apply(inv: Inventory, count: int) -> void:
	if inv.state.get(id, false):
		inv.owner_actor.stats.set_modifier(id, Stats.REGEN, stacked(count))


func tick(inv: Inventory, _delta: float, count: int) -> void:
	var safe := inv.seconds_since_hurt >= safe_after
	if safe == inv.state.get(id, false):
		return
	inv.state[id] = safe
	inv.owner_actor.stats.set_modifier(id, Stats.REGEN, stacked(count) if safe else 0.0)
	if safe:
		Log.info("item", "%s on: %.0f s without damage, regen +%s HP/s (now %.1f)" % [display_name, safe_after, num(stacked(count)), inv.owner_actor.stats.value(Stats.REGEN)])
	else:
		Log.info("item", "%s off: the hero took damage" % display_name)


func effect_text(_inv: Inventory, count: int) -> String:
	return "+%s HP/s regen after %s s without damage" % [num(stacked(count)), num(safe_after)]
