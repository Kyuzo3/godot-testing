class_name ArrowRain
extends Ability
## Arrow Rain (special skill). The hero hops up and hangs in the air (Hero.hovering) in an aim mode
## with a ground reticle under the crosshair. Primary or special confirms; after a few seconds it
## casts by itself. The zone (arrow_rain_zone.gd) then hits and slows enemies, and the hero drops.
## Numbers are in ArrowRainDef (arrow_rain.tres).

## How far below the range limit a ray looks for ground when the crosshair points at the sky.
const GROUND_PROBE_DEPTH := 500.0

var _aiming: bool = false
var _aim_time: float = 0.0
var _hop_left: float = 0.0
var _reticle: Node3D
var _aim_valid: bool = false
var _aim_point: Vector3 = Vector3.ZERO
var _aim_normal: Vector3 = Vector3.UP
## The last aim point that was on ground, used if the crosshair leaves the ground at the cast.
var _last_valid: bool = false
var _last_point: Vector3 = Vector3.ZERO
var _last_normal: Vector3 = Vector3.UP


func is_busy() -> bool:
	return _aiming


## True while aiming: a primary press confirms the cast and should not also shoot.
func blocks_attacks() -> bool:
	return _aiming


## While aiming, the special button confirms the cast instead of being refused as "already running".
func press() -> void:
	if _aiming:
		held = true
		_confirm("special pressed")
		return
	super.press()


func _activate() -> void:
	var hero := user as Hero
	var rain := def as ArrowRainDef
	_aiming = true
	_aim_time = 0.0
	_last_valid = false
	_aim_valid = false
	_hop_left = rain.hop_height
	hero.hovering = true
	hero.velocity = Vector3.ZERO
	if rain.reticle_scene != null:
		_reticle = rain.reticle_scene.instantiate() as Node3D
		hero.get_parent().add_child(_reticle)
		_reticle.scale = Vector3(rain.zone_radius, 1.0, rain.zone_radius)
		_reticle.visible = false
	else:
		push_warning("[skill] %s has no reticle scene: aiming without a marker" % def.display_name)
	Log.info("skill", "%s hop %.1f m up from (%.1f, %.1f, %.1f), aiming for up to %.1f s" % [
		def.display_name, rain.hop_height, hero.global_position.x, hero.global_position.y, hero.global_position.z, rain.auto_cast_time])
	if rain.hop_time <= 0.0:
		_hop(hero, _hop_left)
	_update_aim(hero)


func _tick(delta: float) -> void:
	if not _aiming:
		return
	var hero := user as Hero
	var rain := def as ArrowRainDef
	if not hero.alive:
		_end_aim("the hero died")
		return
	# Set every frame so a Blink during the aim can't drop the hover.
	hero.hovering = true
	if _hop_left > 0.0:
		_hop(hero, minf(rain.hop_height / rain.hop_time * delta, _hop_left))
	_update_aim(hero)
	_aim_time += delta
	if hero.input_enabled and Input.is_action_just_pressed(&"primary"):
		_confirm("primary pressed")
	elif _aim_time >= rain.auto_cast_time:
		_confirm("auto-cast after %.1f s" % rain.auto_cast_time)


func _hop(hero: Hero, rise: float) -> void:
	_hop_left -= rise
	var collision := hero.move_and_collide(Vector3.UP * rise)
	if collision != null:
		Log.info("skill", "%s hop stopped by %s at %.1f m" % [def.display_name, (collision.get_collider() as Node).name, (def as ArrowRainDef).hop_height - _hop_left])
		_hop_left = 0.0


## Finds the ground under the crosshair and moves the reticle there.
func _update_aim(hero: Hero) -> void:
	var rain := def as ArrowRainDef
	var space := hero.get_world_3d().direct_space_state
	var from := hero.camera.global_position
	var far := from + hero.aim_direction() * rain.max_aim_range
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, far, Layers.WORLD, [hero.get_rid()]))
	if hit.is_empty():
		# The crosshair is on the sky or past the range: aim at the ground below the farthest point.
		hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(far, far + Vector3.DOWN * GROUND_PROBE_DEPTH, Layers.WORLD, [hero.get_rid()]))
	var valid := not hit.is_empty()
	if valid != _aim_valid:
		Log.info("skill", "%s aim %s" % [def.display_name, "on ground" if valid else "has no ground within %.0f m" % rain.max_aim_range])
	_aim_valid = valid
	if valid:
		_aim_point = hit.position
		_aim_normal = (hit.normal as Vector3).normalized()
		_last_valid = true
		_last_point = _aim_point
		_last_normal = _aim_normal
	if _reticle != null:
		_reticle.visible = valid
		if valid:
			_reticle.global_transform = Transform3D(ArrowRainZone.basis_on(_aim_normal), _aim_point + _aim_normal * 0.05)
			_reticle.scale = Vector3(rain.zone_radius, 1.0, rain.zone_radius)


func _confirm(trigger: String) -> void:
	var rain := def as ArrowRainDef
	var point := _aim_point
	var normal := _aim_normal
	if not _aim_valid:
		if not _last_valid:
			if trigger.begins_with("auto"):
				_end_aim("%s with no ground ever under the crosshair: nothing cast" % trigger)
			else:
				Log.info("skill", "%s cast refused (%s): no ground under the crosshair within %.0f m" % [def.display_name, trigger, rain.max_aim_range])
			return
		point = _last_point
		normal = _last_normal
		Log.info("skill", "%s crosshair is off the ground: casting at the last ground it was on" % def.display_name)
	if rain.zone_scene == null:
		push_error("[skill] %s has no zone scene" % def.display_name)
		_end_aim("no zone scene set")
		return
	var zone := rain.zone_scene.instantiate() as ArrowRainZone
	user.get_parent().add_child(zone)
	zone.setup(user, rain, point, normal)
	Net.show_copy(rain.zone_scene.resource_path, zone.global_transform, &"setup_copy", [get_path(), point, normal])
	_end_aim("cast (%s) at (%.1f, %.1f, %.1f), %.1f m from the hero" % [trigger, point.x, point.y, point.z, user.global_position.distance_to(point)])


func _end_aim(reason: String) -> void:
	var hero := user as Hero
	_aiming = false
	_hop_left = 0.0
	hero.hovering = false
	hero.velocity = Vector3.ZERO
	if is_instance_valid(_reticle):
		_reticle.queue_free()
	_reticle = null
	Log.info("skill", "%s aim ended after %.2f s: %s; the hero drops from %.1f m" % [def.display_name, _aim_time, reason, hero.global_position.y])


func _exit_tree() -> void:
	if is_instance_valid(_reticle):
		_reticle.queue_free()
