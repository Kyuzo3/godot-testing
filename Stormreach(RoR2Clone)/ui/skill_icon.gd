@tool
class_name SkillIcon
extends Control
## One skill slot on the HUD: the skill's color, a dark sweep and the seconds left while it recharges,
## the charges when it holds more than one, and its key below.

## Text under the icon: the key that uses it. The HUD fills it from Controls.
@export var key_text: String = "?":
	set(value):
		key_text = value
		queue_redraw()
## Font size of the key and the numbers.
@export_range(8, 48) var font_size: int = 16
## Shade drawn over the part still recharging.
@export var sweep_color: Color = Color(0, 0, 0, 0.65)
@export var frame_color: Color = Color(1, 1, 1, 0.85)
## Fill when no skill is bound.
@export var empty_color: Color = Color(0.25, 0.25, 0.3, 1)

var ability: Ability


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, Vector2(size.x, size.x))
	var font := get_theme_default_font()
	var bound := ability != null and ability.def != null and is_instance_valid(ability.user)
	draw_rect(box, ability.def.icon_color.darkened(0.15) if bound else empty_color)
	var center := box.get_center()
	if bound:
		var max_stock := ability.max_stock()
		if ability.stock < max_stock:
			var full := maxf(ability.cooldown_seconds(), 0.001)
			var left := clampf(ability.recharge_left / full, 0.0, 1.0)
			if ability.stock <= 0:
				_draw_sweep(box, left)
				if full >= 1.0:
					var secs := "%.0f" % ceilf(ability.recharge_left) if ability.recharge_left >= 1.0 else "%.1f" % ability.recharge_left
					_text(font, center + Vector2(0, font_size * 0.4), secs, font_size + 6, Color.WHITE)
			else:
				# Charges left but one is coming back: a thin bar along the bottom.
				draw_rect(Rect2(box.position.x, box.end.y - 5, box.size.x * (1.0 - left), 5), Color(1, 1, 1, 0.8))
		if max_stock > 1:
			_text(font, Vector2(box.end.x - 9, box.position.y + font_size), str(ability.stock), font_size, Color.WHITE)
	draw_rect(box, frame_color, false, 2.0)
	_text(font, Vector2(center.x, box.end.y + font_size + 4), key_text, font_size, Color(1, 1, 1, 0.9))


## Shades the remaining `fraction` of the square, clockwise from the top.
func _draw_sweep(box: Rect2, fraction: float) -> void:
	if fraction <= 0.0:
		return
	var points := PackedVector2Array([box.get_center()])
	var steps := 24
	var radius := box.size.x
	for i in steps + 1:
		var angle := -PI / 2.0 + TAU * (1.0 - fraction) + TAU * fraction * float(i) / steps
		var p := box.get_center() + Vector2(cos(angle), sin(angle)) * radius
		points.append(Vector2(clampf(p.x, box.position.x, box.end.x), clampf(p.y, box.position.y, box.end.y)))
	draw_colored_polygon(points, sweep_color)


func _text(font: Font, at: Vector2, text: String, size_px: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var pos := at - Vector2(width / 2.0, 0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 4, Color.BLACK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)
