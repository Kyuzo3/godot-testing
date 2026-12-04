class_name ArrowRainZone
extends Node3D
## The Arrow Rain zone: a cylinder standing on the surface it was cast on. It hits every enemy
## inside ArrowRainDef.hit_count times, evenly spread over its duration, and slows enemies while
## they are inside. Numbers come from the skill's ArrowRainDef; this scene holds the look and the
## Hitbox, whose shape is resized to the def's radius and height when cast.

## Stats modifier source for the slow; one name so the slow never stacks.
const SLOW_SOURCE := &"arrow_rain_slow"

@export_group("Parts")
## Finds the enemies inside.
@export var hitbox: Area3D
@export var hitbox_shape: CollisionShape3D
## Flat marker on the ground, a unit disc scaled to the radius.
@export var ground_disc: Node3D
## Falling arrows; emitted from a ring at the zone's top.
@export var arrows: CPUParticles3D
@export_group("Look")
## Seconds the zone stays visible after its last hit, so falling arrows land.
@export_range(0.0, 3.0, 0.05) var linger: float = 0.5

var _user: Actor
var _def: ArrowRainDef
var _interval: float = 0.0
var _until_next: float = 0.0
var _ticks_done: int = 0
var _total: float = 0.0
var _hits: int = 0
var _victims: Array[Actor] = []
var _slowed: Array[Actor] = []
var _running: bool = false
## A copy of another machine's zone (see Net.show_copy): it shows the arrows and slows the monsters
## this machine runs, but never hits; the caster's machine deals every hit.
var is_copy: bool = false


## A basis whose Y axis is `normal`, for standing things on a surface.
static func basis_on(normal: Vector3) -> Basis:
	var up := normal.normalized()
	var reference := Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.99 else Vector3.RIGHT
	var x := reference.cross(up).normalized()
	var z := x.cross(up).normalized()
	return Basis(x, up, z)


func setup(by: Actor, rain: ArrowRainDef, point: Vector3, normal: Vector3) -> void:
	_user = by
	_def = rain
	global_transform = Transform3D(basis_on(normal), point)
	var shape := (hitbox_shape.shape as CylinderShape3D).duplicate() as CylinderShape3D
	shape.radius = rain.zone_radius
	shape.height = rain.zone_height
	hitbox_shape.shape = shape
	hitbox_shape.position = Vector3.UP * rain.zone_height * 0.5
	hitbox.collision_mask = Layers.MONSTER if by.team == Actor.Team.HERO else Layers.HERO
	hitbox.body_entered.connect(_on_body_entered)
	hitbox.body_exited.connect(_on_body_exited)
	if ground_disc != null:
		ground_disc.scale = Vector3(rain.zone_radius, 1.0, rain.zone_radius)
	if arrows != null:
		arrows.position = Vector3.UP * rain.zone_height
		arrows.emission_ring_radius = rain.zone_radius
		arrows.emitting = true
	# Hits land at the end of each slice of the duration, so the first comes after the Hitbox
	# has seen who is inside and the last lands as the zone ends.
	_interval = rain.zone_duration / rain.hit_count
	_until_next = _interval
	_running = true
	Log.info("arrow_rain", "zone started at (%.1f, %.1f, %.1f): radius %.1f m, %d hits of %.0f%% over %.1f s, slow %.0f%%" % [
		point.x, point.y, point.z, rain.zone_radius, rain.hit_count, rain.damage_coefficient * 100.0, rain.zone_duration, rain.slow_percent])


## On other machines: the zone cast by the Arrow Rain skill at `ability_path` (Net.show_copy setup).
func setup_copy(ability_path: NodePath, point: Vector3, normal: Vector3) -> void:
	var skill := Net.find(ability_path) as ArrowRain
	if skill == null or skill.user == null or not skill.def is ArrowRainDef:
		push_warning("[arrow_rain] zone copy: no Arrow Rain skill at %s here" % ability_path)
		queue_free()
		return
	Log.info("arrow_rain", "showing %s's zone (copy: no hits, slows only monsters this machine runs)" % skill.user.display_name)
	setup(skill.user, skill.def as ArrowRainDef, point, normal)


func _physics_process(delta: float) -> void:
	if not _running:
		return
	if not is_instance_valid(_user):
		_finish("its caster is gone")
		return
	_until_next -= delta
	while _running and _until_next <= 0.0:
		_until_next += _interval
		_hit_all()
		_ticks_done += 1
		if _ticks_done >= _def.hit_count:
			_finish("all %d hits done" % _def.hit_count)


func _hit_all() -> void:
	if is_copy:
		return
	for body in hitbox.get_overlapping_bodies():
		var victim := body as Actor
		if victim == null or not victim.alive or not _user.is_enemy_of(victim):
			continue
		var info := DamageInfo.from_attacker(_user, _def.damage_coefficient, _def.id, _def.proc_coefficient)
		info.position = victim.center()
		_total += Combat.deal(info, victim)
		_hits += 1
		if not _victims.has(victim):
			_victims.append(victim)


func _on_body_entered(body: Node3D) -> void:
	var victim := body as Actor
	if not _running or victim == null or not victim.alive or not _user.is_enemy_of(victim) or _slowed.has(victim):
		return
	if Net.online() and not victim.is_multiplayer_authority():
		# Speed is changed by the machine that runs the victim: its zone (original or copy) slows it.
		return
	victim.stats.set_modifier(SLOW_SOURCE, Stats.MOVE_SPEED, 0.0, -_def.slow_percent)
	_slowed.append(victim)
	Log.info("arrow_rain", "%s entered the zone: slowed %.0f%% (speed %.1f)" % [victim.display_name, _def.slow_percent, victim.stats.value(Stats.MOVE_SPEED)])


func _on_body_exited(body: Node3D) -> void:
	var victim := body as Actor
	if victim == null or not _slowed.has(victim):
		return
	_unslow(victim, "left the zone")


func _unslow(victim: Actor, why: String) -> void:
	_slowed.erase(victim)
	victim.stats.set_modifier(SLOW_SOURCE, Stats.MOVE_SPEED, 0.0, 0.0)
	Log.info("arrow_rain", "%s %s: slow removed (speed %.1f)" % [victim.display_name, why, victim.stats.value(Stats.MOVE_SPEED)])


func _release_all(why: String) -> void:
	var still := _slowed.duplicate()
	_slowed.clear()
	for victim in still:
		if is_instance_valid(victim):
			_slowed.append(victim)
			_unslow(victim, why)


func _finish(reason: String) -> void:
	_running = false
	_release_all("is free as the zone ended")
	hitbox.set_deferred(&"monitoring", false)
	if arrows != null:
		arrows.emitting = false
	Log.info("arrow_rain", "zone ended (%s): %d hits on %d enemies for %.1f total damage" % [reason, _hits, _victims.size(), _total])
	if linger > 0.0:
		get_tree().create_timer(linger, false, true).timeout.connect(queue_free)
	else:
		queue_free()


func _exit_tree() -> void:
	# Freed early (stage unloaded): never leave an enemy slowed.
	if _running:
		_running = false
		_release_all("is free as the zone was removed")
