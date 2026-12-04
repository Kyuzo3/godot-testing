@tool
class_name Player
extends CharacterBody2D
## The hero: runs, jumps, bumps blocks, stomps enemies, grows, dies and plays the goal sequence.
## The origin is at the hero's feet. The small body is the Shape node in player.tscn;
## the big body is as tall as the tuning's big_height.

signal died
signal reached_fort

enum State { PLAY, DEAD, POLE_SLIDE, POLE_HOP, WALK_TO_FORT, DONE }

const DEATH_FREEZE := 0.4
const DEATH_DURATION := 2.6
const POLE_HOP_TIME := 0.35

@export var tuning: PlayerTuning

var state: State = State.PLAY
var is_big: bool = false
## World x the hero cannot walk left of (the camera's left edge).
var left_limit: float = -INF
var right_limit: float = INF
## Falling below this y kills the hero.
var death_y: float = INF
## World x of the fort door; the goal walk ends there.
var fort_door_x: float = 0.0

var _facing: int = 1
var _coyote: float = 0.0
var _jump_buffer: float = 0.0
var _jump_held: bool = false
var _invulnerable: float = 0.0
var _walk_cycle: float = 0.0
var _state_time: float = 0.0
var _death_signalled: bool = false
var _pole: GoalPole
var _small_size: Vector2
var _big_size: Vector2

@onready var _shape: CollisionShape2D = $Shape
@onready var _rect: RectangleShape2D = $Shape.shape


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_small_size = _rect.size
	_big_size = Vector2(_small_size.x, tuning.big_height)
	_set_size(_small_size)
	Log.info("player", "spawned at (%.0f, %.0f), small body %s, big body %s" % [global_position.x, global_position.y, _small_size, _big_size])


func is_playing() -> bool:
	return state == State.PLAY


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_state_time += delta
	_invulnerable = maxf(_invulnerable - delta, 0.0)
	match state:
		State.PLAY:
			_play(delta)
		State.DEAD:
			_dead(delta)
		State.POLE_SLIDE:
			_pole_slide(delta)
		State.POLE_HOP:
			if _state_time >= POLE_HOP_TIME:
				_enter(State.WALK_TO_FORT)
				_facing = 1
		State.WALK_TO_FORT:
			_walk_to_fort(delta)
	queue_redraw()


func _play(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var running := Input.is_action_pressed("run")
	var max_speed := tuning.run_speed if running else tuning.walk_speed
	var on_floor := is_on_floor()

	_coyote = tuning.coyote_time if on_floor else _coyote - delta
	_jump_buffer = tuning.jump_buffer if Input.is_action_just_pressed("jump") else _jump_buffer - delta

	if dir != 0.0:
		var accel := tuning.ground_accel if on_floor else tuning.air_accel
		if on_floor and velocity.x != 0.0 and signf(velocity.x) != signf(dir):
			accel = tuning.skid_decel
		velocity.x = move_toward(velocity.x, dir * max_speed, accel * delta)
		if on_floor:
			_facing = 1 if dir > 0.0 else -1
	elif on_floor:
		velocity.x = move_toward(velocity.x, 0.0, tuning.ground_decel * delta)

	if _jump_buffer > 0.0 and _coyote > 0.0:
		_jump()
	if _jump_held and (not Input.is_action_pressed("jump") or velocity.y >= 0.0):
		_jump_held = false
	var gravity := tuning.jump_hold_gravity if _jump_held else tuning.gravity
	velocity.y = minf(velocity.y + gravity * delta, tuning.max_fall_speed)

	move_and_slide()
	_check_head_bump()
	_keep_inside_bounds()
	if on_floor:
		_walk_cycle += absf(velocity.x) * delta
	if global_position.y > death_y:
		die("fell into a pit at x %.0f" % global_position.x)


func _jump() -> void:
	var speed_ratio := clampf(absf(velocity.x) / tuning.run_speed, 0.0, 1.0)
	velocity.y = -(tuning.jump_velocity + tuning.run_jump_bonus * speed_ratio)
	_jump_held = true
	_jump_buffer = 0.0
	_coyote = 0.0
	Log.info("player", "jump: run speed %.0f, launch %.0f" % [velocity.x, velocity.y])


func _check_head_bump() -> void:
	if not is_on_ceiling():
		return
	var best: Block = null
	var best_distance := INF
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		if hit.get_normal().y < 0.7:
			continue
		var block := hit.get_collider() as Block
		if block == null:
			continue
		var distance := absf(block.global_position.x - global_position.x)
		if distance < best_distance:
			best_distance = distance
			best = block
	_jump_held = false
	velocity.y = maxf(velocity.y, 0.0)
	if best != null:
		best.bump(self)
	else:
		Log.info("player", "head hit solid ground at x %.0f" % global_position.x)


func _keep_inside_bounds() -> void:
	var half := _small_size.x * 0.5
	if global_position.x < left_limit + half:
		global_position.x = left_limit + half
		velocity.x = maxf(velocity.x, 0.0)
	elif global_position.x > right_limit - half:
		global_position.x = right_limit - half
		velocity.x = minf(velocity.x, 0.0)


## Called by an enemy every frame the two overlap. Decides stomp or hurt.
func on_enemy_contact(enemy: Walker) -> void:
	if state != State.PLAY or not enemy.is_alive():
		return
	var enemy_top := enemy.hitbox_top()
	# A fast fall moves several pixels a frame, so judge by where the feet were last frame.
	var last_feet := global_position.y - velocity.y * get_physics_process_delta_time()
	if velocity.y > 0.0 and last_feet <= enemy_top + tuning.stomp_tolerance:
		var held := Input.is_action_pressed("jump")
		var fall_speed := velocity.y
		enemy.squash("stomped by the hero")
		velocity.y = -(tuning.stomp_bounce_held if held else tuning.stomp_bounce)
		_jump_held = held
		Log.info("player", "stomped %s: feet last frame %.0f, its top %.0f, fall %.0f, bounce %.0f" % [enemy.name, last_feet, enemy_top, fall_speed, velocity.y])
		Game.add_score(Game.RULES.stomp_score, "stomp")
	elif _invulnerable > 0.0:
		return
	else:
		hurt("touched %s from the side (feet last frame %.0f, its top %.0f, vertical speed %.0f)" % [enemy.name, last_feet, enemy_top, velocity.y])


func hurt(reason: String) -> void:
	if is_big:
		is_big = false
		_set_size(_small_size)
		_invulnerable = tuning.invulnerable_time
		Log.info("player", "hurt, shrinking to small: %s" % reason)
	else:
		die(reason)


func grow(source: String) -> void:
	if is_big:
		Log.info("player", "%s collected while already big: score only" % source)
		return
	is_big = true
	_set_size(_big_size)
	Log.info("player", "grew big from %s" % source)


func die(reason: String) -> void:
	if state == State.DEAD:
		return
	Log.info("player", "died: %s" % reason)
	Game.stop_timer("hero died")
	is_big = false
	velocity = Vector2.ZERO
	_shape.set_deferred("disabled", true)
	_enter(State.DEAD)


func _dead(delta: float) -> void:
	if _state_time < DEATH_FREEZE:
		return
	if velocity == Vector2.ZERO:
		velocity.y = -tuning.death_pop
	velocity.y += tuning.gravity * 0.6 * delta
	global_position += velocity * delta
	if _state_time >= DEATH_DURATION and not _death_signalled:
		_death_signalled = true
		died.emit()


## Called by the goal pole when the hero touches it.
func start_goal(pole: GoalPole) -> void:
	if state != State.PLAY:
		return
	_pole = pole
	var points := pole.score_for_height(global_position.y)
	Log.info("player", "grabbed the goal pole at feet y %.0f (pole %.0f to %.0f): %d points" % [global_position.y, pole.top_y, pole.bottom_y, points])
	Game.stop_timer("goal reached")
	Game.add_score(points, "goal pole height")
	velocity = Vector2.ZERO
	global_position.x = pole.global_position.x - 5.0
	_facing = 1
	pole.lower_banner()
	_enter(State.POLE_SLIDE)


func _pole_slide(delta: float) -> void:
	global_position.y = move_toward(global_position.y, _pole.bottom_y, tuning.pole_slide_speed * delta)
	if global_position.y >= _pole.bottom_y and _pole.is_banner_down():
		global_position.x = _pole.global_position.x + 8.0
		_facing = -1
		Log.info("player", "slid to the pole base, hopping off")
		_enter(State.POLE_HOP)


func _walk_to_fort(delta: float) -> void:
	velocity.x = tuning.fort_walk_speed
	velocity.y = minf(velocity.y + tuning.gravity * delta, tuning.max_fall_speed)
	move_and_slide()
	_walk_cycle += absf(velocity.x) * delta
	if global_position.x >= fort_door_x:
		visible = false
		Log.info("player", "entered the fort at x %.0f" % global_position.x)
		_enter(State.DONE)
		reached_fort.emit()


func _enter(next: State) -> void:
	state = next
	_state_time = 0.0


func _set_size(size: Vector2) -> void:
	_rect.size = size
	_shape.position = Vector2(0.0, -size.y * 0.5)


func _draw() -> void:
	if state == State.DONE:
		return
	if _invulnerable > 0.0 and int(_invulnerable * 12.0) % 2 == 0:
		return
	var height_scale := _big_size.y / _small_size.y if is_big else 1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_facing, height_scale))
	_draw_hero()
	draw_set_transform(Vector2.ZERO)


## Pip, a small orange fox. Drawn in a 14x15 box above the feet, facing right.
func _draw_hero() -> void:
	var orange := Color("f08a3c")
	var dark := Color("8a3b1c")
	var cream := Color("fbe7c6")
	var on_ground := state == State.PLAY and is_on_floor()
	var stride := int(_walk_cycle / 6.0) % 2 if on_ground and absf(velocity.x) > 5.0 else 0
	var airborne := state == State.PLAY and not on_ground
	# Tail.
	draw_rect(Rect2(-8, -9, 3, 4), orange)
	draw_rect(Rect2(-9, -10, 2, 2), cream)
	# Legs.
	if airborne:
		draw_rect(Rect2(-4, -3, 3, 3), dark)
		draw_rect(Rect2(2, -4, 3, 3), dark)
	else:
		draw_rect(Rect2(-4 + stride, -3, 3, 3), dark)
		draw_rect(Rect2(1 - stride, -3, 3, 3), dark)
	# Body and head.
	draw_rect(Rect2(-5, -11, 10, 8), orange)
	draw_rect(Rect2(-2, -8, 5, 5), cream)
	draw_rect(Rect2(-4, -14, 9, 4), orange)
	# Ears.
	draw_rect(Rect2(-4, -16, 2, 2), dark)
	draw_rect(Rect2(2, -16, 2, 2), dark)
	# Snout, nose and eye.
	draw_rect(Rect2(4, -12, 3, 2), cream)
	draw_rect(Rect2(6, -12, 1, 1), Color.BLACK)
	if state == State.DEAD:
		draw_line(Vector2(1, -14), Vector2(3, -12), Color.BLACK)
		draw_line(Vector2(3, -14), Vector2(1, -12), Color.BLACK)
	else:
		draw_rect(Rect2(2, -13, 1, 2), Color.BLACK)
