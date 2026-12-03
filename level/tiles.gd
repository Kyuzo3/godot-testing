class_name Tiles
## Draws the 16x16 tiles. Every tile in the game is drawn here so the look lives in one file.

const GRASS := Color("4caf50")
const GRASS_LIGHT := Color("8bd96b")
const DIRT := Color("9a6a3c")
const DIRT_DARK := Color("6e4626")
const STONE := Color("8d8f99")
const STONE_LIGHT := Color("b9bcc6")
const STONE_DARK := Color("5b5d66")
const MOSS := Color("5d9e4a")
const BRICK := Color("d7a15e")
const MORTAR := Color("8a5a2b")
const GOLD := Color("f5c542")
const GOLD_DARK := Color("b8860b")
const USED := Color("8a6d4b")


static func draw_ground(canvas: CanvasItem, r: Rect2, top: bool, seed: int) -> void:
	canvas.draw_rect(r, DIRT)
	for i in 3:
		var px := (seed * 7 + i * 5) % 13 + 1
		var py := (seed * 11 + i * 3) % 10 + (5 if top else 2)
		canvas.draw_rect(Rect2(r.position + Vector2(px, py), Vector2(2, 2)), DIRT_DARK)
	if top:
		canvas.draw_rect(Rect2(r.position, Vector2(16, 5)), GRASS)
		canvas.draw_rect(Rect2(r.position, Vector2(16, 1)), GRASS_LIGHT)
		canvas.draw_rect(Rect2(r.position + Vector2((seed * 3) % 12 + 2, 5), Vector2(2, 2)), GRASS)


static func draw_stone(canvas: CanvasItem, r: Rect2) -> void:
	canvas.draw_rect(r, STONE)
	canvas.draw_rect(Rect2(r.position, Vector2(16, 2)), STONE_LIGHT)
	canvas.draw_rect(Rect2(r.position, Vector2(2, 16)), STONE_LIGHT)
	canvas.draw_rect(Rect2(r.position + Vector2(0, 14), Vector2(16, 2)), STONE_DARK)
	canvas.draw_rect(Rect2(r.position + Vector2(14, 0), Vector2(2, 16)), STONE_DARK)


static func draw_pillar(canvas: CanvasItem, r: Rect2, top: bool) -> void:
	canvas.draw_rect(r, STONE)
	canvas.draw_rect(Rect2(r.position + Vector2(3, 0), Vector2(2, 16)), STONE_LIGHT)
	canvas.draw_rect(Rect2(r.position + Vector2(11, 0), Vector2(2, 16)), STONE_DARK)
	if top:
		canvas.draw_rect(Rect2(r.position + Vector2(-1, 0), Vector2(18, 5)), MOSS)
		canvas.draw_rect(Rect2(r.position + Vector2(-1, 0), Vector2(18, 1)), GRASS_LIGHT)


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
