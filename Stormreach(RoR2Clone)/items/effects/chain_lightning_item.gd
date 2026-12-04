class_name ChainLightningItem
extends ItemDef
## On hit: a chance (times proc coefficient) to arc lightning from the target to `amount` other
## enemies (linear) nearby, each taking a share of the hit's TOTAL damage (§7c). Lightning hits have
## their own proc coefficient (0.2), so they can start a few more procs but never this item again.

@export var zap_scene: PackedScene
@export var zap_color: Color = Color(0.6, 0.85, 1)

@export_group("Lightning")
## Percent chance per hit at proc coefficient 1. Does not grow with stacks.
@export_range(0.0, 100.0, 0.5) var chance: float = 25.0
## Damage per arc as a multiple of the triggering hit (0.8 = 80% TOTAL).
@export_range(0.0, 10.0, 0.05) var damage_fraction: float = 0.8
## Search radius in meters with one copy.
@export_range(1.0, 100.0, 0.5) var arc_range: float = 20.0
## Meters added per extra copy.
@export_range(0.0, 20.0, 0.5) var arc_range_per_stack: float = 2.0
## Proc coefficient of the lightning hits.
@export_range(0.0, 1.0, 0.05) var lightning_proc: float = 0.2


func on_hit(inv: Inventory, info: DamageInfo, victim: Actor, _dealt: float, count: int) -> void:
	if not inv.can_proc(self, info) or not inv.roll(chance, info.proc_coefficient):
		return
	var targets := int(stacked(count))
	var radius := ItemDef.stack_value(arc_range, arc_range_per_stack, count)
	var start := victim.center() if is_instance_valid(victim) else info.position
	var found := Targeting.enemies_near(inv.owner_actor, start, radius, [victim])
	found = found.slice(0, targets)
	Log.info("item", "%s procs off %s: %d of %d arcs find a target within %s m" % [display_name, victim.display_name, found.size(), targets, num(radius)])
	var from := start
	for other in found:
		Zap.spawn(zap_scene, inv.owner_actor.get_parent(), from, other.center(), zap_color)
		var arc := inv.item_hit(self, info, info.amount * damage_fraction, lightning_proc)
		arc.position = other.center()
		from = other.center()
		Combat.deal(arc, other)


func effect_text(_inv: Inventory, count: int) -> String:
	return "%s%% chance: lightning to %s enemies within %s m for %s%% of the hit" % [num(chance), num(stacked(count)),
		num(ItemDef.stack_value(arc_range, arc_range_per_stack, count)), num(damage_fraction * 100.0)]
