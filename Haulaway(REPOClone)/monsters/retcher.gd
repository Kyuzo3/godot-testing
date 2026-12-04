extends Monster
## Retcher: a floating nuisance after the reference's Spewer (REFERENCE §6.5). 65 HP, low lethality.
## It wobbles as it floats, latches onto the player's face when it reaches them and retches on them
## now and then (damage, and whatever they hold drops). A hit with any valuable stuns it off.
## It loses track fast. Numbers: RetcherTuning (monsters/retcher.tres).

@onready var visual: Node3D = $Visual
@onready var body_shape: CollisionShape3D = $BodyShape

var _latched_to: Player = null
var _retch_timer: float = 0.0
var _relatch_at: float = 0.0
var _clock: float = 0.0
var _visual_y: float = 0.0


func _ready() -> void:
	super._ready()
	_visual_y = visual.position.y


func _rt() -> RetcherTuning:
	return tuning as RetcherTuning


func _physics_process(delta: float) -> void:
	_clock += delta
	var t := _rt()
	if t != null and state != State.DEAD:
		visual.position.y = _visual_y + sin(_clock * TAU / t.wobble_period) * t.bob_height
	super._physics_process(delta)


func _move(delta: float) -> void:
	var t := _rt()
	if t != null and _want.length() > 0.1:
		var side := Vector3(-_want.z, 0.0, _want.x).normalized()
		_want += side * sin(_clock * TAU / t.wobble_period) * t.wobble_speed
	super._move(delta)


func _attack_ready(p: Player) -> bool:
	return Grabbable.now() >= _relatch_at and super._attack_ready(p)


func _start_attack() -> void:
	var t := _rt()
	_latched_to = player()
	if _latched_to == null or t == null:
		return
	_timer = t.latch_seconds
	_retch_timer = randf_range(t.retch_interval.x, t.retch_interval.y)
	add_collision_exception_with(_latched_to)
	Log.info("monster", "%s latches onto the player's face for up to %.0f s" % [name, t.latch_seconds])


func _attack_process(delta: float) -> bool:
	var t := _rt()
	var p := player()
	if p == null or t == null or p != _latched_to:
		return true
	# Hang in front of the player's eyes, facing them.
	var look := -p.camera.global_basis.z
	look.y = 0.0
	look = look.normalized() if look.length() > 0.01 else Vector3.FORWARD
	global_position = p.eye_position() + look * t.latch_offset - Vector3.UP * body_shape.position.y
	rotation.y = atan2(look.x, look.z)
	_retch_timer -= delta
	if _retch_timer <= 0.0:
		_retch_timer = randf_range(t.retch_interval.x, t.retch_interval.y)
		_retch(p)
	_timer -= delta
	return _timer <= 0.0


func _retch(p: Player) -> void:
	Log.info("monster", "%s retches on the player for %.0f" % [name, tuning.attack_damage])
	if p.beam.held != null:
		Log.info("monster", "%s knocks %s out of the player's beam" % [name, p.beam.held.display_name])
		p.release()
	Health.of(p).hurt(tuning.attack_damage, self, "%s %s" % [tuning.display_name, tuning.attack_name])


func _end_attack() -> void:
	var t := _rt()
	if _latched_to != null and is_instance_valid(_latched_to):
		# Back off clear of the player before it can collide with them again.
		var away := global_position - _latched_to.global_position
		away.y = 0.0
		away = away.normalized() if away.length() > 0.01 else global_basis.z
		var clear := (body_shape.shape as SphereShape3D).radius + t.latch_clearance if t != null else 1.0
		global_position = _latched_to.global_position + away * clear
		remove_collision_exception_with(_latched_to)
		Log.info("monster", "%s lets go of the player's face" % name)
	_latched_to = null
	if t != null:
		_relatch_at = Grabbable.now() + t.relatch_cooldown
	# Back down to the height it floats at.
	global_position.y = _home.y
