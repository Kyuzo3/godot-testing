class_name DamageOverTime
extends Node
## Damage dealt in ticks over time (bleed, burn). Lives as a child of the victim, so it ends with it.
## Each tick goes through Combat.deal as an item hit with proc coefficient 0, so it never procs items.

var inventory: Inventory
var item: ItemDef
var per_tick: float = 0.0
var interval: float = 0.25
var ticks_left: int = 0
var _next: float = 0.0


## Starts `total` damage over `duration` seconds on `victim`, ticking every `tick_interval`.
static func attach(inv: Inventory, def: ItemDef, victim: Actor, total: float, duration: float, tick_interval: float) -> DamageOverTime:
	var dot := DamageOverTime.new()
	dot.name = "%s_dot" % def.id
	dot.inventory = inv
	dot.item = def
	dot.interval = tick_interval
	dot.ticks_left = maxi(1, roundi(duration / tick_interval))
	dot.per_tick = total / dot.ticks_left
	dot._next = tick_interval
	victim.add_child(dot)
	return dot


func _physics_process(delta: float) -> void:
	var victim := get_parent() as Actor
	if victim == null or not victim.alive or not is_instance_valid(inventory) or ticks_left <= 0:
		queue_free()
		return
	_next -= delta
	while _next <= 0.0 and ticks_left > 0:
		_next += interval
		ticks_left -= 1
		var info := inventory.item_hit(item, null, per_tick, 0.0)
		info.position = victim.center()
		Combat.deal(info, victim)
		if not is_instance_valid(victim) or not victim.alive:
			break
	if ticks_left <= 0:
		queue_free()
