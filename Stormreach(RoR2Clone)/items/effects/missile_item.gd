class_name MissileItem
extends ItemDef
## On hit: a chance (times proc coefficient) to fire a seeking missile from the hero for `amount`% of
## the hit's TOTAL damage (linear, §7c). The missile has proc coefficient 1 but never fires this item again.

@export var missile_scene: PackedScene
@export var blast_scene: PackedScene
@export var blast_color: Color = Color(1, 0.6, 0.25)

@export_group("Missile")
## Percent chance per hit at proc coefficient 1. Does not grow with stacks.
@export_range(0.0, 100.0, 0.5) var chance: float = 10.0
## Proc coefficient of the missile hit.
@export_range(0.0, 1.0, 0.05) var missile_proc: float = 1.0
## Meters above the hero the missile starts.
@export_range(0.0, 5.0, 0.1) var launch_height: float = 1.0
## How steeply it leaves: upward part of the launch direction per unit toward the target.
## Higher arcs look better but miss close targets if the missile can't turn fast enough.
@export_range(0.0, 5.0, 0.05) var launch_lift: float = 0.6


func on_hit(inv: Inventory, info: DamageInfo, victim: Actor, _dealt: float, count: int) -> void:
	if missile_scene == null or not victim.alive or not inv.can_proc(self, info) or not inv.roll(chance, info.proc_coefficient):
		return
	var hero := inv.owner_actor
	var missile := missile_scene.instantiate() as Projectile
	hero.get_parent().add_child(missile)
	var from := hero.center() + Vector3.UP * launch_height
	var damage := inv.item_hit(self, info, info.amount * stacked(count) / 100.0, missile_proc)
	# Leaves upward and toward the target, then curves onto it.
	var toward := (victim.center() - from).normalized() + Vector3.UP * launch_lift
	missile.launch(from, from + toward, damage, victim)
	missile.hit.connect(_on_missile_hit.bind(missile))
	Log.info("item", "%s procs on %s: missile for %.1f" % [display_name, victim.display_name, damage.amount])


func _on_missile_hit(_target: Actor, point: Vector3, missile: Projectile) -> void:
	Blast.spawn(blast_scene, missile.get_parent(), point, 1.5, blast_color)


func effect_text(_inv: Inventory, count: int) -> String:
	return "%s%% chance: missile for %s%% of the hit" % [num(chance), num(stacked(count))]
