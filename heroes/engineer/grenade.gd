class_name EngiGrenade
extends Node3D
## One Ricochet Grenade in flight. Falls under gravity, bounces off the world up to max_bounces
## times, and blows up on the first enemy it touches, on the world contact after its last bounce,
## or when its fuse runs out. The blast hits every enemy within blast_radius.
## Numbers come from the skill's EngiGrenadeDef; this scene holds only the look.
## Online, other machines run a copy (is_copy, made by Net.show_copy and setup_copy): it flies and
## blows up for show but never deals damage. Only the thrower's machine judges the blast.

## The body mesh, hidden when it blows up.
@export var body: Node3D
## The blast flash, shown for a moment when it blows up.
@export var flash: Node3D
## Seconds the blast flash stays.
@export_range(0.0, 2.0, 0.05) var flash_time: float = 0.2

## Sent when it blows up: bounces made and why it went off.
signal exploded(bounces_made: int, reason: String)

var _owner_actor: Actor
var _def: EngiGrenadeDef
var _velocity: Vector3 = Vector3.ZERO
## Times it has bounced off the world.
var bounces: int = 0
var _age: float = 0.0
var _done: bool = false
var _mask: int = Layers.WORLD
## A copy of another machine's grenade, for show only. Set by Net.show_copy.
var is_copy: bool = false


## On other machines: the same flight from paths and numbers (show_copy sends no Nodes).
func setup_copy(owner_path: NodePath, def_path: String, launch_velocity: Vector3) -> void:
	var by := Net.find(owner_path) as Actor
	var grenade_def := load(def_path) as EngiGrenadeDef
	if by == null or grenade_def == null:
		Log.info("grenade", "copy dropped: no thrower at %s or no def at %s here" % [owner_path, def_path])
		queue_free()
		return
	setup(by, grenade_def, launch_velocity)


func setup(by: Actor, grenade_def: EngiGrenadeDef, launch_velocity: Vector3) -> void:
	_owner_actor = by
	_def = grenade_def
	_velocity = launch_velocity
	_mask = Layers.WORLD | (Layers.MONSTER if by.team == Actor.Team.HERO else Layers.HERO)
	if flash != null:
		flash.visible = false


func _physics_process(delta: float) -> void:
	if _done or _def == null:
		return
	if not is_instance_valid(_owner_actor):
		_finish("its thrower is gone")
		return
	_age += delta
	if _age >= _def.fuse:
		_explode("fuse ran out after %.1f s" % _def.fuse)
		return
	_velocity += Vector3.DOWN * _def.gravity * delta
	var next := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, _mask, [_owner_actor.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = next
		return
	global_position = hit.position
	var victim := hit.collider as Actor
	if victim != null:
		_explode("hit %s" % victim.display_name, victim)
		return
	if bounces >= _def.max_bounces:
		_explode("landed after %d bounces" % bounces)
		return
	bounces += 1
	var normal := (hit.normal as Vector3).normalized()
	_velocity = _velocity.bounce(normal) * _def.bounce_keep
	global_position += normal * 0.05


func _explode(reason: String, struck: Actor = null) -> void:
	_done = true
	if is_copy:
		Log.info("grenade", "copy of %s's grenade popped at (%.1f, %.1f, %.1f): %s (no damage here)" % [
			_owner_actor.display_name, global_position.x, global_position.y, global_position.z, reason])
	else:
		var count := _blast(global_position, struck)
		Log.info("grenade", "exploded at (%.1f, %.1f, %.1f): %s, %d enemies in %.1f m" % [
			global_position.x, global_position.y, global_position.z, reason, count, _def.blast_radius])
	exploded.emit(bounces, reason)
	if body != null:
		body.visible = false
	if flash != null and flash_time > 0.0:
		flash.visible = true
		flash.scale = Vector3.ONE * _def.blast_radius
		get_tree().create_timer(flash_time, false, true).timeout.connect(queue_free)
	else:
		queue_free()


## The hit decision: every enemy of the thrower within the blast radius takes one grenade's damage.
func _blast(point: Vector3, struck: Actor) -> int:
	var victims := Targeting.enemies_near(_owner_actor, point, _def.blast_radius)
	# A big enemy struck at its edge may have its center outside the radius: it is always hit.
	if struck != null and struck.alive and _owner_actor.is_enemy_of(struck) and not victims.has(struck):
		victims.push_front(struck)
	for victim in victims:
		var info := DamageInfo.from_attacker(_owner_actor, _def.damage_coefficient, _def.id, _def.proc_coefficient)
		info.position = point
		Combat.deal(info, victim)
	return victims.size()


func _finish(reason: String) -> void:
	_done = true
	Log.info("grenade", "removed without a blast: %s" % reason)
	queue_free()
