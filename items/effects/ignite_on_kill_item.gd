class_name IgniteOnKillItem
extends ItemDef
## On kill: a fire burst around the corpse. Enemies within `amount` meters (linear) take a share of
## the hero's base damage and burn for more over time (§7b). Burst and burn have proc coefficient 0.

@export var blast_scene: PackedScene
@export var blast_color: Color = Color(1, 0.5, 0.1)

@export_group("Fire")
## Burst damage as a multiple of the hero's damage stat (1.5 = 150%).
@export_range(0.0, 20.0, 0.05) var burst_damage: float = 1.5
## Burn damage with one copy, as a multiple of the hero's damage stat.
@export_range(0.0, 20.0, 0.05) var burn_damage: float = 1.5
## Burn damage added per extra copy.
@export_range(0.0, 20.0, 0.05) var burn_damage_per_stack: float = 0.75
## Seconds the burn lasts. Not in the reference sheet: tune in play.
@export_range(0.1, 20.0, 0.1) var burn_duration: float = 3.0
## Seconds between burn ticks.
@export_range(0.05, 2.0, 0.05) var burn_tick: float = 0.5


func on_kill(inv: Inventory, info: DamageInfo, victim: Actor, count: int) -> void:
	if not is_instance_valid(victim):
		return
	var at := victim.center()
	var radius := stacked(count)
	var burn := inv.base_damage(false) * ItemDef.stack_value(burn_damage, burn_damage_per_stack, count)
	var hit := Targeting.enemies_near(inv.owner_actor, at, radius, [victim])
	Log.info("item", "%s bursts where %s died: radius %s m, %d enemies, burn %.1f" % [display_name, victim.display_name, num(radius), hit.size(), burn])
	Blast.spawn(blast_scene, victim.get_parent(), at, radius, blast_color)
	for other in hit:
		var burst := inv.item_hit(self, info, inv.base_damage(info.crit) * burst_damage, 0.0)
		burst.position = other.center()
		Combat.deal(burst, other)
		if other.alive:
			DamageOverTime.attach(inv, self, other, burn, burn_duration, burn_tick)


func effect_text(inv: Inventory, count: int) -> String:
	return "kills burst in %s m for %s%% and burn for %s%% (%.1f)" % [num(stacked(count)), num(burst_damage * 100.0),
		num(ItemDef.stack_value(burn_damage, burn_damage_per_stack, count) * 100.0), inv.base_damage() * ItemDef.stack_value(burn_damage, burn_damage_per_stack, count)]
