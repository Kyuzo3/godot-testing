class_name Health
extends Node
## Health of anything that can be hurt: the player, monsters. Add it as a child named "Health".
## Everything that hurts goes through hurt(), which logs the hit and its reason.
## Find it on a body you hit with Health.of(body).

signal hurt_taken(amount: float, source: Node, reason: String)
signal healed(amount: float)
signal died(source: Node, reason: String)

## Health when full.
@export_range(1, 10000) var max_health: float = 100.0
## Seconds after a hit when further hits are ignored.
@export_range(0.0, 3.0, 0.05) var invulnerable_seconds: float = 0.0

var current: float
var dead: bool = false
var _invulnerable_until: float = 0.0


func _ready() -> void:
	current = max_health


## The Health of `node`, its parent or grandparent (a collider is often a child of the body).
static func of(node: Node) -> Health:
	var n := node
	for i in 3:
		if n == null:
			return null
		var h := n.get_node_or_null(^"Health") as Health
		if h != null:
			return h
		n = n.get_parent()
	return null


func owner_name() -> String:
	return get_parent().name if get_parent() != null else "?"


func hurt(amount: float, source: Node, reason: String) -> void:
	if dead or amount <= 0.0:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _invulnerable_until:
		Log.info("health", "%s ignores %.0f from %s: still invulnerable" % [owner_name(), amount, reason])
		return
	_invulnerable_until = now + invulnerable_seconds
	current = maxf(current - amount, 0.0)
	Log.info("health", "%s hurt %.0f by %s (%s), now %.0f/%.0f" % [owner_name(), amount, source.name if source else "-", reason, current, max_health])
	hurt_taken.emit(amount, source, reason)
	if current <= 0.0:
		dead = true
		Log.info("health", "%s died: %s" % [owner_name(), reason])
		died.emit(source, reason)


func heal(amount: float) -> void:
	if dead:
		return
	var before := current
	current = minf(current + amount, max_health)
	if current > before:
		healed.emit(current - before)


func fraction() -> float:
	return current / max_health
