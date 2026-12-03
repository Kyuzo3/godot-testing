@tool
class_name GoalPole
extends Node2D
## The goal pole. Touching it ends the level: the higher the grab, the more points.
## The origin is the pole's foot. Set its length with `height`; the Grab area follows it.

const BANNER_SPEED := 120.0

## Pole length in pixels (a tile is 16).
@export_range(32, 320, 16) var height: float = 144.0:
	set(value):
		height = value
		_fit_grab_area()
		queue_redraw()

var top_y: float = 0.0
var bottom_y: float = 0.0
var _banner_drop: float = 0.0
var _lowering: bool = false


func _ready() -> void:
	_fit_grab_area()
	if Engine.is_editor_hint():
		return
	bottom_y = global_position.y
	top_y = bottom_y - height
	$Grab.body_entered.connect(_on_body_entered)


func _fit_grab_area() -> void:
	var shape := get_node_or_null("Grab/Shape") as CollisionShape2D
	if shape == null:
		return
	(shape.shape as RectangleShape2D).size = Vector2(4, height)
	shape.position = Vector2(0, -height * 0.5)


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player != null:
		player.start_goal(self)


func score_for_height(feet_y: float) -> int:
	var scores := Game.RULES.pole_scores
	var ratio := clampf((bottom_y - feet_y) / (bottom_y - top_y), 0.0, 1.0)
	var band := mini(int(ratio * scores.size()), scores.size() - 1)
	return scores[band]


func lower_banner() -> void:
	_lowering = true


func is_banner_down() -> bool:
	return _banner_drop >= height - 18.0


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _lowering and not is_banner_down():
		_banner_drop = minf(_banner_drop + BANNER_SPEED * delta, height - 18.0)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-1, -height, 2, height), Color("e8eef2"))
	draw_rect(Rect2(0, -height, 1, height), Color("9fb0bb"))
	draw_circle(Vector2(0, -height - 2), 3.0, Color("f5c542"))
	var y := -height + 4.0 + _banner_drop
	draw_colored_polygon(PackedVector2Array([Vector2(-1, y), Vector2(-15, y + 5), Vector2(-1, y + 10)]), Color("1fa38a"))
	draw_circle(Vector2(-6, y + 5), 2.0, Color("fbe7c6"))
