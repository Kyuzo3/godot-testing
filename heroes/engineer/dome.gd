class_name EngiDome
extends Node3D
## One Ward Dome. For its duration:
## - Enemy projectiles about to cross into the dome from outside are destroyed. Projectile
##   (core/projectile.gd) has no body an Area3D could see, so the dome checks them by distance,
##   one step ahead. Shots fired from inside fly out.
## - Any other hit (hitscan, blasts) from an enemy outside on someone of the owner's team inside is
##   canceled through Combat.before_hit. Enemies that walk inside can still hit.
## Numbers come from the skill's EngiDomeDef; this scene holds the look and the DomeArea, whose
## DomeShape is resized to the radius.

## Frames of travel looked ahead when checking whether a shot is about to enter.
const LOOKAHEAD_STEPS := 2.0

## The dome's extent, sized to the def's radius (the radius source of truth at runtime is the def).
@export var dome_area: Area3D
@export var dome_shape: CollisionShape3D
## The visible bubble, a unit sphere scaled to the radius.
@export var bubble: Node3D

var blocked_shots: int = 0
var blocked_hits: int = 0
var _owner_actor: Actor
var _def: EngiDomeDef
var _radius: float = 1.0
var _time_left: float = 0.0
var _warned: bool = false
var _running: bool = false


func setup(by: Actor, dome_def: EngiDomeDef) -> void:
	_owner_actor = by
	_def = dome_def
	_radius = dome_def.radius
	_time_left = dome_def.duration
	var shape := (dome_shape.shape as SphereShape3D).duplicate() as SphereShape3D
	shape.radius = _radius
	dome_shape.shape = shape
	dome_area.monitoring = false
	dome_area.monitorable = false
	if bubble != null:
		bubble.scale = Vector3.ONE * _radius
	Combat.before_hit.connect(_on_before_hit)
	_running = true
	Log.info("dome", "%s up at (%.1f, %.1f, %.1f): radius %.1f m for %.1f s" % [
		name, global_position.x, global_position.y, global_position.z, _radius, _time_left])


func is_inside(point: Vector3) -> bool:
	return point.distance_to(global_position) <= _radius


func _physics_process(delta: float) -> void:
	if not _running:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		retire("lasted %.1f s" % _def.duration)
		return
	if not _warned and _time_left <= _def.warn_time:
		_warned = true
		Log.info("dome", "%s ending in %.1f s: flashing" % [name, _time_left])
	if _warned and bubble != null:
		bubble.visible = fmod(_time_left, 0.25) > 0.125
	_stop_incoming(delta)


## Destroys hostile projectiles that are outside now and inside within a couple of steps.
func _stop_incoming(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	for node in scene.get_children():
		var shot := node as Projectile
		if shot == null or shot.is_queued_for_deletion() or not _is_hostile(shot):
			continue
		var now := shot.global_position
		if is_inside(now):
			continue
		var ahead := now + shot.direction * shot.speed * delta * LOOKAHEAD_STEPS
		if is_inside(ahead) or _segment_enters(now, ahead):
			_block_shot(shot)


func _is_hostile(shot: Projectile) -> bool:
	# A shot whose attacker is gone (its monster died) still counts as an enemy shot.
	if shot.info == null or not is_instance_valid(shot.info.attacker):
		return true
	return _owner_actor.is_enemy_of(shot.info.attacker)


## True when the straight path from `a` to `b` passes within the radius.
func _segment_enters(a: Vector3, b: Vector3) -> bool:
	var center := global_position
	var ab := b - a
	var t := clampf((center - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (a + ab * t).distance_to(center) <= _radius


## The block decision for a projectile: it is destroyed before it can hit anyone inside.
func _block_shot(shot: Projectile) -> void:
	blocked_shots += 1
	var by := shot.info.attacker.display_name if shot.info != null and is_instance_valid(shot.info.attacker) else "a dead shooter"
	var source := shot.info.source if shot.info != null else &"?"
	Log.info("dome", "%s destroyed %s's %s at (%.1f, %.1f, %.1f) as it entered (%d stopped)" % [
		name, by, source, shot.global_position.x, shot.global_position.y, shot.global_position.z, blocked_shots])
	shot.queue_free()


## The block decision for any other hit: from an enemy outside onto the owner's team inside.
func _on_before_hit(info: DamageInfo, victim: Actor) -> void:
	if not _running or info.canceled or not is_instance_valid(_owner_actor):
		return
	if victim == null or _owner_actor.is_enemy_of(victim) or not is_inside(victim.center()):
		return
	if info.attacker == null or not _owner_actor.is_enemy_of(info.attacker) or is_inside(info.attacker.center()):
		return
	blocked_hits += 1
	info.canceled = true
	info.cancel_reason = "%s blocks hits from outside" % name


func retire(reason: String) -> void:
	if not _running:
		return
	_running = false
	if Combat.before_hit.is_connected(_on_before_hit):
		Combat.before_hit.disconnect(_on_before_hit)
	Log.info("dome", "%s down (%s): %d shots and %d hits stopped" % [name, reason, blocked_shots, blocked_hits])
	queue_free()


func _exit_tree() -> void:
	if Combat.before_hit.is_connected(_on_before_hit):
		Combat.before_hit.disconnect(_on_before_hit)
