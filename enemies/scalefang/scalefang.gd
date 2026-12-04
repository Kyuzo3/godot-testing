class_name Scalefang
extends Monster
## Scalefang: an upright lizard that bites up close and spits fireballs at mid range.
## Role: the stage-1 lizard with a melee bite and a ranged fireball (REFERENCE.md §5).

@onready var body: Node3D = $Model/Body
@onready var mouth: Marker3D = $Model/Body/Mouth
@onready var hitbox: Area3D = $Model/Hitbox
@onready var charge_glow: Node3D = $Model/Body/Mouth/ChargeGlow


func _tuning() -> ScalefangTuning:
	return tuning as ScalefangTuning


func _attacks() -> Array[MonsterAttack]:
	return [_tuning().bite, _tuning().fireball]


func _windup_start(a: MonsterAttack) -> void:
	var tween := create_tween()
	tween.tween_property(body, "rotation_degrees:x", _tuning().rear_angle, _scaled(a, a.windup))
	charge_glow.visible = a == _tuning().fireball


func _fire(a: MonsterAttack) -> void:
	charge_glow.visible = false
	var tween := create_tween()
	tween.tween_property(body, "rotation_degrees:x", -_tuning().rear_angle * 0.5, 0.08)
	tween.tween_property(body, "rotation_degrees:x", 0.0, _scaled(a, a.end_lag))
	if a == _tuning().bite:
		hit_area(hitbox, a)
	elif target != null:
		fire_projectile(a, mouth.global_position, target.center())
		Log.info("monster", "%s fireball at %s (%.1f m)" % [display_name, target.display_name, distance_to_target()])


func _attack_cancelled(_a: MonsterAttack) -> void:
	charge_glow.visible = false
	body.rotation_degrees.x = 0.0


## Online, snapshots also carry the fireball charge glow and the rear-up, which only the host animates.
func net_state() -> Array:
	return super() + [charge_glow.visible, body.rotation.x]


func net_apply(state: Array) -> void:
	super(state)
	if state.size() < 4:
		return
	charge_glow.visible = state[2]
	body.rotation.x = state[3]
