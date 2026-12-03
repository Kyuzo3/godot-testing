class_name Walker
extends CharacterBody2D
## A beetle that walks until it hits a wall, then turns around. Stomp it to squash it.
## Sleeps until it comes near the screen. The origin is at its feet.

const SIZE := Vector2(14, 12)
const TUNING: WalkerTuning = preload("res://enemies/walker_tuning.tres")

var _awake: bool = false
var _alive: bool = true
var _dir: float = -1.0
var _squash_left: float = 0.0
var _walk_cycle: float = 0.0
var _hitbox: Area2D
var _shape: CollisionShape2D


func _ready() -> void:
	add_to_group("walkers")
	collision_layer = Layers.ENEMIES
	collision_mask = Layers.WORLD | Layers.ENEMIES
	var body_rect := RectangleShape2D.new()
	body_rect.size = SIZE
	_shape = CollisionShape2D.new()
	_shape.shape = body_rect
	_shape.position = Vector2(0, -SIZE.y * 0.5)
	add_child(_shape)

	_hitbox = Area2D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = Layers.PLAYER
	var hit_rect := RectangleShape2D.new()
	hit_rect.size = SIZE + Vector2(2, 2)
	var hit_shape := CollisionShape2D.new()
	hit_shape.shape = hit_rect
	hit_shape.position = _shape.position
	_hitbox.add_child(hit_shape)
	add_child(_hitbox)


func is_alive() -> bool:
	return _alive


func squash(reason: String) -> void:
	if not _alive:
		return
	_alive = false
	_squash_left = TUNING.squash_time
	_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	Log.info("walker", "%s squashed at x %.0f: %s" % [name, global_position.x, reason])


func _physics_process(delta: float) -> void:
	if not _alive:
		_squash_left -= delta
		if _squash_left <= 0.0:
			queue_free()
		queue_redraw()
		return
	if not _awake:
		_try_wake()
		return
	velocity.x = _dir * TUNING.speed
	velocity.y += TUNING.gravity * delta
	move_and_slide()
	if is_on_wall():
		_dir = -_dir
	_walk_cycle += TUNING.speed * delta
	if global_position.y > 600.0:
		Log.info("walker", "%s fell out of the level at x %.0f" % [name, global_position.x])
		queue_free()
		return
	for body in _hitbox.get_overlapping_bodies():
		var player := body as Player
		if player != null:
			player.on_enemy_contact(self)
	queue_redraw()


func _try_wake() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var right_edge := camera.get_screen_center_position().x + get_viewport_rect().size.x * 0.5
	if global_position.x <= right_edge + TUNING.wake_margin:
		_awake = true
		Log.info("walker", "%s woke at x %.0f (screen right edge %.0f)" % [name, global_position.x, right_edge])


func _draw() -> void:
	var shell := Color("6b3fa0")
	var shine := Color("a77bd6")
	var dark := Color("2b1840")
	if not _alive:
		draw_rect(Rect2(-7, -4, 14, 4), shell)
		draw_rect(Rect2(-5, -4, 10, 1), shine)
		return
	var step := int(_walk_cycle / 4.0) % 2
	# Legs.
	draw_rect(Rect2(-6 + step, -2, 2, 2), dark)
	draw_rect(Rect2(-1 - step, -2, 2, 2), dark)
	draw_rect(Rect2(4 + step - 1, -2, 2, 2), dark)
	# Shell and head.
	draw_rect(Rect2(-7, -10, 14, 8), shell)
	draw_rect(Rect2(-5, -12, 10, 2), shell)
	draw_rect(Rect2(-4, -11, 4, 2), shine)
	draw_line(Vector2(0, -12), Vector2(0, -3), dark)
	var face := -1.0 if _dir < 0.0 else 1.0
	draw_rect(Rect2(face * 7.0 - 2.0, -7, 4, 4), dark)
	draw_rect(Rect2(face * 8.0 - 1.0, -6, 1, 1), Color("ffe066"))
