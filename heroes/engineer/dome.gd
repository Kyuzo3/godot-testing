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
##
## Online it is protective, so it exists and works on every machine (Net.spawn, owned by the
## builder's peer): each machine stops the shots it simulates and cancels the hits it decides
## (a hit on a hero is decided by that hero's machine). Only the owner ends it, with Net.despawn;
## the others stop blocking at the same time and wait for that.

## Frames of travel looked ahead when checking whether a shot is about to enter.
const LOOKAHEAD_STEPS := 2.0
## Seconds a non-owner copy waits for the owner's despawn after its own timer ran out.
const DESPAWN_GRACE := 3.0

## The dome's extent, sized to the def's radius (the radius source of truth at runtime is the def).
@export var dome_area: Area3D
@export var dome_shape: CollisionShape3D
## The visible bubble, a unit sphere scaled to the radius.
@export var bubble: Node3D

var blocked_shots: int = 0
var blocked_hits: int = 0
var _owner_actor: Actor
## The builder's team, kept so the dome works on after its builder leaves.
var _team: Actor.Team = Actor.Team.HERO
var _def: EngiDomeDef
var _radius: float = 1.0
var _time_left: float = 0.0
var _warned: bool = false
var _running: bool = false
var _ended: bool = false
## From Net.spawn: {"owner": NodePath of the builder, "def": EngiDomeDef path}.
var _spawn_data: Dictionary = {}


## Called by Net before the dome enters the tree, on every machine (offline too).
func net_setup(data: Dictionary) -> void:
	_spawn_data = data


func _ready() -> void:
	if not _spawn_data.is_empty():
		# Deferred: Net places the node after it enters the tree.
		_setup_from_data.call_deferred()


func _setup_from_data() -> void:
	var by := Net.find(_spawn_data.get("owner", NodePath())) as Actor
	var dome_def := load(String(_spawn_data.get("def", ""))) as EngiDomeDef
	if by == null or dome_def == null:
		push_warning("[dome] %s: no builder at %s or no def at %s here" % [name, _spawn_data.get("owner"), _spawn_data.get("def")])
		return
	setup(by, dome_def)


## True offline, or on the machine of the player who placed it.
func is_owner_machine() -> bool:
	return not Net.online() or is_multiplayer_authority()


func setup(by: Actor, dome_def: EngiDomeDef) -> void:
	_owner_actor = by
	_team = by.team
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
	Log.info("dome", "%s up at (%.1f, %.1f, %.1f): radius %.1f m for %.1f s (%s)" % [
		name, global_position.x, global_position.y, global_position.z, _radius, _time_left,
		"placed here" if is_owner_machine() else "%s's, peer %d" % [by.display_name, get_multiplayer_authority()]])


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
	for node in get_tree().get_nodes_in_group(&"projectiles"):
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
	return shot.info.attacker.team != _team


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
	if not _running or info.canceled:
		return
	if victim == null or victim.team != _team or not is_inside(victim.center()):
		return
	if info.attacker == null or info.attacker.team == _team or is_inside(info.attacker.center()):
		return
	blocked_hits += 1
	info.canceled = true
	info.cancel_reason = "%s blocks hits from outside" % name


## Ends the dome. The owner removes it everywhere; another machine only stops blocking and waits
## for the owner's despawn (with a fallback if it never comes, for an owner who left).
func retire(reason: String) -> void:
	if _ended:
		return
	_ended = true
	_running = false
	if Combat.before_hit.is_connected(_on_before_hit):
		Combat.before_hit.disconnect(_on_before_hit)
	Log.info("dome", "%s down (%s): %d shots and %d hits stopped here" % [name, reason, blocked_shots, blocked_hits])
	if bubble != null:
		bubble.visible = false
	if is_owner_machine():
		Net.despawn(self)
	else:
		get_tree().create_timer(DESPAWN_GRACE, false, true).timeout.connect(_despawn_fallback)


func _despawn_fallback() -> void:
	Log.info("dome", "%s: no despawn from its owner within %.1f s, removing it here" % [name, DESPAWN_GRACE])
	queue_free()


func _exit_tree() -> void:
	if Combat.before_hit.is_connected(_on_before_hit):
		Combat.before_hit.disconnect(_on_before_hit)
