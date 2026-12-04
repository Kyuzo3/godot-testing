class_name Strafe
extends Ability
## Fires StrafeDef.arrows seeking arrows at the hero's tracked target. Needs a target, like the game we follow.

var _queued: int = 0
var _interval_left: float = 0.0


func _extra_refusal() -> String:
	var hero := user as Hero
	if hero.attacks_blocked():
		return "another skill blocks attacks"
	return "" if hero.target != null else "no target in range"


func _activate() -> void:
	_queued = (def as StrafeDef).arrows
	_interval_left = 0.0
	_tick(0.0)


func _tick(delta: float) -> void:
	if _queued <= 0:
		return
	_interval_left -= delta
	while _queued > 0 and _interval_left <= 0.0:
		_fire_one()
		_queued -= 1
		_interval_left += (def as StrafeDef).arrow_interval / maxf(user.stats.value(Stats.ATTACK_SPEED), 0.01)


func _fire_one() -> void:
	var hero := user as Hero
	var strafe := def as StrafeDef
	if strafe.arrow_scene == null:
		push_error("[skill] %s has no arrow scene" % def.display_name)
		return
	var target := hero.target
	if target == null:
		Log.info("skill", "%s arrow dropped: target lost" % def.display_name)
		return
	# Projectile.launch() shows the arrow on the other machines (Net.echo_projectile) as a harmless copy.
	var arrow := strafe.arrow_scene.instantiate() as Projectile
	hero.get_parent().add_child(arrow)
	arrow.launch(hero.muzzle_position(), target.center(), make_damage(), target)
	Log.info("skill", "%s arrow at %s" % [def.display_name, target.display_name])
