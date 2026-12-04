class_name EngiMine
extends Node3D
## One Tripwire Mine. Flies in an arc, sticks to the first world surface it touches (it passes
## enemies), then arms: weakly after weak_arm_time, fully after full_arm_time. While armed it
## watches its Trigger area each physics frame and goes off when an enemy is inside, hitting every
## enemy within blast_radius. Numbers come from the skill's EngiMineDef; this scene holds the look
## and the Trigger, whose TriggerShape is resized to each stage's radius.
## Online, other machines hold a copy with the same name (is_copy, made by Net.show_copy and
## setup_copy). It flies, sticks and lights up for show; it never watches or deals damage, and pops
## or goes only when the owner's mine says so (_copy_event).

enum State { FLYING, UNARMED, WEAK, FULL, SPENT }

const STATE_NAMES := ["flying", "unarmed", "weakly armed", "fully armed", "spent"]

## Finds enemies near the mine.
@export var trigger: Area3D
@export var trigger_shape: CollisionShape3D
## The ring drawn at the trigger radius once armed.
@export var range_ring: Node3D
## The light on top: off while unarmed, then lit.
@export var lamp: Node3D
## The body mesh, hidden when it blows up.
@export var body: Node3D
## The blast flash, shown for a moment when it blows up.
@export var flash: Node3D
## Seconds the blast flash stays.
@export_range(0.0, 2.0, 0.05) var flash_time: float = 0.25

var state: State = State.FLYING
var _owner_actor: Actor
var _def: EngiMineDef
var _velocity: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _landed_for: float = 0.0
## A copy of another machine's mine, for show only. Set by Net.show_copy.
var is_copy: bool = false
## The peer whose mine this copy shows; only it may send _copy_event.
var _owner_peer: int = 1


## On other machines: the same throw from paths and numbers, under the owner's mine's name.
func setup_copy(node_name: String, owner_path: NodePath, def_path: String, launch_velocity: Vector3) -> void:
	var by := Net.find(owner_path) as Actor
	var mine_def := load(def_path) as EngiMineDef
	if by == null or mine_def == null:
		Log.info("mine", "copy dropped: no thrower at %s or no def at %s here" % [owner_path, def_path])
		queue_free()
		return
	name = node_name
	if name != node_name:
		push_warning("[mine] copy could not take the name %s (got %s): the owner's events will miss it" % [node_name, name])
	_owner_peer = by.get_multiplayer_authority()
	setup(by, mine_def, launch_velocity)
	Log.info("mine", "copy %s of %s's mine thrown here" % [name, by.display_name])


func setup(by: Actor, mine_def: EngiMineDef, launch_velocity: Vector3) -> void:
	_owner_actor = by
	_def = mine_def
	_velocity = launch_velocity
	trigger.collision_mask = Layers.MONSTER if by.team == Actor.Team.HERO else Layers.HERO
	trigger.monitoring = false
	trigger_shape.shape = trigger_shape.shape.duplicate()
	if range_ring != null:
		range_ring.visible = false
	if lamp != null:
		lamp.visible = false
	if flash != null:
		flash.visible = false


func is_armed() -> bool:
	return state == State.WEAK or state == State.FULL


func _physics_process(delta: float) -> void:
	if _def == null or state == State.SPENT:
		return
	if not is_instance_valid(_owner_actor):
		retire("its owner is gone")
		return
	match state:
		State.FLYING:
			_fly(delta)
		State.UNARMED, State.WEAK, State.FULL:
			_landed_for += delta
			if state == State.UNARMED and _landed_for >= _def.weak_arm_time:
				_arm(State.WEAK, _def.weak_trigger_radius)
			if state == State.WEAK and _landed_for >= _def.full_arm_time:
				_arm(State.FULL, _def.full_trigger_radius)
			if is_armed():
				_watch()


func _fly(delta: float) -> void:
	_age += delta
	if _age >= _def.flight_timeout:
		_land(global_position, Vector3.UP, "flew %.1f s without touching ground" % _def.flight_timeout)
		return
	_velocity += Vector3.DOWN * _def.gravity * delta
	var next := global_position + _velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, next, Layers.WORLD, [_owner_actor.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = next
		return
	_land(hit.position, (hit.normal as Vector3).normalized(), "hit %s" % (hit.collider as Node).name)


func _land(point: Vector3, normal: Vector3, why: String) -> void:
	state = State.UNARMED
	_landed_for = 0.0
	global_transform = Transform3D(_basis_on(normal), point)
	Log.info("mine", "%s stuck at (%.1f, %.1f, %.1f) (%s): weak arm in %.1f s, full arm in %.1f s" % [
		name, point.x, point.y, point.z, why, _def.weak_arm_time, _def.full_arm_time])


## A basis whose Y axis is `normal`, so the mine sits flat on the surface.
static func _basis_on(normal: Vector3) -> Basis:
	var up := normal.normalized()
	var reference := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x := reference.cross(up).normalized()
	return Basis(x, up, x.cross(up).normalized())


func _arm(new_state: State, radius: float) -> void:
	state = new_state
	(trigger_shape.shape as SphereShape3D).radius = radius
	trigger.monitoring = not is_copy
	if range_ring != null:
		range_ring.visible = true
		range_ring.scale = Vector3(radius, 1.0, radius)
	if lamp != null:
		lamp.visible = true
	Log.info("mine", "%s %s: trigger %.1f m, blast %.0f%% in %.1f m" % [
		name, STATE_NAMES[state], radius, _coefficient() * 100.0, _def.blast_radius])


func _coefficient() -> float:
	return _def.damage_coefficient if state == State.FULL else _def.weak_coefficient


## Polled every frame: an enemy already inside at arm time, or moved in, still sets it off.
func _watch() -> void:
	if is_copy:
		return  # the owner's mine decides when it goes off
	for body_node in trigger.get_overlapping_bodies():
		var victim := body_node as Actor
		if victim != null and victim.alive and _owner_actor.is_enemy_of(victim):
			_detonate("%s came within %.1f m" % [victim.display_name, (trigger_shape.shape as SphereShape3D).radius], victim)
			return


func _detonate(reason: String, trigger_victim: Actor) -> void:
	var stage_name: String = STATE_NAMES[state]
	var coefficient := _coefficient()
	state = State.SPENT
	trigger.set_deferred(&"monitoring", false)
	var count := _blast(global_position, coefficient, trigger_victim)
	Log.info("mine", "%s went off %s (%s): %.0f%% to %d enemies in %.1f m" % [name, stage_name, reason, coefficient * 100.0, count, _def.blast_radius])
	_tell_copies("pop")
	_pop()


## The blast's look: hide the mine, flash, then free it.
func _pop() -> void:
	state = State.SPENT
	if body != null:
		body.visible = false
	if range_ring != null:
		range_ring.visible = false
	if flash != null and flash_time > 0.0:
		flash.visible = true
		flash.scale = Vector3.ONE * (_def.blast_radius if _def != null else 1.0)
		get_tree().create_timer(flash_time, false, true).timeout.connect(queue_free)
	else:
		queue_free()


## The hit decision: every enemy of the owner within the blast radius takes the stage's damage.
func _blast(point: Vector3, coefficient: float, trigger_victim: Actor) -> int:
	var victims := Targeting.enemies_near(_owner_actor, point, _def.blast_radius)
	# The enemy that set it off is always hit, even a big one whose center is outside the radius.
	if trigger_victim != null and trigger_victim.alive and not victims.has(trigger_victim):
		victims.push_front(trigger_victim)
	for victim in victims:
		var info := DamageInfo.from_attacker(_owner_actor, coefficient, _def.id, _def.proc_coefficient)
		info.position = point
		Combat.deal(info, victim)
	return victims.size()


## Removes the mine without a blast.
func retire(reason: String) -> void:
	if state == State.SPENT:
		return
	Log.info("mine", "%s removed while %s: %s" % [name, STATE_NAMES[state], reason])
	state = State.SPENT
	if not is_copy:
		_tell_copies("remove")
	queue_free()


# --- Network ----------------------------------------------------------------------

## The owner's mine tells its copies on the other machines (same name) to pop or go.
func _tell_copies(event: String) -> void:
	if Net.online() and not is_copy:
		_copy_event.rpc(event)


@rpc("any_peer", "reliable")
func _copy_event(event: String) -> void:
	if not is_copy:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender != _owner_peer:
		push_warning("[mine] %s: event %s from peer %d, but the mine is peer %d's" % [name, event, sender, _owner_peer])
		return
	match event:
		"pop":
			Log.info("mine", "copy %s went off on its owner's machine: popping here (no damage here)" % name)
			_pop()
		"remove":
			Log.info("mine", "copy %s removed on its owner's machine" % name)
			state = State.SPENT
			queue_free()
