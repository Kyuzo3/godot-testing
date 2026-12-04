class_name Sprout
extends CharacterBody2D
## The power-up: rises out of a power block, then slides along and turns at walls.
## Touching it makes the hero big. The origin is its centre.

const RISE_TIME := 0.7
const SPEED := 50.0
const GRAVITY := 900.0

var _rise_left: float = RISE_TIME
var _dir: float = 1.0
var _start_y: float = 0.0

@onready var _shape: CollisionShape2D = $Shape
@onready var _pickup: Area2D = $Pickup


func _ready() -> void:
	z_index = -1
	_shape.disabled = true
	_pickup.body_entered.connect(_on_body_entered)
	_start_y = position.y


func _physics_process(delta: float) -> void:
	if _rise_left > 0.0:
		_rise_left -= delta
		position.y = _start_y - 16.0 * (1.0 - maxf(_rise_left, 0.0) / RISE_TIME)
		if _rise_left <= 0.0:
			_shape.disabled = false
			z_index = 0
			Log.info("sprout", "fully out at (%.0f, %.0f), sliding right" % [global_position.x, global_position.y])
	else:
		velocity.x = _dir * SPEED
		velocity.y += GRAVITY * delta
		move_and_slide()
		if is_on_wall():
			_dir = -_dir
		if global_position.y > 600.0:
			Log.info("sprout", "fell out of the level at x %.0f" % global_position.x)
			queue_free()
			return
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null or not player.is_playing():
		return
	Log.info("sprout", "collected by the hero at (%.0f, %.0f)" % [global_position.x, global_position.y])
	player.grow("sprout")
	Game.add_score(Game.RULES.power_up_score, "sprout")
	queue_free()


func _draw() -> void:
	draw_rect(Rect2(-1, -2, 2, 8), Color("2e7d32"))
	draw_colored_polygon(PackedVector2Array([Vector2(-1, 2), Vector2(-7, -1), Vector2(-3, 4)]), Color("66bb6a"))
	draw_colored_polygon(PackedVector2Array([Vector2(1, 2), Vector2(7, -1), Vector2(3, 4)]), Color("66bb6a"))
	draw_circle(Vector2(0, -3), 4.0, Color("ff7043"))
	draw_rect(Rect2(-2, -6, 2, 2), Color("ffccbc"))
