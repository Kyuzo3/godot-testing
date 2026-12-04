class_name HealOrbItem
extends ItemDef
## On kill: drops a healing orb that heals a flat amount plus `amount`% of max health (linear, §7b).

@export var orb_scene: PackedScene

@export_group("Heal")
## Flat health each orb heals, on top of the percent.
@export_range(0.0, 200.0, 0.5) var flat_heal: float = 8.0


func heal_for(inv: Inventory, count: int) -> float:
	return flat_heal + inv.owner_actor.max_health() * stacked(count) / 100.0


func on_kill(inv: Inventory, _info: DamageInfo, victim: Actor, count: int) -> void:
	if orb_scene == null or not is_instance_valid(victim):
		return
	var orb := orb_scene.instantiate() as HealOrb
	orb.heal_amount = heal_for(inv, count)
	orb.source_name = display_name
	victim.get_parent().add_child.call_deferred(orb)
	orb.set_deferred(&"global_position", victim.center())
	# Other players see it drift to this hero; only this machine's orb heals (see HealOrb).
	Net.show_copy(orb_scene.resource_path, Transform3D(Basis(), victim.center()), &"setup_copy",
		[inv.owner_actor.get_path(), display_name])
	Log.info("item", "%s drops a healing orb (%.1f) where %s died" % [display_name, orb.heal_amount, victim.display_name])


func effect_text(inv: Inventory, count: int) -> String:
	return "kills drop orbs healing %s + %s%% max health (%.1f)" % [num(flat_heal), num(stacked(count)), heal_for(inv, count)]
