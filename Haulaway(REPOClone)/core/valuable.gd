class_name Valuable
extends Grabbable
## Loot. It has a starting value that knocks wear down; at 0 it breaks and is gone (REFERENCE §3).
## Registers with Haul, which counts it for the map and the extraction zones.
## A valuable scene is a RigidBody3D with this script, a BodyShape and meshes. Set `mass` on the body.
## Padded places (an extraction zone, the cart's bed) call pad()/unpad(): knocks there cost nothing.

enum Size { TINY, SMALL, MEDIUM, BIG, WIDE, TALL, VERY_TALL }

signal value_changed(value: int, lost: int)
signal broke

## Value when undamaged.
@export_range(0, 100000) var base_value: int = 1000
## Size class: decides which ValuableSpot it can spawn at.
@export var size: Size = Size.SMALL
## How knocks hurt it (its durability). Empty uses core/impact_rules.tres (Default).
## Others: core/durability/weak_plus_plus.tres, weak.tres, strong.tres.
@export var impact_rules: ImpactRules

var _value: float
var discovered: bool = false
var broken: bool = false
## Time (Grabbable.now()) until which knocks cost nothing (fresh monster orbs, money bags).
var invulnerable_until: float = 0.0
var _last_knock: float = -100.0
var _padding: int = 0


func _ready() -> void:
	super._ready()
	add_to_group(&"valuables")
	if impact_rules == null:
		impact_rules = default_rules()
	_value = base_value
	Haul.register_valuable(self)


func _exit_tree() -> void:
	Haul.forget_valuable(self)


func value() -> int:
	return roundi(_value)


## Sets a new starting value (spawners roll it in a range); the current value follows.
func set_base_value(v: int) -> void:
	base_value = v
	_value = v


func discover() -> void:
	if discovered:
		return
	discovered = true
	Log.info("valuable", "%s discovered (worth %d)" % [display_name, value()])
	Haul.valuable_discovered.emit(self)


func pad() -> void:
	_padding += 1


func unpad() -> void:
	_padding = maxi(_padding - 1, 0)


func is_padded() -> bool:
	return _padding > 0


func _on_impact(change: float, other: Node) -> void:
	hurt_on_impact(change, other, impact_rules)
	if broken:
		return
	var r := impact_rules
	var t := r.tier(change)
	if t == 0:
		return
	var t_now := now()
	if age() < r.settle_seconds or t_now < invulnerable_until:
		return
	if t_now - _last_knock < r.knock_cooldown:
		return
	var what := (other.name as String) if other != null else "something"
	var reason := "%s knock on %s at %.1f m/s" % [ImpactRules.tier_name(t), what, change]
	if grab_count == 1 and t_now - last_grab_time < r.first_grab_grace:
		Log.info("valuable", "%s: %s ignored, first-grab grace" % [display_name, reason])
		return
	if is_padded():
		Log.info("valuable", "%s: %s ignored, padded" % [display_name, reason])
		return
	_last_knock = t_now
	var lost := minf(base_value * r.loss[t - 1], _value)
	_value -= lost
	Log.info("valuable", "%s lost %d: %s, now %d/%d" % [display_name, roundi(lost), reason, value(), base_value])
	Hearing.make(global_position, r.noise_radius[t - 1], self, "%s knock" % display_name)
	value_changed.emit(value(), roundi(lost))
	Haul.valuable_damaged.emit(self, roundi(lost), reason)
	if value() <= 0:
		_break(reason)


## Breaks it now (monster attacks, crushing). Logs why.
func shatter(reason: String) -> void:
	if not broken:
		_value = 0
		_break(reason)


func _break(reason: String) -> void:
	broken = true
	_let_go()
	Log.info("valuable", "%s broke: %s" % [display_name, reason])
	Hearing.make(global_position, impact_rules.break_noise_radius, self, "%s broke" % display_name)
	broke.emit()
	Haul.valuable_destroyed.emit(self, reason)
	queue_free()


## Taken by an extraction zone: gone without breaking.
func extract() -> void:
	_let_go()
	Log.info("valuable", "%s extracted for %d" % [display_name, value()])
	queue_free()


func _let_go() -> void:
	if holder != null and holder.has_method(&"release"):
		holder.call(&"release")
