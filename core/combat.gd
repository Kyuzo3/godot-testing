extends Node
## Autoload `Combat`. Every hit goes through deal(), so items, the HUD and logs see all damage in one place.
## Also ticks regen for every actor.

## Before damage is applied. Listeners may change info.amount or set info.canceled (block, damage bonuses).
signal before_hit(info: DamageInfo, victim: Actor)
signal hit_landed(info: DamageInfo, victim: Actor, dealt: float)
signal actor_killed(info: DamageInfo, victim: Actor)


func deal(info: DamageInfo, victim: Actor) -> float:
	if victim == null or not victim.alive:
		return 0.0
	if info.attacker != null and not info.attacker.is_enemy_of(victim):
		return 0.0
	var by := info.attacker.display_name if info.attacker != null else "world"
	before_hit.emit(info, victim)
	if info.canceled:
		Log.info("combat", "%s's %s on %s canceled: %s" % [by, info.source, victim.display_name, info.cancel_reason])
		return 0.0
	var dealt := victim.apply_damage(info)
	Log.info("combat", "%s hit %s with %s for %.1f%s, %.0f/%.0f left" % [
		by, victim.display_name, info.source, dealt, " (crit)" if info.crit else "", victim.health, victim.max_health()])
	hit_landed.emit(info, victim, dealt)
	if not victim.alive:
		Log.info("combat", "%s killed %s with %s" % [by, victim.display_name, info.source])
		actor_killed.emit(info, victim)
		if victim.team == Actor.Team.MONSTER:
			Run.add_gold(victim.gold_reward, "killed %s" % victim.display_name)
			Run.add_xp(victim.xp_reward, "killed %s" % victim.display_name)
	return dealt


func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"actors"):
		var actor := node as Actor
		if actor != null and actor.alive:
			actor.tick_regen(delta)
