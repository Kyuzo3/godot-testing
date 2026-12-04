extends Node
## Autoload `Combat`. Every hit goes through deal(), so items, the HUD and logs see all damage in one place.
## Also ticks regen for every actor.
##
## Online (see core/net.gd for the trust model): the machine that lands an attack calls deal().
## If the victim is owned by another machine, the hit is sent there as is and applied without checks;
## the attacker shows the predicted damage at once. The victim's owner announces a kill to everyone,
## and every machine pays its own player the gold and experience.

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
	var victim_local := _is_local(victim)
	if Net.online() and not victim_local and not (info.attacker != null and _is_local(info.attacker)):
		# A copy of someone else's attack on someone else's actor: its owner already dealt it.
		return 0.0
	before_hit.emit(info, victim)
	if info.canceled:
		Log.info("combat", "%s's %s on %s canceled: %s" % [by, info.source, victim.display_name, info.cancel_reason])
		return 0.0
	if not victim_local:
		return _send_hit(info, victim, by)
	return _apply(info, victim, by)


func _apply(info: DamageInfo, victim: Actor, by: String) -> float:
	var dealt := victim.apply_damage(info)
	Log.info("combat", "%s hit %s with %s for %.1f%s, %.0f/%.0f left" % [
		by, victim.display_name, info.source, dealt, " (crit)" if info.crit else "", victim.health, victim.max_health()])
	hit_landed.emit(info, victim, dealt)
	if not victim.alive:
		Log.info("combat", "%s killed %s with %s" % [by, victim.display_name, info.source])
		_killed(info, victim)
		if Net.online():
			_announce_kill.rpc(victim.get_path(), _path_of(info.attacker), info.source, info.amount, info.crit, info.position)
	return dealt


## The victim belongs to another machine: send the hit there and show the predicted damage here.
func _send_hit(info: DamageInfo, victim: Actor, by: String) -> float:
	var predicted := victim.predict_damage(info)
	var owner_peer := victim.get_multiplayer_authority()
	Log.info("combat", "%s hit %s with %s for %.1f%s (sent to peer %d)" % [
		by, victim.display_name, info.source, predicted, " (crit)" if info.crit else "", owner_peer])
	_remote_hit.rpc_id(owner_peer, victim.get_path(), _path_of(info.attacker), info.amount, info.source,
		info.proc_coefficient, info.crit, info.position, info.force)
	# Show it on the copy now; the owner's next snapshot sets the real value.
	victim.health = maxf(victim.health - predicted, 1.0)
	victim.health_changed.emit(victim.health, victim.max_health())
	hit_landed.emit(info, victim, predicted)
	return predicted


@rpc("any_peer", "reliable")
func _remote_hit(victim_path: NodePath, attacker_path: NodePath, amount: float, source: StringName,
		proc: float, crit: bool, pos: Vector3, force: Vector3) -> void:
	var victim := Net.find(victim_path) as Actor
	if victim == null or not victim.alive:
		return
	var info := _info(attacker_path, amount, source, crit, pos)
	info.proc_coefficient = proc
	info.force = force
	var by := info.attacker.display_name if info.attacker != null else "peer %d" % multiplayer.get_remote_sender_id()
	# The attacker's own bonuses are in `amount` already; only the victim's side (block) runs here.
	before_hit.emit(info, victim)
	if info.canceled:
		Log.info("combat", "%s's %s on %s canceled: %s" % [by, source, victim.display_name, info.cancel_reason])
		return
	_apply(info, victim, by)


@rpc("any_peer", "reliable")
func _announce_kill(victim_path: NodePath, attacker_path: NodePath, source: StringName, amount: float, crit: bool, pos: Vector3) -> void:
	var victim := Net.find(victim_path) as Actor
	if victim == null:
		return
	var info := _info(attacker_path, amount, source, crit, pos)
	var by := info.attacker.display_name if info.attacker != null else "world"
	Log.info("combat", "%s killed %s with %s (on peer %d)" % [by, victim.display_name, source, multiplayer.get_remote_sender_id()])
	_killed(info, victim)
	victim.remote_died(info)


## On every machine: on-kill items (each machine runs only its own hero's) and this player's rewards.
func _killed(info: DamageInfo, victim: Actor) -> void:
	actor_killed.emit(info, victim)
	if victim.team == Actor.Team.MONSTER:
		Run.add_gold(victim.gold_reward, "killed %s" % victim.display_name)
		Run.add_xp(victim.xp_reward, "killed %s" % victim.display_name)


func _info(attacker_path: NodePath, amount: float, source: StringName, crit: bool, pos: Vector3) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = Net.find(attacker_path) as Actor
	info.amount = amount
	info.source = source
	info.crit = crit
	info.position = pos
	return info


## True offline, or when this machine owns the actor.
static func _is_local(actor: Actor) -> bool:
	return not Net.online() or actor.is_multiplayer_authority()


static func _path_of(node: Node) -> NodePath:
	return node.get_path() if node != null and is_instance_valid(node) and node.is_inside_tree() else NodePath()


func _physics_process(delta: float) -> void:
	for node in get_tree().get_nodes_in_group(&"actors"):
		var actor := node as Actor
		if actor != null and actor.alive and _is_local(actor):
			actor.tick_regen(delta)
