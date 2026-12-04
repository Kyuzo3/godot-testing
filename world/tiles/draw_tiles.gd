## Paints the world's tiles and small object pictures with the Image API and saves them as PNGs:
##   world/tiles/outdoor.png, world/tiles/indoor.png (one 16x16 tile per name in WorldTiles, in order)
##   world/objects/art/*.png (sign, capsule, item ball, "!" balloon)
## Run headless (as a scenario node so it runs inside the game):
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://world/tiles/draw_tiles.gd
## Then run world/maps/build_world.gd, which imports these PNGs into the tile set.
extends Node

const T := 16

# Palette: bright handheld colors with soft shading.
const GRASS := Color("7cc85c")
const GRASS_LIGHT := Color("9cdc78")
const GRASS_DARK := Color("5aa848")
const PATH := Color("e8d49c")
const PATH_LIGHT := Color("f4e4b8")
const PATH_DARK := Color("cdb57a")
const WATER := Color("4c8ce0")
const WATER_LIGHT := Color("78b4f0")
const WATER_SHINE := Color("c8e4ff")
const WATER_DEEP := Color("3c70c0")
const TALL := Color("2f9a48")
const TALL_LIGHT := Color("5cc064")
const TALL_TIP := Color("8ad878")
const TALL_DARK := Color("1f6e34")
const LEAF_DARK := Color("2c7a3c")
const LEAF := Color("3c9c4c")
const LEAF_LIGHT := Color("5cc064")
const LEAF_SHINE := Color("90dc80")
const TRUNK := Color("8a5a30")
const TRUNK_DARK := Color("5e3a1c")
const OUTLINE := Color("24402c")
const DARK_LINE := Color("383040")
const CLIFF := Color("b08850")
const CLIFF_DARK := Color("886030")
const CLIFF_LIGHT := Color("d4b478")
const WHITE := Color("f8f8f0")
const WOOD := Color("c88850")
const WOOD_DARK := Color("98603a")
const WOOD_LIGHT := Color("e0a868")
const HOUSE_COLORS := {
	"red": {"roof": Color("d85848"), "roof_dark": Color("a83830"), "roof_light": Color("f08070"),
		"wall": Color("f4ead0"), "wall_dark": Color("d4c49c"), "base": Color("a08868")},
	"blue": {"roof": Color("4c7cd4"), "roof_dark": Color("30509c"), "roof_light": Color("80a8ec"),
		"wall": Color("f0e8d8"), "wall_dark": Color("d0c4a8"), "base": Color("988870")},
	"lab": {"roof": Color("5a9c94"), "roof_dark": Color("3a706c"), "roof_light": Color("88c8bc"),
		"wall": Color("e8eef4"), "wall_dark": Color("b8c4d4"), "base": Color("8890a0")},
}

var _img: Image


func _ready() -> void:
	_paint_sheet(WorldTiles.OUTDOOR, WorldTiles.OUTDOOR_PNG)
	_paint_sheet(WorldTiles.INDOOR, WorldTiles.INDOOR_PNG)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/objects/art"))
	_save_single("res://world/objects/art/sign.png", _sign)
	_save_single("res://world/objects/art/capsule.png", _capsule)
	_save_single("res://world/objects/art/item_ball.png", _item_ball)
	_save_single("res://world/objects/art/alert.png", _alert)
	print("draw_tiles: done")
	get_tree().quit()


func _paint_sheet(names: Array[String], path: String) -> void:
	var sheet := Image.create(WorldTiles.COLUMNS * T, WorldTiles.rows_of(names) * T, false, Image.FORMAT_RGBA8)
	var trees := _tree_image()
	for i in names.size():
		var tile_name := names[i]
		_img = Image.create(T, T, false, Image.FORMAT_RGBA8)
		if tile_name.begins_with("tree_"):
			var part := {"tree_tl": Vector2i(0, 0), "tree_tr": Vector2i(1, 0), "tree_bl": Vector2i(0, 1), "tree_br": Vector2i(1, 1)}
			_img.blit_rect(trees, Rect2i(part[tile_name] * T, Vector2i(T, T)), Vector2i.ZERO)
		else:
			_paint(tile_name)
		sheet.blit_rect(_img, Rect2i(0, 0, T, T), Vector2i(i % WorldTiles.COLUMNS, i / WorldTiles.COLUMNS) * T)
	var err := sheet.save_png(path)
	print("draw_tiles: saved %s (%d tiles, err %d)" % [path, names.size(), err])


func _save_single(path: String, painter: Callable) -> void:
	_img = Image.create(T, T, false, Image.FORMAT_RGBA8)
	painter.call()
	var err := _img.save_png(path)
	print("draw_tiles: saved %s (err %d)" % [path, err])


# --- helpers -----------------------------------------------------------------

func _hash(x: int, y: int, s: int) -> float:
	var n := (x * 374761393 + y * 668265263 + s * 982451653) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


func _px(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < _img.get_width() and y < _img.get_height():
		_img.set_pixel(x, y, c)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(xx, yy, c)


func _hline(x: int, y: int, w: int, c: Color) -> void:
	_rect(x, y, w, 1, c)


func _vline(x: int, y: int, h: int, c: Color) -> void:
	_rect(x, y, 1, h, c)


## A 1-pixel outline around everything opaque on `img`.
static func outline(img: Image, c: Color) -> void:
	var copy := img.duplicate() as Image
	for y in img.get_height():
		for x in img.get_width():
			if copy.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < img.get_width() and n.y < img.get_height() and copy.get_pixel(n.x, n.y).a > 0.0:
					img.set_pixel(x, y, c)
					break


# --- tiles -------------------------------------------------------------------

func _paint(tile_name: String) -> void:
	for style: String in WorldTiles.HOUSE_STYLES:
		if tile_name.begins_with(style + "_") and WorldTiles.HOUSE_PARTS.has(tile_name.trim_prefix(style + "_")):
			_house(HOUSE_COLORS[style], tile_name.trim_prefix(style + "_"), style == "lab")
			return
	if tile_name.begins_with("water"):
		_water(tile_name.trim_prefix("water").trim_prefix("_"))
		return
	match tile_name:
		"grass": _grass(0)
		"grass_b": _grass(1)
		"grass_c": _grass(2)
		"path": _path()
		"tall_grass": _tall_grass()
		"flowers_red": _flowers(Color("f05858"), Color("ffa0a0"))
		"flowers_yellow": _flowers(Color("f8d040"), Color("fff0a0"))
		"bush": _bush()
		"rock": _rock()
		"ledge": _ledge(false, false)
		"ledge_l": _ledge(true, false)
		"ledge_r": _ledge(false, true)
		"fence": _fence(false, false)
		"fence_l": _fence(true, false)
		"fence_r": _fence(false, true)
		"barrier": _barrier()
		"mailbox": _mailbox()
		"void": _rect(0, 0, T, T, Color("101018"))
		"wall_top": _wall_top(Color("6a4a3a"), Color("8a6a50"))
		"wall": _wall(Color("f0dcb4"), Color("e2c898"), Color("a07858"), false)
		"wall_window": _wall(Color("f0dcb4"), Color("e2c898"), Color("a07858"), true)
		"lab_wall_top": _wall_top(Color("506078"), Color("7080a0"))
		"lab_inner_wall": _wall(Color("e0e8f0"), Color("cad4e2"), Color("7888a0"), false)
		"lab_inner_window": _wall(Color("e0e8f0"), Color("cad4e2"), Color("7888a0"), true)
		"wood_floor": _wood_floor()
		"lab_floor": _lab_floor()
		"rug": _rug()
		"mat": _mat()
		"stairs_down": _stairs(true)
		"stairs_up": _stairs(false)
		"bed_top": _bed(true)
		"bed_bottom": _bed(false)
		"desk_pc": _desk_pc(WOOD, WOOD_DARK)
		"lab_pc": _desk_pc(Color("d8dce8"), Color("9098b0"))
		"tv": _tv()
		"plant": _plant()
		"table_l": _table(WOOD, WOOD_DARK, WOOD_LIGHT, true, false)
		"table_m": _table(WOOD, WOOD_DARK, WOOD_LIGHT, false, false)
		"table_r": _table(WOOD, WOOD_DARK, WOOD_LIGHT, false, true)
		"table": _table(WOOD, WOOD_DARK, WOOD_LIGHT, true, true)
		"lab_table_l": _table(Color("e8ecf4"), Color("a0a8bc"), WHITE, true, false)
		"lab_table_m": _table(Color("e8ecf4"), Color("a0a8bc"), WHITE, false, false)
		"lab_table_r": _table(Color("e8ecf4"), Color("a0a8bc"), WHITE, false, true)
		"chair": _chair()
		"shelf_top": _shelf(true)
		"shelf_bottom": _shelf(false)
		"counter": _counter()
		"stove": _stove()
		"sink": _sink()
		"fridge_top": _fridge(true)
		"fridge_bottom": _fridge(false)
		"machine": _machine()
		"heal_machine": _heal_machine()
		_:
			push_error("[draw_tiles] no painter for %s" % tile_name)
			_rect(0, 0, T, T, Color.MAGENTA)


func _grass(variant: int) -> void:
	_rect(0, 0, T, T, GRASS)
	for y in T:
		for x in T:
			var r := _hash(x, y, 7 + variant)
			if r > 0.93:
				_px(x, y, GRASS_LIGHT)
			elif r < 0.05:
				_px(x, y, GRASS_DARK)
	if variant == 1:
		# A few short tufts.
		for t: Vector2i in [Vector2i(3, 4), Vector2i(10, 10)]:
			_px(t.x, t.y, GRASS_DARK)
			_px(t.x + 2, t.y, GRASS_DARK)
			_px(t.x + 1, t.y - 1, GRASS_DARK)
			_px(t.x + 1, t.y - 2, GRASS_LIGHT)
	elif variant == 2:
		for t: Vector2i in [Vector2i(5, 6), Vector2i(11, 3), Vector2i(8, 12)]:
			_px(t.x, t.y, Color("f8f0a0"))
			_px(t.x, t.y + 1, GRASS_DARK)


func _path() -> void:
	_rect(0, 0, T, T, PATH)
	for y in T:
		for x in T:
			var r := _hash(x, y, 31)
			if r > 0.92:
				_px(x, y, PATH_DARK)
			elif r < 0.06:
				_px(x, y, PATH_LIGHT)


func _water(edge: String) -> void:
	_rect(0, 0, T, T, WATER)
	for y in T:
		for x in T:
			if (x + y * 3) % 11 == 0 and y % 4 == 1:
				_hline(x, y, 3, WATER_LIGHT)
	_px(4, 6, WATER_SHINE)
	_px(11, 12, WATER_SHINE)
	# Shore: a sandy rim with a darker water line on the sides that meet land.
	var sides := {"n": edge.contains("n"), "s": edge.contains("s"), "e": edge.contains("e"), "w": edge.contains("w")}
	if sides["n"]:
		_rect(0, 0, T, 3, PATH)
		_hline(0, 3, T, WATER_DEEP)
	if sides["s"]:
		_rect(0, 13, T, 3, PATH)
		_hline(0, 12, T, WATER_LIGHT)
	if sides["w"]:
		_rect(0, 0, 3, T, PATH)
		_vline(3, 0 if not sides["n"] else 3, T, WATER_DEEP)
	if sides["e"]:
		_rect(13, 0, 3, T, PATH)
		_vline(12, 0 if not sides["n"] else 3, T, WATER_DEEP)
	if sides["n"] or sides["s"] or sides["e"] or sides["w"]:
		for y in T:
			for x in T:
				if _img.get_pixel(x, y) == PATH and _hash(x, y, 5) > 0.85:
					_px(x, y, PATH_DARK)


func _tall_grass() -> void:
	_rect(0, 0, T, T, TALL)
	# Two rows of blade clumps, each a darker base with light tips.
	for row in 2:
		var y0 := row * 8
		for col in 4:
			var x0 := col * 4 + (row * 2)
			_rect(x0 % T, y0 + 4, 3, 3, TALL_DARK)
			_px((x0) % T, y0 + 1, TALL_LIGHT)
			_px((x0) % T, y0 + 2, TALL_LIGHT)
			_px((x0 + 1) % T, y0 + 2, TALL_LIGHT)
			_px((x0 + 1) % T, y0 + 3, TALL_LIGHT)
			_px((x0 + 2) % T, y0 + 1, TALL_TIP)
			_px((x0 + 2) % T, y0 + 2, TALL_LIGHT)
			_px((x0 + 1) % T, y0 + 0, TALL_TIP)


func _flowers(petal: Color, light: Color) -> void:
	for f: Vector2i in [Vector2i(3, 3), Vector2i(11, 5), Vector2i(6, 11), Vector2i(13, 13)]:
		_px(f.x, f.y - 1, petal)
		_px(f.x - 1, f.y, petal)
		_px(f.x + 1, f.y, petal)
		_px(f.x, f.y + 1, petal)
		_px(f.x, f.y, Color("f8f0a0"))
		_px(f.x - 1, f.y - 1, light)
		_px(f.x + 1, f.y + 2, GRASS_DARK)
		_px(f.x, f.y + 2, GRASS_DARK)


func _tree_image() -> Image:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	# Trunk.
	for y in range(22, 31):
		for x in range(12, 20):
			var c := TRUNK if x < 17 else TRUNK_DARK
			if x == 13 and y % 3 == 0:
				c = TRUNK_DARK
			img.set_pixel(x, y, c)
	# Canopy: a rounded blob, lit from the upper left, with leaf clumps.
	var center := Vector2(15.5, 12.5)
	for y in 26:
		for x in 32:
			var d := Vector2(x, y) - center
			var e := (d.x * d.x) / (15.0 * 15.0) + (d.y * d.y) / (12.5 * 12.5)
			var bump := 0.12 * sin(atan2(d.y, d.x) * 7.0)
			if e > 1.0 + bump * 0.5:
				continue
			var light := -(d.x * 0.6 + d.y * 0.8) / 14.0 + (_hash(x / 3, y / 3, 11) - 0.5) * 0.5
			var c := LEAF
			if light > 0.55:
				c = LEAF_SHINE
			elif light > 0.15:
				c = LEAF_LIGHT
			elif light < -0.45:
				c = LEAF_DARK
			img.set_pixel(x, y, c)
	# Leaf clump arcs.
	for clump: Vector2i in [Vector2i(9, 7), Vector2i(17, 5), Vector2i(23, 11), Vector2i(7, 15), Vector2i(15, 13), Vector2i(21, 19), Vector2i(11, 21)]:
		for i in 4:
			var p := clump + Vector2i(i - 2, 2 if i == 0 or i == 3 else 3)
			if img.get_pixel(p.x, p.y).a > 0.0:
				img.set_pixel(p.x, p.y, LEAF_DARK)
	outline(img, OUTLINE)
	return img


func _bush() -> void:
	var center := Vector2(7.5, 8.5)
	for y in T:
		for x in T:
			var d := Vector2(x, y) - center
			if d.length() > 6.8:
				continue
			var light := -(d.x + d.y) / 9.0 + (_hash(x / 2, y / 2, 3) - 0.5) * 0.4
			_px(x, y, LEAF_SHINE if light > 0.5 else (LEAF_LIGHT if light > 0.0 else (LEAF if light > -0.5 else LEAF_DARK)))
	outline(_img, OUTLINE)


func _rock() -> void:
	var center := Vector2(7.5, 9.0)
	for y in T:
		for x in T:
			var d := Vector2(x, y) - center
			if d.x * d.x / 42.0 + d.y * d.y / 28.0 > 1.0:
				continue
			var light := -(d.x + d.y) / 8.0
			_px(x, y, Color("d8d8e0") if light > 0.5 else (Color("a8a8b8") if light > -0.3 else Color("787888")))
	outline(_img, DARK_LINE)


func _ledge(left_end: bool, right_end: bool) -> void:
	_grass(0)
	# The drop: a lit lip, then a cliff face down to the lower grass.
	var x0 := 2 if left_end else 0
	var x1 := 14 if right_end else T
	_hline(x0, 5, x1 - x0, GRASS_LIGHT)
	_hline(x0, 6, x1 - x0, CLIFF_LIGHT)
	_hline(x0, 7, x1 - x0, CLIFF_LIGHT)
	_rect(x0, 8, x1 - x0, 5, CLIFF)
	for x in range(x0, x1):
		if x % 4 == 1:
			_vline(x, 9, 3, CLIFF_DARK)
		if x % 4 == 3:
			_px(x, 8, CLIFF_LIGHT)
	_hline(x0, 13, x1 - x0, CLIFF_DARK)
	_hline(x0, 14, x1 - x0, DARK_LINE)
	_hline(x0, 15, x1 - x0, GRASS_DARK)
	if left_end:
		_vline(1, 6, 9, DARK_LINE)
	if right_end:
		_vline(14, 6, 9, DARK_LINE)


func _fence(left_end: bool, right_end: bool) -> void:
	# Two rails and posts; ends get a single post at the end.
	var x0 := 2 if left_end else 0
	var x1 := 14 if right_end else T
	for x in range(x0, x1):
		_px(x, 6, WHITE)
		_px(x, 7, Color("c8c8c0"))
		_px(x, 11, WHITE)
		_px(x, 12, Color("c8c8c0"))
	var posts: Array[int] = [2, 10]
	if right_end:
		posts = [2, 10]
	for post in posts:
		_rect(post, 3, 3, 11, WHITE)
		_vline(post + 2, 3, 11, Color("c8c8c0"))
		_px(post + 1, 2, WHITE)
	outline(_img, Color("707078"))


func _barrier() -> void:
	# A construction barrier: striped board on two legs.
	_rect(2, 10, 2, 5, Color("606068"))
	_rect(12, 10, 2, 5, Color("606068"))
	for x in range(0, T):
		for y in range(3, 10):
			_px(x, y, Color("f8c830") if ((x + y) / 3) % 2 == 0 else Color("303038"))
	outline(_img, DARK_LINE)


func _mailbox() -> void:
	_rect(7, 9, 2, 6, WOOD_DARK)
	_rect(3, 3, 10, 6, Color("e05050"))
	_hline(3, 3, 10, Color("f08080"))
	_rect(11, 1, 2, 3, Color("f8d040"))
	outline(_img, DARK_LINE)


func _house(c: Dictionary, part: String, is_lab: bool) -> void:
	var roof: Color = c["roof"]
	var roof_dark: Color = c["roof_dark"]
	var roof_light: Color = c["roof_light"]
	var wall: Color = c["wall"]
	var wall_dark: Color = c["wall_dark"]
	var base: Color = c["base"]
	if part.begins_with("roof"):
		_rect(0, 0, T, T, roof)
		# Shingle rows, offset every other row.
		for row in 4:
			var y := row * 4 + 3
			_hline(0, y, T, roof_dark)
			for x in range((row % 2) * 4, T, 8):
				_vline(x, y - 3, 3, roof_dark)
			if row > 0:
				_hline(0, y - 2, T, roof_light)
		if part in ["roof_tl", "roof_t", "roof_tr"]:
			_rect(0, 0, T, 2, roof_dark)
			_hline(0, 2, T, roof_light)
		if part in ["roof_bl", "roof_b", "roof_br"]:
			_rect(0, 13, T, 3, roof_dark)
			_hline(0, 15, T, DARK_LINE)
		if part.ends_with("l"):
			_vline(0, 0, T, DARK_LINE)
			_vline(1, 0, T, roof_light)
		if part.ends_with("r"):
			_vline(15, 0, T, DARK_LINE)
			_vline(14, 0, T, roof_dark)
		return
	_rect(0, 0, T, T, wall)
	if is_lab:
		for y in range(3, 13, 5):
			_hline(0, y, T, wall_dark)
	else:
		for x in range(0, T, 4):
			_vline(x, 0, 13, wall_dark)
	_rect(0, 13, T, 3, base)
	_hline(0, 13, T, base.darkened(0.25))
	if part == "wall_l":
		_vline(0, 0, T, DARK_LINE)
	elif part == "wall_r":
		_vline(15, 0, T, DARK_LINE)
	elif part == "window":
		_rect(2, 2, 12, 10, WOOD_DARK)
		_rect(3, 3, 10, 8, Color("a8d8f8"))
		_rect(3, 7, 10, 4, Color("80b8e8"))
		_vline(7, 3, 8, WOOD_DARK)
		_vline(8, 3, 8, WOOD_DARK)
		_px(4, 4, WHITE)
		_px(5, 4, WHITE)
		_px(4, 5, WHITE)
		_hline(1, 12, 14, wall_dark)
	elif part == "door":
		if is_lab:
			_rect(2, 1, 12, 15, Color("707888"))
			_rect(3, 2, 5, 14, Color("a8d8f0"))
			_rect(8, 2, 5, 14, Color("90c8e8"))
			_vline(7, 2, 14, Color("707888"))
			_px(4, 3, WHITE)
			_px(9, 3, WHITE)
		else:
			_rect(3, 1, 10, 15, WOOD_DARK)
			_rect(4, 2, 8, 14, WOOD)
			_rect(5, 3, 6, 4, WOOD_LIGHT)
			_rect(5, 9, 6, 4, WOOD_LIGHT)
			_px(10, 8, Color("f0d060"))


func _wall_top(c: Color, light: Color) -> void:
	_rect(0, 0, T, T, c)
	_hline(0, 12, T, light)
	_hline(0, 15, T, c.darkened(0.3))


func _wall(c: Color, stripe: Color, board: Color, window: bool) -> void:
	_rect(0, 0, T, T, c)
	for x in range(1, T, 4):
		_vline(x, 0, 13, stripe)
	_rect(0, 13, T, 3, board)
	_hline(0, 13, T, board.lightened(0.2))
	if window:
		_rect(2, 1, 12, 10, WOOD_DARK)
		_rect(3, 2, 10, 8, Color("a8d8f8"))
		_rect(3, 6, 10, 4, Color("88c4f0"))
		_vline(7, 2, 8, WOOD_DARK)
		_vline(8, 2, 8, WOOD_DARK)
		_px(4, 3, WHITE)
		_px(5, 3, WHITE)
		_hline(1, 11, 14, board)


func _wood_floor() -> void:
	_rect(0, 0, T, T, Color("d8a868"))
	for row in 4:
		var y := row * 4
		_hline(0, y + 3, T, Color("b88848"))
		var seam := (row * 7 + 3) % T
		_vline(seam, y, 3, Color("b88848"))
		_px((seam + 5) % T, y + 1, Color("e8c088"))


func _lab_floor() -> void:
	_rect(0, 0, T, T, Color("f0f2f4"))
	_hline(0, 7, T, Color("d4dae4"))
	_hline(0, 15, T, Color("d4dae4"))
	_vline(7, 0, T, Color("d4dae4"))
	_vline(15, 0, T, Color("d4dae4"))
	_px(2, 2, WHITE)
	_px(10, 10, WHITE)


func _rug() -> void:
	_rect(0, 0, T, T, Color("d05060"))
	for i in T:
		if i % 4 == 1:
			_px(i, 3, Color("f0d070"))
			_px(i, 12, Color("f0d070"))
	_rect(6, 6, 4, 4, Color("e87888"))
	_px(7, 7, Color("f0d070"))
	_px(8, 8, Color("f0d070"))


func _mat() -> void:
	_rect(2, 4, 12, 10, Color("5a8848"))
	_rect(3, 5, 10, 8, Color("70a058"))
	for x in range(4, 12, 2):
		_vline(x, 6, 6, Color("5a8848"))
	_hline(2, 14, 12, Color("3e6030"))


func _stairs(down: bool) -> void:
	# Steps getting darker toward the far end: down-stairs darken downward, up-stairs upward.
	for i in 4:
		var shade := float(i) / 4.0 if down else float(3 - i) / 4.0
		var c := Color("c89868").darkened(shade * 0.6)
		_rect(1, i * 4, 14, 3, c)
		_hline(1, i * 4 + 3, 14, c.darkened(0.3))
	_vline(0, 0, T, WOOD_DARK)
	_vline(15, 0, T, WOOD_DARK)


func _bed(top: bool) -> void:
	if top:
		_rect(1, 1, 14, 15, WOOD_DARK)
		_rect(2, 2, 12, 14, Color("6898e0"))
		_rect(3, 3, 10, 5, WHITE)
		_hline(3, 7, 10, Color("d0d0d8"))
		_rect(2, 10, 12, 6, Color("4878c8"))
		_hline(2, 10, 12, Color("80a8f0"))
	else:
		_rect(1, 0, 14, 14, WOOD_DARK)
		_rect(2, 0, 12, 11, Color("4878c8"))
		_hline(2, 5, 12, Color("80a8f0"))
		_rect(1, 11, 14, 4, WOOD)
		_hline(1, 14, 14, WOOD_DARK)
	outline(_img, DARK_LINE)


func _desk_pc(top: Color, dark: Color) -> void:
	_rect(0, 7, T, 8, top)
	_rect(0, 12, T, 3, dark)
	_rect(3, 1, 10, 8, Color("505868"))
	_rect(4, 2, 8, 5, Color("70d0f0"))
	_px(5, 3, WHITE)
	_rect(6, 9, 4, 1, Color("303840"))
	outline(_img, DARK_LINE)


func _tv() -> void:
	_rect(1, 9, 14, 6, WOOD_DARK)
	_rect(2, 2, 12, 9, Color("383840"))
	_rect(3, 3, 10, 6, Color("88a0d0"))
	_px(4, 4, WHITE)
	_px(5, 4, WHITE)
	outline(_img, DARK_LINE)


func _plant() -> void:
	_rect(4, 10, 8, 5, Color("c86840"))
	_hline(4, 10, 8, Color("e08858"))
	for leaf: Vector2i in [Vector2i(7, 2), Vector2i(4, 5), Vector2i(10, 5), Vector2i(7, 6)]:
		_rect(leaf.x - 2, leaf.y - 1, 4, 3, LEAF)
		_px(leaf.x - 1, leaf.y - 1, LEAF_LIGHT)
	_vline(7, 6, 4, LEAF_DARK)
	outline(_img, DARK_LINE)


func _table(top: Color, dark: Color, light: Color, left_end: bool, right_end: bool) -> void:
	var x0 := 1 if left_end else 0
	var x1 := 15 if right_end else T
	_rect(x0, 2, x1 - x0, 10, top)
	_hline(x0, 2, x1 - x0, light)
	_rect(x0, 12, x1 - x0, 2, dark)
	if left_end:
		_rect(2, 14, 2, 2, dark)
	if right_end:
		_rect(12, 14, 2, 2, dark)
	outline(_img, DARK_LINE)


func _chair() -> void:
	_rect(4, 2, 8, 4, WOOD_DARK)
	_rect(4, 7, 8, 4, WOOD)
	_rect(4, 11, 2, 4, WOOD_DARK)
	_rect(10, 11, 2, 4, WOOD_DARK)
	outline(_img, DARK_LINE)


func _shelf(top: bool) -> void:
	_rect(0, 0, T, T, WOOD_DARK)
	var book_colors := [Color("e05050"), Color("5080e0"), Color("f0c040"), Color("50b060"), Color("a060c0")]
	for row in 2:
		var y := row * 8 + 1
		_rect(1, y, 14, 6, Color("503020"))
		var x := 1
		var i := (row + (0 if top else 2)) * 3
		while x < 15:
			var w := 2 + int(_hash(i, row, 4) * 2.0)
			_rect(x, y + 1 + int(_hash(i, 1, 9) * 2.0), mini(w, 15 - x), 6, book_colors[i % book_colors.size()])
			x += w + 1
			i += 1
		_hline(0, y + 6, T, WOOD)


func _counter() -> void:
	_rect(0, 3, T, 13, Color("e8e0d0"))
	_rect(0, 3, T, 3, Color("a8b0b8"))
	_hline(0, 6, T, Color("c8c0b0"))
	_vline(7, 7, 9, Color("c8c0b0"))
	_px(5, 10, WOOD_DARK)
	_px(10, 10, WOOD_DARK)


func _stove() -> void:
	_counter()
	_rect(2, 1, 12, 6, Color("404048"))
	_rect(3, 2, 4, 3, Color("707078"))
	_rect(9, 2, 4, 3, Color("707078"))


func _sink() -> void:
	_counter()
	_rect(3, 2, 10, 4, Color("b8d0e0"))
	_rect(7, 0, 2, 2, Color("a0a0a8"))


func _fridge(top: bool) -> void:
	_rect(1, 0, 14, T, Color("f0f4f8"))
	_vline(14, 0, T, Color("c0c8d0"))
	if top:
		_rect(1, 0, 14, 1, Color("c0c8d0"))
		_rect(11, 4, 2, 6, Color("909aa8"))
	else:
		_hline(1, 0, 14, Color("a0a8b8"))
		_rect(11, 3, 2, 8, Color("909aa8"))
		_hline(1, 15, 14, Color("a0a8b8"))


func _machine() -> void:
	_rect(1, 1, 14, 14, Color("8890a8"))
	_rect(2, 2, 12, 6, Color("303848"))
	_hline(3, 4, 6, Color("70e0a0"))
	_hline(3, 6, 9, Color("70e0a0"))
	for x in range(3, 13, 3):
		_rect(x, 10, 2, 2, Color("f05858") if x % 2 == 0 else Color("f8d040"))
	outline(_img, DARK_LINE)


func _heal_machine() -> void:
	_rect(1, 4, 14, 11, Color("e0e4ec"))
	_rect(1, 4, 14, 2, Color("f05870"))
	for i in 3:
		_rect(2 + i * 4, 8, 3, 3, Color("70d8a0"))
		_px(2 + i * 4, 8, WHITE)
	_rect(5, 0, 6, 4, Color("a8b0c0"))
	_px(7, 1, Color("70d8a0"))
	outline(_img, DARK_LINE)


# --- object pictures -----------------------------------------------------------

func _sign() -> void:
	_rect(7, 10, 2, 5, WOOD_DARK)
	_rect(1, 2, 14, 9, WOOD)
	_hline(1, 2, 14, WOOD_LIGHT)
	_hline(1, 10, 14, WOOD_DARK)
	for y in [4, 6, 8]:
		_hline(3, y, 10, WOOD_DARK)
	outline(_img, DARK_LINE)


## The capsule creatures travel in (our own design): an upright pill-shaped pod with a glass window,
## a teal cap and a cream base, standing on a little stand.
func _capsule() -> void:
	var cap := Color("38a8a0")
	var base := Color("f0e8d4")
	for y in range(1, 14):
		# Rounded ends: narrower on the first and last rows.
		var inset := 2 if y == 1 or y == 13 else (1 if y == 2 or y == 12 else 0)
		for x in range(4 + inset, 12 - inset):
			var c := cap if y < 7 else base
			if x >= 10 - inset:
				c = c.darkened(0.2)
			_px(x, y, c)
	_hline(4, 7, 8, Color("2c7a74"))
	_rect(6, 3, 4, 3, Color("b8f0e8"))
	_px(6, 3, WHITE)
	_rect(5, 14, 6, 2, Color("8890a0"))
	outline(_img, DARK_LINE)


## An item on the ground: a tied cloth pouch.
func _item_ball() -> void:
	var cloth := Color("c89058")
	for y in range(5, 15):
		var half := 3 if y < 7 else (5 if y < 13 else 4)
		for x in range(8 - half, 8 + half):
			_px(x, y, cloth.darkened(0.2) if x >= 8 + half - 2 else cloth)
	_rect(6, 2, 4, 3, cloth)
	_hline(5, 5, 6, Color("d84848"))
	_hline(5, 6, 6, Color("a83030"))
	_px(5, 9, Color("e0b078"))
	_px(6, 8, Color("e0b078"))
	outline(_img, DARK_LINE)


func _alert() -> void:
	_rect(4, 1, 8, 12, WHITE)
	_rect(3, 2, 10, 10, WHITE)
	_rect(7, 3, 2, 6, Color("e03838"))
	_rect(7, 10, 2, 1, Color("e03838"))
	_px(6, 13, WHITE)
	_px(7, 13, WHITE)
	_px(6, 14, WHITE)
	outline(_img, DARK_LINE)
