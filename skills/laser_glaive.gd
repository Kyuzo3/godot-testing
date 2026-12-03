class_name LaserGlaive
extends Ability
## Laser Glaive (secondary skill). Needs a tracked target. After a short wind-up it throws a seeking
## disc that flies through terrain, hits the target, then bounces to the nearest other enemy.
## Numbers are in GlaiveDef (laser_glaive.tres); the flight and bounces are in glaive_projectile.gd.

var _windup_left: float = 0.0
var _winding_up: bool = false
## The target when the button was pressed; the throw goes to it if it is still alive.
var _aimed_at: Actor


func _extra_refusal() -> String:
	var hero := user as Hero
	if hero == null or hero.target == null:
		return "no target tracked"
	if (def as GlaiveDef).glaive_scene == null:
		push_error("[skill] %s has no glaive scene" % def.display_name)
		return "no glaive scene set"
	return ""


func is_busy() -> bool:
	return _winding_up


func _activate() -> void:
	_aimed_at = (user as Hero).target
	_windup_left = (def as GlaiveDef).windup
	_winding_up = true
	Log.info("skill", "%s winding up at %s (%.2f s)" % [def.display_name, _aimed_at.display_name, _windup_left])
	if _windup_left <= 0.0:
		_throw()


func _tick(delta: float) -> void:
	if not _winding_up:
		return
	if not user.alive:
		_winding_up = false
		Log.info("skill", "%s throw cancelled: user died during the wind-up" % def.display_name)
		return
	_windup_left -= delta
	if _windup_left <= 0.0:
		_throw()


func _throw() -> void:
	_winding_up = false
	var hero := user as Hero
	var target := _aimed_at
	if not is_instance_valid(target) or not target.alive:
		target = hero.target
		if target == null:
			Log.info("skill", "%s fizzled: the target was lost during the wind-up and nothing else is tracked" % def.display_name)
			return
		Log.info("skill", "%s target died during the wind-up, thrown at %s instead" % [def.display_name, target.display_name])
	var glaive := (def as GlaiveDef).glaive_scene.instantiate() as GlaiveProjectile
	hero.get_parent().add_child(glaive)
	glaive.launch(self, hero.muzzle_position(), target)
