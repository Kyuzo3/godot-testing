class_name ColossusShard
extends Node3D
## A floating shard raised by the Tor Colossus. It fires homing bolts at the colossus's target, one per
## the shard attack's shot_interval, until its shots or its lifetime run out, then crumbles.
## It cannot be hit. It crumbles at once when its colossus dies. Logs when it fires a bolt and crumbles.

## Degrees per second the shard spins, for looks.
@export_range(0.0, 720.0, 5.0) var spin_speed: float = 90.0

var _caster: Colossus
var _attack: MonsterAttack
var _life_left: float = 0.0
var _shots_left: int = 0
var _shot_timer: float = 0.0
var _turn_rate: float = 0.0
var _done: bool = false
## A copy of the host's shard (Net.show_copy): it floats, spins and crumbles like the original but never
## fires. The host's bolts reach this machine as Projectile copies, which hurt only this machine's hero.
var is_copy: bool = false

@onready var muzzle: Marker3D = $Muzzle


## On other machines: the shard of the colossus at `colossus_path`, crumbling after `lifetime` seconds.
func start_copy(colossus_path: NodePath, lifetime: float) -> void:
	_caster = Net.find(colossus_path) as Colossus
	_life_left = lifetime
	Log.info("monster", "showing %s's shard for %.0f s (copy: fires nothing)" % [_caster.display_name if _caster != null else "a colossus", lifetime])


func start(caster: Colossus, attack: MonsterAttack, lifetime: float, bolt_turn_rate: float) -> void:
	_caster = caster
	_attack = attack
	_life_left = lifetime
	_shots_left = attack.shots
	_shot_timer = attack.shot_interval
	_turn_rate = bolt_turn_rate


func _physics_process(delta: float) -> void:
	if _done or (_attack == null and not is_copy):
		return
	rotate_y(deg_to_rad(spin_speed) * delta)
	if not is_instance_valid(_caster) or not _caster.alive:
		crumble("its colossus is gone")
		return
	_life_left -= delta
	if _life_left <= 0.0:
		crumble("its time ran out (%d bolts unfired)" % _shots_left)
		return
	if is_copy:
		return
	_shot_timer -= delta
	if _shot_timer <= 0.0 and _shots_left > 0:
		_shot_timer = _attack.shot_interval
		_fire_bolt()


func _fire_bolt() -> void:
	var target := _caster.target
	if target == null:
		return
	var bolt := _caster.fire_projectile(_attack, muzzle.global_position, target.center(), target)
	if bolt == null:
		return
	bolt.homing_turn_rate = _turn_rate
	_shots_left -= 1
	Log.info("monster", "%s shard bolt at %s (%d left)" % [_caster.display_name, target.display_name, _shots_left])


func crumble(reason: String) -> void:
	if _done:
		return
	_done = true
	Log.info("monster", "colossus shard crumbles: %s" % reason)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.4)
	tween.tween_callback(queue_free)
