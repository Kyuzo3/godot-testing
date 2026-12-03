@tool
class_name Tiles
## Draws blocks and gems. Ground, stone and pillars are tiles in level/terrain.png.

const BRICK := Color("d7a15e")
const MORTAR := Color("8a5a2b")
const GOLD := Color("f5c542")
const GOLD_DARK := Color("b8860b")
const USED := Color("8a6d4b")


static func draw_brick(canvas: CanvasItem, r: Rect2) -> void:
	canvas.draw_rect(r, MORTAR)
	for row in 4:
		var y := r.position.y + row * 4
		var offset := 0.0 if row % 2 == 0 else 4.0
		for col in 3:
			var x := r.position.x + col * 8 - offset
			var brick := Rect2(Vector2(x + 1, y + 1), Vector2(7, 3)).intersection(r)
			if brick.has_area():
				canvas.draw_rect(brick, BRICK)


static func draw_gem_block(canvas: CanvasItem, r: Rect2, time: float) -> void:
	var glow := 0.85 + 0.15 * sin(time * 4.0)
	canvas.draw_rect(r, GOLD * Color(glow, glow, glow, 1.0))
	canvas.draw_rect(Rect2(r.position, Vector2(16, 1)), Color.WHITE)
	canvas.draw_rect(Rect2(r.position + Vector2(0, 15), Vector2(16, 1)), GOLD_DARK)
	canvas.draw_rect(Rect2(r.position + Vector2(15, 0), Vector2(1, 16)), GOLD_DARK)
	for corner in [Vector2(2, 2), Vector2(13, 2), Vector2(2, 13), Vector2(13, 13)]:
		canvas.draw_rect(Rect2(r.position + corner, Vector2(1, 1)), GOLD_DARK)
	# An exclamation mark.
	canvas.draw_rect(Rect2(r.position + Vector2(7, 3), Vector2(2, 7)), GOLD_DARK)
	canvas.draw_rect(Rect2(r.position + Vector2(7, 11), Vector2(2, 2)), GOLD_DARK)


static func draw_used_block(canvas: CanvasItem, r: Rect2) -> void:
	canvas.draw_rect(r, USED)
	canvas.draw_rect(Rect2(r.position, Vector2(16, 1)), USED.lightened(0.3))
	canvas.draw_rect(Rect2(r.position + Vector2(0, 15), Vector2(16, 1)), USED.darkened(0.4))
	for corner in [Vector2(2, 2), Vector2(13, 2), Vector2(2, 13), Vector2(13, 13)]:
		canvas.draw_rect(Rect2(r.position + corner, Vector2(1, 1)), USED.darkened(0.5))


static func draw_gem(canvas: CanvasItem, center: Vector2) -> void:
	var points := PackedVector2Array([center + Vector2(0, -6), center + Vector2(5, 0), center + Vector2(0, 6), center + Vector2(-5, 0)])
	canvas.draw_colored_polygon(points, Color("3fd0e0"))
	canvas.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -6), center + Vector2(5, 0), center]), Color("a8f2fa"))
	canvas.draw_rect(Rect2(center + Vector2(-2, -3), Vector2(1, 2)), Color.WHITE)
