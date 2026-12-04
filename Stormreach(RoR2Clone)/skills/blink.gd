class_name Blink
extends Ability
## Blink (utility skill). The hero vanishes and dashes along the camera direction (up and down
## included) at BlinkDef.speed_multiplier x move speed for BlinkDef.duration, then reappears with
## no vertical speed. It moves by collision tests, so it slides along floors and stops at walls,
## never ending inside geometry. Numbers are in BlinkDef (blink.tres).

## Collision passes per frame when the dash slides along surfaces.
const MAX_SLIDES := 4

var _blinking: bool = false
var _time_left: float = 0.0
var _direction: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _start: Vector3 = Vector3.ZERO
var _blocked_by: String = ""


func is_busy() -> bool:
	return _blinking


## True while dashing. The hero can't attack during it (see the report: Strafe needs a hook to ask).
func blocks_attacks() -> bool:
	return _blinking


func _activate() -> void:
	var hero := user as Hero
	var blink := def as BlinkDef
	_direction = hero.aim_direction().normalized()
	_speed = hero.stats.value(Stats.MOVE_SPEED) * blink.speed_multiplier
	_time_left = blink.duration
	_start = hero.global_position
	_blocked_by = ""
	_blinking = true
	hero.hovering = true
	hero.velocity = Vector3.ZERO
	if blink.hide_model:
		hero.model.visible = false
		_show_model_elsewhere(false)
	Log.info("skill", "%s from (%.1f, %.1f, %.1f) toward (%.2f, %.2f, %.2f) at %.1f m/s for %.2f s (up to %.1f m)" % [
		def.display_name, _start.x, _start.y, _start.z, _direction.x, _direction.y, _direction.z, _speed, _time_left, _speed * _time_left])


func _tick(delta: float) -> void:
	if not _blinking:
		return
	var hero := user as Hero
	if not hero.alive:
		_end("the hero died")
		return
	# The hero stands still while hovering; keep it so for the whole dash.
	hero.hovering = true
	var step := minf(delta, _time_left)
	_time_left -= step
	_move(hero, _direction * _speed * step)
	if _time_left <= 0.0:
		_end("")


## Moves by `motion`, sliding along whatever it touches.
func _move(hero: Hero, motion: Vector3) -> void:
	var remaining := motion
	for i in MAX_SLIDES:
		if remaining.length() < 0.001:
			return
		var collision := hero.move_and_collide(remaining)
		if collision == null:
			return
		var normal := collision.get_normal()
		var collider := collision.get_collider() as Node
		# A surface facing against the dash (a wall ahead, not the floor slid along) is worth a log line.
		if _blocked_by.is_empty() and normal.dot(_direction) < -0.5:
			_blocked_by = collider.name if collider != null else "geometry"
		remaining = collision.get_remainder().slide(normal)


func _end(reason: String) -> void:
	var hero := user as Hero
	_blinking = false
	# Arrow Rain sets hovering again on its next tick if it is still aiming.
	hero.hovering = false
	hero.velocity.y = 0.0
	hero.model.visible = true
	if (def as BlinkDef).hide_model:
		_show_model_elsewhere(true)
	var end := hero.global_position
	var why := reason
	if why.is_empty():
		why = "stopped against %s" % _blocked_by if not _blocked_by.is_empty() else "full length"
	Log.info("skill", "%s ended at (%.1f, %.1f, %.1f), %.1f m from the start: %s" % [def.display_name, end.x, end.y, end.z, _start.distance_to(end), why])


# --- Network ------------------------------------------------------------------

## The hero's copies on other machines vanish and come back with it. The skill node has the same path
## and owner everywhere, so the owner calls this on its copies.
func _show_model_elsewhere(shown: bool) -> void:
	if Net.online() and is_multiplayer_authority():
		_set_model_shown.rpc(shown)


@rpc("authority", "call_remote", "reliable")
func _set_model_shown(shown: bool) -> void:
	var hero := user as Hero
	if hero == null:
		return
	hero.model.visible = shown
	Log.info("skill", "%s's copy %s (%s on its machine)" % [hero.display_name, "reappears" if shown else "vanishes", def.display_name])
