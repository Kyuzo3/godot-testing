@tool
class_name ItemIcon
extends Control
## One item on the HUD strip or the run-end screen: a square in the item's color, framed in its
## rarity color, with its letter and the stack count.

var def: ItemDef
var count: int = 1
var frame_color: Color = Color.WHITE


func setup(item: ItemDef, item_count: int, rarity_color: Color, side: float) -> void:
	def = item
	count = item_count
	frame_color = rarity_color
	custom_minimum_size = Vector2(side, side)
	tooltip_text = "%s\n%s" % [item.display_name, item.description]
	queue_redraw()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var font := get_theme_default_font()
	draw_rect(box, Color(0.08, 0.08, 0.1, 0.85))
	if def == null:
		return
	draw_rect(box.grow(-5), def.icon_color.darkened(0.2))
	draw_rect(box, frame_color, false, 3.0)
	var letter_size := int(size.y * 0.5)
	var lw := font.get_string_size(def.icon_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size).x
	var at := Vector2((size.x - lw) / 2.0, size.y * 0.66)
	draw_string_outline(font, at, def.icon_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, 4, Color.BLACK)
	draw_string(font, at, def.icon_letter, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size, Color.WHITE)
	if count > 1:
		var text := "x%d" % count
		var small := int(size.y * 0.32)
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var pos := Vector2(size.x - tw - 3, size.y - 4)
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, small, 4, Color.BLACK)
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color.WHITE)
