class_name StickyBombItem
extends ItemDef
## On hit: `amount`% chance (linear, times proc coefficient) to stick a charge on the target that
## blows up after a fuse for a share of the hit's TOTAL damage (§7b). The blast has proc coefficient 0.

@export var bomb_scene: PackedScene

@export_group("Bomb")
## Blast damage as a multiple of the triggering hit's damage (1.8 = 180% TOTAL).
@export_range(0.0, 20.0, 0.05) var damage_fraction: float = 1.8
## Blast radius in meters. Not in the reference sheet: tune in play.
@export_range(0.5, 20.0, 0.5) var blast_radius: float = 4.0


func on_hit(inv: Inventory, info: DamageInfo, victim: Actor, _dealt: float, count: int) -> void:
	if bomb_scene == null or not victim.alive or not inv.can_proc(self, info) or not inv.roll(stacked(count), info.proc_coefficient):
		return
	var bomb := bomb_scene.instantiate() as StickyBomb
	victim.get_parent().add_child(bomb)
	bomb.stick(inv, self, victim, info, info.amount * damage_fraction, blast_radius)
	Log.info("item", "%s procs on %s: charge for %.1f in %.1f s" % [display_name, victim.display_name, info.amount * damage_fraction, bomb.fuse])


func effect_text(_inv: Inventory, count: int) -> String:
	return "%s%% chance to stick a charge for %s%% of the hit" % [num(stacked(count)), num(damage_fraction * 100.0)]
