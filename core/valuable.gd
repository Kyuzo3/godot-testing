class_name Valuable
extends Grabbable
## Loot. It has a starting value that knocks wear down; at 0 it breaks and is gone.
## Registers with Haul, which counts it for the map and the extraction zones.
## A valuable scene is a RigidBody3D with this script, a BodyShape and a mesh. Set `mass` on the body.

enum Size { TINY, SMALL, MEDIUM, BIG, WIDE, TALL, VERY_TALL }

signal value_changed(value: int, lost: int)
signal broke

## Value when undamaged.
@export_range(0, 100000) var base_value: int = 1000
## Size class: decides which ValuableSpot it can spawn at.
@export var size: Size = Size.SMALL
## How knocks hurt it. Empty uses core/impact_rules.tres.
@export var impact_rules: ImpactRules

var _value: float
var discovered: bool = false
var broken: bool = false
var _last_knock: float = -100.0


func _ready() -> void:
	super._ready()
	add_to_group(&"valuables")
	if impact_rules == null:
		impact_rules = _default_rules()
	_value = base_value
	Haul.register_valuable(self)


func _exit_tree() -> void:
	Haul.forget_valuable(self)


func value() -> int:
	return roundi(_value)


func discover() -> void:
	if discovered:
		return
	discovered = true
	Log.info("valuable", "%s discovered (worth %d)" % [display_name, value()])
	Haul.valuable_discovered.emit(self)


func _on_impact(change: float, other: Node) -> void:
	hurt_on_impact(change, other, impact_rules)
	if broken:
		return
	var r := impact_rules
	if change < r.light_speed:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if age() < r.settle_seconds:
		return
	if now - _last_knock < r.knock_cooldown:
		return
	_last_knock = now
	var tier := 2 if change >= r.heavy_speed else (1 if change >= r.medium_speed else 0)
	var share: float = [r.light_loss, r.medium_loss, r.heavy_loss][tier]
	var tier_name: String = ["light", "medium", "heavy"][tier]
	var lost := minf(base_value * share, _value)
	_value -= lost
	var what := (other.name as String) if other != null else "something"
	var reason := "%s knock on %s at %.1f m/s" % [tier_name, what, change]
	Log.info("valuable", "%s lost %d: %s, now %d/%d" % [display_name, roundi(lost), reason, value(), base_value])
	Hearing.make(global_position, r.noise_radius[tier], self, "%s knock" % display_name)
	value_changed.emit(value(), roundi(lost))
	Haul.valuable_damaged.emit(self, roundi(lost), reason)
	if value() <= 0:
		_break(reason)


func _break(reason: String) -> void:
	broken = true
	if holder != null and holder.has_method("release"):
		holder.call("release")
	Log.info("valuable", "%s broke: %s" % [display_name, reason])
	Hearing.make(global_position, impact_rules.break_noise_radius, self, "%s broke" % display_name)
	broke.emit()
	Haul.valuable_destroyed.emit(self, reason)
	queue_free()


## Taken by an extraction zone: gone without breaking.
func extract() -> void:
	if holder != null and holder.has_method("release"):
		holder.call("release")
	Log.info("valuable", "%s extracted for %d" % [display_name, value()])
	queue_free()
