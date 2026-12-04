class_name Projectile
extends Node3D
## A flying hit: arrows, fireballs, spit. Moves each physics frame and checks the path it swept,
## so fast shots never pass through thin targets. Hits the first world surface or enemy actor.
## Its look comes from the scene it is part of; its numbers come from the shooter.

signal hit(target: Actor, point: Vector3)

## Meters per second.
@export_range(1, 500) var speed: float = 80.0
## Seconds before it disappears without hitting.
@export_range(0.1, 20.0, 0.1) var lifetime: float = 3.0
## Degrees per second it can turn toward its target. 0 flies straight.
@export_range(0, 3600) var homing_turn_rate: float = 0.0
## Meters per second squared pulling it down. 0 flies straight.
@export_range(0, 100) var gravity: float = 0.0
## Flies through terrain and only stops on enemies (seeking arrows).
@export var passes_through_world: bool = false

var info: DamageInfo
var target: Actor
var direction: Vector3 = Vector3.FORWARD
var _age: float = 0.0
var _mask: int = Layers.WORLD
## A copy of another machine's shot, for show. It deals damage only to this machine's own hero.
var is_copy: bool = false


## Sets it flying. `shooter_team` decides what it can hit.
func launch(from: Vector3, toward: Vector3, damage: DamageInfo, homing_target: Actor = null) -> void:
	global_position = from
	direction = (toward - from).normalized()
	info = damage
	target = homing_target
	add_to_group(&"projectiles")
	var shooter_team := damage.attacker.team if damage.attacker != null else Actor.Team.MONSTER
	_mask = Layers.MONSTER if shooter_team == Actor.Team.HERO else Layers.HERO
	if not passes_through_world:
		_mask |= Layers.WORLD
	_face()
	if not is_copy and Net.online() and damage.attacker != null and damage.attacker.is_multiplayer_authority():
		Net.echo_projectile(self, from, toward, damage, homing_target)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		queue_free()
		return
	if homing_turn_rate > 0.0 and is_instance_valid(target) and target.alive:
		var wanted := (target.center() - global_position).normalized()
		var angle := direction.angle_to(wanted)
		var step := deg_to_rad(homing_turn_rate) * delta
		if angle > 0.0001:
			direction = direction.slerp(wanted, minf(step / angle, 1.0)).normalized()
	var velocity := direction * speed + Vector3.DOWN * gravity * _age
	var next := global_position + velocity * delta
	var exclude: Array[RID] = []
	if info != null and is_instance_valid(info.attacker):
		exclude.append(info.attacker.get_rid())
	if Net.online() and _mask & Layers.HERO:
		# A hit on a hero is decided by that hero's machine, with its own copy of this shot.
		for h in Run.heroes:
			if is_instance_valid(h) and not h.is_multiplayer_authority():
				exclude.append(h.get_rid())
	var query := PhysicsRayQueryParameters3D.create(global_position, next, _mask, exclude)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		global_position = next
		_face()
		return
	var victim := result.collider as Actor
	info.position = result.position
	if victim != null and (not is_copy or victim.team == Actor.Team.HERO):
		Combat.deal(info, victim)
	hit.emit(victim, result.position)
	queue_free()


func _face() -> void:
	if direction.length_squared() > 0.0:
		look_at(global_position + direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT)
