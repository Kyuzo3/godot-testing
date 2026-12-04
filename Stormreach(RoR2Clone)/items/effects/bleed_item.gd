class_name BleedItem
extends ItemDef
## On hit: `amount`% chance (linear, times the hit's proc coefficient) to make the target bleed
## for a share of the hero's base damage over time (§7b, §7d). The proc coefficient also scales the
## bleed's length, and so its total. Bleed ticks have proc coefficient 0 and never crit.

@export_group("Bleed")
## Total bleed damage as a multiple of the hero's damage stat (2.4 = 240%).
@export_range(0.0, 20.0, 0.05) var total_damage: float = 2.4
## Seconds a bleed lasts from a proc coefficient 1 hit.
@export_range(0.1, 20.0, 0.05) var duration: float = 3.0
## Seconds between bleed ticks.
@export_range(0.05, 2.0, 0.05) var tick_interval: float = 0.25


func on_hit(inv: Inventory, info: DamageInfo, victim: Actor, _dealt: float, count: int) -> void:
	if not victim.alive or not inv.can_proc(self, info) or not inv.roll(stacked(count), info.proc_coefficient):
		return
	var proc := info.proc_coefficient
	var total := inv.base_damage(false) * total_damage * proc
	DamageOverTime.attach(inv, self, victim, total, duration * proc, tick_interval)
	Log.info("item", "%s procs on %s: bleed %.1f over %.2f s (proc %.2f)" % [display_name, victim.display_name, total, duration * proc, proc])


func effect_text(_inv: Inventory, count: int) -> String:
	return "%s%% chance to bleed for %s%% damage over %s s" % [num(stacked(count)), num(total_damage * 100.0), num(duration)]
