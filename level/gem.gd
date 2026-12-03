class_name Gem
extends Area2D
## A floating gem. Touch it to collect it.

var _base_y: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = Layers.PLAYER
	var circle := CircleShape2D.new()
	circle.radius = 6.0
	var shape := CollisionShape2D.new()
	shape.shape = circle
	add_child(shape)
	_base_y = position.y
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if body is Player and (body as Player).is_playing():
		Log.info("gem", "floating gem at (%.0f, %.0f) collected" % [global_position.x, global_position.y])
		Game.add_gem()
		queue_free()


func _process(_delta: float) -> void:
	position.y = _base_y + sin(Time.get_ticks_msec() / 300.0 + position.x) * 1.5
	queue_redraw()


func _draw() -> void:
	Tiles.draw_gem(self, Vector2.ZERO)
