class_name GoalPole
extends Node2D
## The goal pole. Touching it ends the level: the higher the grab, the more points.
## The origin is the middle of the pole at its base.

const BANNER_SPEED := 120.0

var top_y: float = 0.0
var bottom_y: float = 0.0
var _banner_y: float = 0.0
var _lowering: bool = false


## base: the pole's foot (top of its stone base). height: pole length in pixels.
func setup(base: Vector2, height: float) -> void:
	position = base
	bottom_y = base.y
	top_y = base.y - height
	_banner_y = top_y + 4.0
	var area := Area2D.new()
	area.collision_layer = 0
	area.collision_mask = Layers.PLAYER
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, height)
	var shape := CollisionShape2D.new()
	shape.shape = rect
	shape.position = Vector2(0, -height * 0.5)
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player != null:
		player.start_goal(self)


func score_for_height(feet_y: float) -> int:
	var scores := Game.RULES.pole_scores
	var height := clampf((bottom_y - feet_y) / (bottom_y - top_y), 0.0, 1.0)
	var band := mini(int(height * scores.size()), scores.size() - 1)
	return scores[band]


func lower_banner() -> void:
	_lowering = true


func is_banner_down() -> bool:
	return _banner_y >= bottom_y - 14.0


func _process(delta: float) -> void:
	if _lowering and not is_banner_down():
		_banner_y = minf(_banner_y + BANNER_SPEED * delta, bottom_y - 14.0)
		queue_redraw()


func _draw() -> void:
	var height := bottom_y - top_y
	draw_rect(Rect2(-1, -height, 2, height), Color("e8eef2"))
	draw_rect(Rect2(0, -height, 1, height), Color("9fb0bb"))
	draw_circle(Vector2(0, -height - 2), 3.0, Color("f5c542"))
	var y := _banner_y - bottom_y
	var banner := PackedVector2Array([Vector2(-1, y), Vector2(-15, y + 5), Vector2(-1, y + 10)])
	draw_colored_polygon(banner, Color("1fa38a"))
	draw_circle(Vector2(-6, y + 5), 2.0, Color("fbe7c6"))
