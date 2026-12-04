class_name Shellback
extends Monster
## Shellback: a slow armoured bug that walks up to the hero and headbutts it.
## Role: the stage-1 basic melee bug (REFERENCE.md §5).

@onready var body: Node3D = $Model/Body
@onready var hitbox: Area3D = $Model/Hitbox


func _tuning() -> ShellbackTuning:
	return tuning as ShellbackTuning


func _attacks() -> Array[MonsterAttack]:
	return [_tuning().headbutt]


func _windup_start(a: MonsterAttack) -> void:
	var tween := create_tween()
	tween.tween_property(body, "rotation_degrees:x", _tuning().rear_angle, _scaled(a, a.windup))


func _fire(a: MonsterAttack) -> void:
	velocity += facing() * _tuning().lunge_speed
	var tween := create_tween()
	tween.tween_property(body, "rotation_degrees:x", -_tuning().rear_angle * 0.6, 0.08)
	tween.tween_property(body, "rotation_degrees:x", 0.0, _scaled(a, a.end_lag))
	hit_area(hitbox, a)


func _attack_cancelled(_a: MonsterAttack) -> void:
	body.rotation_degrees.x = 0.0


## Online, snapshots also carry the rear-up and headbutt, which only the host animates.
func net_state() -> Array:
	return super() + [body.rotation.x]


func net_apply(state: Array) -> void:
	super(state)
	if state.size() >= 3:
		body.rotation.x = state[2]
