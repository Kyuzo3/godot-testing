class_name EngiSentry
extends Actor
## One Bolt Sentry: a standing turret on the builder's team. It copies the builder's items when it
## is placed (later pickups do not reach it until a new one is placed), keeps the builder's level,
## and shoots the nearest enemy in range with line of sight, as a hitscan bolt.
## Its health and damage are in sentry_stats.tres; its gun numbers come from the skill's EngiSentryDef.
##
## Its inventory node is named SentryInventory, not Inventory, so item pickups (which look for a
## child named Inventory) never go into a sentry.
##
## Online it is shared state: Net.spawn makes it on every machine, owned by the builder's peer, and
## NetSync mirrors its position and health. Only the owner's sentry aims, shoots and deals damage;
## other machines see each bolt through a tracer copy (Net.show_copy). The owner copies the items,
## and the Inventory mirrors them to the other machines' sentry. Only the owner removes it (Net.despawn).

## Meters per second squared pulling it down onto the ground.
@export_range(0, 100) var gravity: float = 20.0

@export_group("Parts")
## Turns to face the target.
@export var head: Node3D
## Where bolts leave the barrel.
@export var muzzle: Marker3D
## A unit-length beam along -Z, stretched from the muzzle to the hit point for a moment per shot.
@export var tracer: Node3D
## Holds the copied items. Its script is items/inventory.gd.
@export var inventory: Inventory

var builder: Actor
var target: Actor
var shots: int = 0
var _def: EngiSentryDef
var _cooldown_left: float = 0.0
var _tracer_left: float = 0.0
var _retired: bool = false
## From Net.spawn: {"builder": NodePath, "def": EngiSentryDef path}.
var _spawn_data: Dictionary = {}


## Called by Net before the sentry enters the tree, on every machine (offline too).
func net_setup(data: Dictionary) -> void:
	_spawn_data = data


func _ready() -> void:
	if not _spawn_data.is_empty():
		# Deferred: Net places the node after it enters the tree.
		_setup_from_data.call_deferred()


func _setup_from_data() -> void:
	var by := Net.find(_spawn_data.get("builder", NodePath())) as Actor
	var sentry_def := load(String(_spawn_data.get("def", ""))) as EngiSentryDef
	if by == null or sentry_def == null:
		push_warning("[sentry] %s: no builder at %s or no def at %s here" % [name, _spawn_data.get("builder"), _spawn_data.get("def")])
		return
	setup(by, sentry_def)


## True offline, or on the builder's machine: the sentry that aims, shoots and decides.
func is_owner_machine() -> bool:
	return not Net.online() or is_multiplayer_authority()


func setup(by: Actor, sentry_def: EngiSentryDef) -> void:
	builder = by
	_def = sentry_def
	team = by.team
	stats.level = by.stats.level
	health = max_health()
	if tracer != null:
		tracer.visible = false
	if is_owner_machine():
		var copied := _copy_items(by)
		Log.info("sentry", "%s built by %s: %s, %d items copied, range %.0f m, a bolt every %.2f s" % [
			name, by.display_name, stats.describe(), copied, _def.target_range, _shot_interval()])
	else:
		Log.info("sentry", "%s built by %s on peer %d: shown here, its items arrive from there" % [
			name, by.display_name, get_multiplayer_authority()])


## Gives the sentry the same items, in the same counts, as the builder carries now.
## Online, the sentry's Inventory mirrors each add to the other machines.
func _copy_items(by: Actor) -> int:
	if inventory == null:
		push_error("[sentry] %s has no inventory node" % name)
		return 0
	var from := by.get_node_or_null(^"Inventory") as Inventory
	if from == null:
		Log.info("sentry", "%s: %s carries no inventory, nothing to copy" % [name, by.display_name])
		return 0
	var copied := 0
	for item in from.items():
		var count := from.count_of(item.id)
		inventory.add_item(item, count)
		copied += count
	return copied


func _shot_interval() -> float:
	return _def.shot_interval / maxf(stats.value(Stats.ATTACK_SPEED), 0.01)


func _physics_process(delta: float) -> void:
	if not alive or _def == null:
		return
	_follow_level()
	if _tracer_left > 0.0:
		_tracer_left -= delta
		if _tracer_left <= 0.0 and tracer != null:
			tracer.visible = false
	if not is_owner_machine():
		# A copy: NetSync moves it. If its builder left the game, nobody will remove it: do it here.
		if not is_instance_valid(builder):
			Log.info("sentry", "%s: its builder is gone, removing the copy here" % name)
			queue_free()
		return
	if not is_on_floor():
		velocity.y -= gravity * delta
	velocity.x = 0.0
	velocity.z = 0.0
	move_and_slide()
	_update_target()
	_cooldown_left -= delta
	if target != null and _cooldown_left <= 0.0:
		_shoot(target)
		_cooldown_left = _shot_interval()


## The sentry keeps its builder's level.
func _follow_level() -> void:
	if is_instance_valid(builder) and builder.stats.level != stats.level:
		stats.level = builder.stats.level
		Log.info("sentry", "%s follows %s to level %d: %s" % [name, builder.display_name, stats.level, stats.describe()])


func _update_target() -> void:
	if _still_good(target):
		return
	var found: Actor = null
	for other in Targeting.enemies_near(self, center(), _def.target_range):
		if Targeting.has_line_of_sight(self, muzzle.global_position, other.center()):
			found = other
			break
	if not is_instance_valid(target):
		target = null
	if found != target:
		target = found
		Log.info("sentry", "%s %s" % [name, "targets %s (%.1f m)" % [found.display_name, center().distance_to(found.center())] if found != null else "has no target in range"])


## `other` is untyped: the kept target may already be freed, and a typed argument would error.
func _still_good(other: Variant) -> bool:
	if not is_instance_valid(other):
		return false
	var actor := other as Actor
	return actor != null and actor.alive and center().distance_to(actor.center()) <= _def.target_range \
		and Targeting.has_line_of_sight(self, muzzle.global_position, actor.center())


## The hit decision (owner's machine only): a hitscan bolt toward `victim`; the first enemy or wall
## on the line stops it. A hit on another machine's actor is sent there by Combat.deal.
func _shoot(victim: Actor) -> void:
	var from := muzzle.global_position
	var direction := (victim.center() - from).normalized()
	if head != null:
		var flat := Vector3(direction.x, 0.0, direction.z)
		if flat.length() > 0.01:
			head.global_basis = Basis.looking_at(flat.normalized(), Vector3.UP)
	var mask := Layers.WORLD | (Layers.MONSTER if team == Team.HERO else Layers.HERO)
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * _def.shot_range, mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = hit.position if not hit.is_empty() else from + direction * _def.shot_range
	_show_tracer(from, end)
	if _def.tracer_copy_scene != null:
		Net.show_copy(_def.tracer_copy_scene.resource_path, Transform3D(Basis(), from), &"setup", [from, end, _def.tracer_time])
	shots += 1
	var struck := hit.collider as Actor if not hit.is_empty() else null
	if struck == null or not is_enemy_of(struck):
		Log.info("sentry", "%s bolt at %s missed: %s" % [name, victim.display_name,
			"blocked by %s" % (hit.collider as Node).name if not hit.is_empty() else "nothing on the line (the target has no body in the physics space)"])
		return
	var info := DamageInfo.from_attacker(self, _def.damage_coefficient, _def.id, _def.proc_coefficient)
	info.position = end
	Combat.deal(info, struck)


func _show_tracer(from: Vector3, to: Vector3) -> void:
	if tracer == null or _def.tracer_time <= 0.0:
		return
	var length := from.distance_to(to)
	if length < 0.05:
		return
	tracer.global_transform = Transform3D(Basis.looking_at((to - from) / length, Vector3.UP if absf((to - from).normalized().y) < 0.99 else Vector3.RIGHT), from)
	tracer.scale = Vector3(1.0, 1.0, length)
	tracer.visible = true
	_tracer_left = _def.tracer_time


## Removes the sentry without dying (replaced, tests). Only the owner removes it, on every machine.
func retire(reason: String) -> void:
	if _retired:
		return
	if not is_owner_machine():
		push_warning("[sentry] %s: retire (%s) asked on a machine that does not own it: ignored" % [name, reason])
		return
	_retired = true
	alive = false
	Log.info("sentry", "%s removed (%s) after %d bolts" % [name, reason, shots])
	Net.despawn(self)


func _on_death(info: DamageInfo) -> void:
	Log.info("sentry", "%s destroyed by %s after %d bolts" % [name, info.source if info != null else "unknown", shots])
	queue_free()
