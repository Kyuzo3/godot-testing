extends Control
## Names and health bars over the other players' heroes. Draws nothing in single player.

## Meters above the hero's aim point where the plate sits.
@export_range(0.0, 3.0, 0.05) var height: float = 1.2
## Plates farther than this are hidden, in meters.
@export_range(10.0, 500.0, 5.0) var max_distance: float = 150.0
@export var bar_size: Vector2 = Vector2(90, 7)
@export var bar_color: Color = Color(0.45, 0.95, 0.4)
@export var bar_back_color: Color = Color(0, 0, 0, 0.6)
@export var dead_color: Color = Color(0.6, 0.6, 0.6)
@export_range(8, 48) var font_size: int = 16


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if not Net.online():
		return
	var me := Run.hero as Hero
	if me == null or not is_instance_valid(me):
		return
	var cam := me.camera
	var font := get_theme_default_font()
	for h in Run.heroes:
		if h == me or not is_instance_valid(h):
			continue
		var point := h.center() + Vector3.UP * height
		if cam.is_position_behind(point) or cam.global_position.distance_to(point) > max_distance:
			continue
		var at := cam.unproject_position(point)
		var label := Net.players.get(h.get_multiplayer_authority(), {}).get("name", h.display_name) as String
		if not h.alive:
			label += " (down)"
		var text_size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
		draw_string_outline(font, at + Vector2(-text_size.x / 2.0, -bar_size.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color.BLACK)
		draw_string(font, at + Vector2(-text_size.x / 2.0, -bar_size.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE if h.alive else dead_color)
		var rect := Rect2(at - Vector2(bar_size.x / 2.0, bar_size.y), bar_size)
		draw_rect(rect, bar_back_color)
		var share := clampf(h.health / maxf(h.max_health(), 1.0), 0.0, 1.0)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * share, rect.size.y)), bar_color if h.alive else dead_color)
