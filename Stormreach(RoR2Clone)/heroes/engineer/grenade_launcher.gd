class_name EngiGrenades
extends EngineerAbility
## Ricochet Grenades (primary). Hold to load grenades, from min_grenades up to max_grenades over
## charge_time; release (or hold past auto_fire_time) fires them in a quick burst along the
## crosshair with a little random spread. Each grenade (grenade.gd) bounces off the world and blows
## up on an enemy. Numbers are in EngiGrenadeDef (grenades.tres).

var _charging: bool = false
var _charge_time: float = 0.0
var _loaded_logged: int = 0
var _to_fire: int = 0
var _fired: int = 0
var _until_next: float = 0.0
var _interval: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	super._ready()
	_rng.randomize()


func is_busy() -> bool:
	return _charging or _to_fire > 0


func _extra_refusal() -> String:
	var hero := user as Hero
	if hero != null and hero.attacks_blocked():
		return "another skill blocks attacks"
	if (def as EngiGrenadeDef).grenade_scene == null:
		push_error("[skill] %s has no grenade scene" % def.display_name)
		return "no grenade scene set"
	return ""


## Grenades loaded after holding for the current charge time.
func loaded() -> int:
	var g := def as EngiGrenadeDef
	var t := clampf(_charge_time / maxf(g.charge_time, 0.001), 0.0, 1.0)
	return mini(g.min_grenades + int(floor((g.max_grenades - g.min_grenades) * t + 0.0001)), g.max_grenades)


func is_charging() -> bool:
	return _charging


func _activate() -> void:
	_charging = true
	_charge_time = 0.0
	_loaded_logged = loaded()
	Log.info("skill", "%s charging: %d loaded, %d at %.1f s, fires itself at %.1f s" % [
		def.display_name, _loaded_logged, (def as EngiGrenadeDef).max_grenades, (def as EngiGrenadeDef).charge_time, (def as EngiGrenadeDef).auto_fire_time])


## The release fires what is loaded. A release with no charge running (a refused press) does nothing.
func _on_release() -> void:
	if _charging:
		_fire("released after %.2f s" % _charge_time)


func _tick(delta: float) -> void:
	if _charging:
		if not user.alive:
			_charging = false
			Log.info("skill", "%s charge dropped: the user died" % def.display_name)
			return
		_charge_time += delta
		var now := loaded()
		if now != _loaded_logged:
			_loaded_logged = now
			if now == (def as EngiGrenadeDef).max_grenades:
				Log.info("skill", "%s fully loaded: %d grenades" % [def.display_name, now])
		if _charge_time >= (def as EngiGrenadeDef).auto_fire_time:
			_fire("held %.1f s, fires itself" % (def as EngiGrenadeDef).auto_fire_time)
		return
	if _to_fire <= 0:
		return
	if not user.alive:
		Log.info("skill", "%s burst cut short: the user died with %d grenades left" % [def.display_name, _to_fire])
		_to_fire = 0
		return
	_until_next -= delta
	while _to_fire > 0 and _until_next <= 0.0:
		_launch_one()
		_to_fire -= 1
		_until_next += _interval
	if _to_fire == 0:
		Log.info("skill", "%s burst done: %d grenades fired" % [def.display_name, _fired])


func _fire(trigger: String) -> void:
	var g := def as EngiGrenadeDef
	_charging = false
	_to_fire = loaded()
	_fired = 0
	_interval = g.fire_duration / maxf(user.stats.value(Stats.ATTACK_SPEED), 0.01) / _to_fire
	_until_next = 0.0
	Log.info("skill", "%s firing %d grenades (%s), one every %.2f s" % [def.display_name, _to_fire, trigger, _interval])
	_tick(0.0)


func _launch_one() -> void:
	var g := def as EngiGrenadeDef
	var hero := user as Hero
	var from := hero.muzzle_position() if hero != null else user.center()
	var aim := hero.crosshair_point() if hero != null else from - user.global_basis.z * 10.0
	var direction := (aim - from).normalized()
	if direction.length() < 0.01:
		direction = Vector3.FORWARD
	direction = _spread(direction, g)
	var xform := Transform3D(Basis.IDENTITY, from)
	var grenade := _spawn_object(g.grenade_scene, xform) as EngiGrenade
	if grenade == null:
		return
	_fired += 1
	grenade.setup(user, g, direction * g.speed)
	_show_copies(g.grenade_scene, xform, &"setup_copy", [user.get_path(), g.resource_path, direction * g.speed])


## `direction` lobbed up by lob_degrees and turned by a random angle up to spread_degrees.
func _spread(direction: Vector3, g: EngiGrenadeDef) -> Vector3:
	var side := direction.cross(Vector3.UP)
	if side.length() < 0.01:
		side = Vector3.RIGHT
	side = side.normalized()
	var result := direction.rotated(side, deg_to_rad(g.lob_degrees))
	var off_angle := deg_to_rad(_rng.randf_range(0.0, g.spread_degrees))
	var around := _rng.randf_range(0.0, TAU)
	var tilt_axis := side.rotated(result, around)
	return result.rotated(tilt_axis, off_angle).normalized()
