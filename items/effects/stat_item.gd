class_name StatItem
extends ItemDef
## Raises one stat of the hero: attack speed, crit chance, move speed, jumps.
## The stacked amount goes in as a flat or a percent modifier on Stats (see core/stats.gd).

@export_group("Stat")
## Which stat it raises (a Stats constant: attack_speed, crit_chance, move_speed, jump_count ...).
@export var stat: StringName = Stats.ATTACK_SPEED
## True: the amount is a percent of the stat. False: the amount is added flat (crit chance points, jumps).
@export var as_percent: bool = true


func apply(inv: Inventory, count: int) -> void:
	var value := stacked(count)
	inv.owner_actor.stats.set_modifier(id, stat, 0.0 if as_percent else value, value if as_percent else 0.0)


func effect_text(inv: Inventory, count: int) -> String:
	return "%s +%s%s (now %s)" % [stat, num(stacked(count)), "%" if as_percent else "", num(inv.owner_actor.stats.value(stat))]
