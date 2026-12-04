class_name GlaiveProjectile
extends Node3D
## The Laser Glaive disc in flight. Seeks its target straight through terrain, hits it,
## then bounces to the nearest enemy within the bounce range until the bounces run out.
## Its numbers come from the skill's GlaiveDef; only the look is tuned here.

## Sent when the disc is done: hits dealt and total damage.
signal finished(hits: int, total_damage: float)

@export_group("Look")
## Degrees per second the disc spins.
@export_range(0, 7200) var spin_speed: float = 1440.0
## The spinning part.
@export var spinner: Node3D

var _skill: LaserGlaive
var _def: GlaiveDef
var _target: Actor
var _previous: Actor
var _hit_actors: Array[Actor] = []
var _hits: int = 0
var _coefficient: float = 0.0
var _total: float = 0.0
var _leg_age: float = 0.0
var _done: bool = false
## A copy of one leg of another machine's glaive (see Net.show_copy): it flies to the target the thrower
## picked and vanishes there. It never hits and never picks targets; each bounce is a new leg copy.
var is_copy: bool = false


## Starts the flight from `from` toward `first_target`, using `skill`'s user and numbers.
func launch(skill: LaserGlaive, from: Vector3, first_target: Actor) -> void:
	_skill = skill
	_def = skill.def as GlaiveDef
	_target = first_target
	_coefficient = _def.damage_coefficient
	global_position = from
	Log.info("glaive", "thrown at %s (%.1f m away, %.0f m/s)" % [first_target.display_name, from.distance_to(first_target.center()), _def.speed])
	_show_leg()


## On other machines: one leg of the glaive thrown by the skill at `skill_path`, toward `target_path`.
func setup_copy(skill_path: NodePath, target_path: NodePath) -> void:
	_skill = Net.find(skill_path) as LaserGlaive
	_target = Net.find(target_path) as Actor
	if _skill == null or not _skill.def is GlaiveDef or _target == null:
		Log.info("glaive", "leg copy dropped: thrower or target is gone here (%s -> %s)" % [skill_path, target_path])
		_done = true
		queue_free()
		return
	_def = _skill.def as GlaiveDef
	Log.info("glaive", "showing a leg copy toward %s" % _target.display_name)


## Shows the leg toward `_target` on the other machines.
func _show_leg() -> void:
	if not is_copy and Net.online():
		Net.show_copy(scene_file_path, global_transform, &"setup_copy", [_skill.get_path(), _target.get_path()])


## A leg copy: fly to the target, then vanish. The thrower's machine sends the next leg.
func _copy_physics(delta: float) -> void:
	_leg_age += delta
	if not is_instance_valid(_target) or not _target.alive or _leg_age > _def.leg_timeout:
		_done = true
		queue_free()
		return
	var to := _target.center() - global_position
	var step := _def.speed * delta
	if to.length() <= step:
		_done = true
		queue_free()
	else:
		global_position += to.normalized() * step


func _process(delta: float) -> void:
	if spinner != null:
		spinner.rotate_object_local(Vector3.UP, deg_to_rad(spin_speed) * delta)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if is_copy:
		_copy_physics(delta)
		return
	if not is_instance_valid(_skill) or not is_instance_valid(_skill.user):
		_finish("its thrower is gone")
		return
	if not is_instance_valid(_target) or not _target.alive:
		var replacement := _next_target(global_position)
		if replacement == null:
			_finish("its target died and no enemy is within %.0f m" % _def.bounce_range)
			return
		Log.info("glaive", "target lost in flight, seeking %s instead" % replacement.display_name)
		_target = replacement
		_leg_age = 0.0
		_show_leg()
	_leg_age += delta
	if _leg_age > _def.leg_timeout:
		_finish("could not reach %s in %.1f s" % [_target.display_name, _def.leg_timeout])
		return
	var to := _target.center() - global_position
	var step := _def.speed * delta
	if to.length() <= step:
		global_position = _target.center()
		_hit(_target)
	else:
		global_position += to.normalized() * step


func _hit(victim: Actor) -> void:
	var info := DamageInfo.from_attacker(_skill.user, _coefficient, _def.id, _def.proc_coefficient)
	info.position = victim.center()
	var dealt := Combat.deal(info, victim)
	_hits += 1
	_total += dealt
	_hit_actors.append(victim)
	_previous = victim
	var bounces_done := _hits - 1
	Log.info("glaive", "hit %d on %s: %.0f%% for %.1f%s" % [_hits, victim.display_name, _coefficient * 100.0, dealt, " (crit)" if info.crit else ""])
	if bounces_done >= _def.max_bounces:
		_finish("all %d bounces used" % _def.max_bounces)
		return
	var next := _next_target(victim.center())
	if next == null:
		_finish("no other enemy within %.0f m of %s" % [_def.bounce_range, victim.display_name])
		return
	_coefficient *= _def.bounce_damage_multiplier
	_target = next
	_leg_age = 0.0
	_show_leg()
	Log.info("glaive", "bounce %d/%d to %s (%.1f m), next hit %.0f%%" % [bounces_done + 1, _def.max_bounces, next.display_name, victim.center().distance_to(next.center()), _coefficient * 100.0])


## The nearest living enemy within the bounce range of `point`, never the one just hit.
func _next_target(point: Vector3) -> Actor:
	var exclude: Array = [_previous] if is_instance_valid(_previous) else []
	if not _def.can_return_to_earlier_targets:
		exclude.append_array(_hit_actors)
	var found := Targeting.enemies_near(_skill.user, point, _def.bounce_range, exclude)
	return found[0] if not found.is_empty() else null


func _finish(reason: String) -> void:
	_done = true
	Log.info("glaive", "done after %d hits for %.1f total damage: %s" % [_hits, _total, reason])
	finished.emit(_hits, _total)
	queue_free()
