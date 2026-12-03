## Paints every person's walking sheet with the Image API and saves it as world/people/sprites/<id>.png.
## A sheet is 3 columns (standing, step A, step B) x 4 rows (down, up, left, right) of 16x24 frames.
## Run headless, then run world/maps/build_world.gd to make the SpriteFrames:
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://world/people/draw_people.gd
extends Node

const W := 16
const H := 24
const DIR := "res://world/people/sprites/"
const OUTLINE := Color("283040")
const SKIN := Color("f8d0a8")
const EYE := Color("303048")

## Each look: hair style (short, spiky, long, cap, straw, bun, hardhat), colors, and outfit flags.
const PEOPLE := {
	"player": {"hair": "cap", "hair_color": "503020", "hat": "e04848", "shirt": "38a8c8", "pants": "384070", "shoes": "d04040"},
	"mom": {"hair": "long", "hair_color": "a04828", "shirt": "f098a8", "apron": "f8f8f0", "skirt": "a85878", "shoes": "804040"},
	"professor": {"hair": "short", "hair_color": "c8c8d0", "shirt": "78a858", "coat": "f8f8f8", "pants": "786050", "shoes": "504030", "glasses": true},
	"rival": {"hair": "spiky", "hair_color": "a82838", "shirt": "383848", "pants": "686878", "shoes": "e0e0e0"},
	"aide": {"hair": "short", "hair_color": "509060", "shirt": "4878c8", "coat": "f8f8f8", "pants": "485068", "shoes": "404050", "glasses": true},
	"old_man": {"hair": "short", "hair_color": "e0e0e0", "shirt": "a07850", "pants": "605040", "shoes": "403028"},
	"girl": {"hair": "long", "hair_color": "f0c850", "shirt": "f0a040", "skirt": "e08830", "shoes": "c05030"},
	"neighbor": {"hair": "bun", "hair_color": "603838", "shirt": "9060b0", "skirt": "704890", "shoes": "403040"},
	"villager": {"hair": "short", "hair_color": "302828", "shirt": "58a058", "pants": "50608a", "shoes": "403028"},
	"youngster": {"hair": "cap", "hair_color": "604020", "hat": "4878e0", "shirt": "f0d048", "shorts": "4060b8", "shoes": "f0f0f0"},
	"bug_catcher": {"hair": "straw", "hair_color": "604020", "hat": "e8c870", "shirt": "78b858", "shorts": "b0a070", "shoes": "705030"},
	"lass": {"hair": "long", "hair_color": "303038", "shirt": "f8f0f0", "skirt": "e85870", "shoes": "a03040"},
	"worker": {"hair": "hardhat", "hair_color": "503020", "hat": "f8c830", "shirt": "f08030", "pants": "505868", "shoes": "403028"},
}

var _img: Image
var _p: Dictionary


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for id: String in PEOPLE:
		_save_sheet(id, PEOPLE[id])
	print("draw_people: done, %d people" % PEOPLE.size())
	get_tree().quit()


func _save_sheet(id: String, look: Dictionary) -> void:
	_p = look
	var sheet := Image.create(W * 3, H * 4, false, Image.FORMAT_RGBA8)
	for row in 4:
		for frame in 3:
			_img = Image.create(W, H, false, Image.FORMAT_RGBA8)
			var facing := ["down", "up", "left", "left"][row] as String
			_draw_person(facing, frame)
			_shade()
			_outline()
			if row == 3:
				_img.flip_x()
			sheet.blit_rect(_img, Rect2i(0, 0, W, H), Vector2i(frame * W, row * H))
	var err := sheet.save_png(DIR + id + ".png")
	print("draw_people: saved %s (err %d)" % [id, err])


func _col(key: String, fallback: String = "") -> Color:
	if _p.has(key):
		return Color(String(_p[key]))
	return Color(fallback) if not fallback.is_empty() else Color(0, 0, 0, 0)


func _px(x: int, y: int, c: Color) -> void:
	if c.a > 0.0 and x >= 0 and y >= 0 and x < W and y < H:
		_img.set_pixel(x, y, c)


func _rect(x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_px(xx, yy, c)


## frame 0 stands, 1 steps with the left foot, 2 with the right.
func _draw_person(facing: String, frame: int) -> void:
	var bob := 1 if frame != 0 else 0
	_legs(facing, frame)
	_body(facing, frame, bob)
	_head(facing, bob)


func _legs(facing: String, frame: int) -> void:
	var lower := _col("pants") if _p.has("pants") else (_col("shorts") if _p.has("shorts") else SKIN)
	var shoes := _col("shoes", "403028")
	var thigh := _col("shorts") if _p.has("shorts") else lower
	if facing == "left":
		match frame:
			0:
				_rect(6, 18, 4, 3, thigh)
				_rect(6, 20, 4, 1, lower)
				_rect(5, 21, 5, 2, shoes)
			_:
				var front := 4 if frame == 1 else 5
				_rect(front, 18, 3, 3, thigh)
				_rect(front - 1, 21, 4, 2, shoes)
				_rect(9 - (1 if frame == 2 else 0), 18, 3, 2, thigh)
				_rect(9 - (1 if frame == 2 else 0), 20, 3, 1, lower)
				_rect(9 - (1 if frame == 2 else 0), 21, 3, 1, shoes)
		return
	# Down and up: two legs; on a step one foot is lifted.
	var left_lift := 1 if frame == 2 else 0
	var right_lift := 1 if frame == 1 else 0
	_rect(5, 18, 3, 3 - left_lift, thigh)
	_rect(5, 20 - left_lift, 3, 1, lower)
	_rect(5, 21 - left_lift, 3, 2, shoes)
	_rect(8, 18, 3, 3 - right_lift, thigh)
	_rect(8, 20 - right_lift, 3, 1, lower)
	_rect(8, 21 - right_lift, 3, 2, shoes)


func _body(facing: String, frame: int, bob: int) -> void:
	var shirt := _col("shirt")
	var y := 12 + bob
	if facing == "left":
		_rect(5, y, 6, 6 - bob, shirt)
		if _p.has("coat"):
			_rect(5, y, 6, 8 - bob, _col("coat"))
			_rect(5, y, 1, 3, shirt)
		if _p.has("apron"):
			_rect(5, y + 1, 2, 5, _col("apron"))
		if _p.has("skirt"):
			_rect(4, 17, 7, 3, _col("skirt"))
		# Arm swings with the step.
		var arm_x := 7 + (1 if frame == 1 else (-1 if frame == 2 else 0))
		_rect(arm_x, y + 1, 2, 4, shirt.darkened(0.15) if not _p.has("coat") else _col("coat").darkened(0.1))
		_rect(arm_x, y + 5, 2, 1, SKIN)
		return
	_rect(4, y, 8, 6 - bob, shirt)
	if _p.has("coat"):
		_rect(4, y, 8, 8 - bob, _col("coat"))
		if facing == "down":
			_rect(7, y, 2, 4, shirt)
	if _p.has("apron") and facing == "down":
		_rect(5, y + 1, 6, 6, _col("apron"))
	if _p.has("skirt"):
		_rect(4, 17, 8, 3, _col("skirt"))
	# Arms at the sides, swinging opposite to the legs.
	var sleeve := _col("coat") if _p.has("coat") else shirt.darkened(0.1)
	var l_off := -1 if frame == 1 else (1 if frame == 2 else 0)
	_rect(3, y + 1 + maxi(l_off, 0), 1, 4, sleeve)
	_rect(12, y + 1 + maxi(-l_off, 0), 1, 4, sleeve)
	_px(3, y + 5 + maxi(l_off, 0), SKIN)
	_px(12, y + 5 + maxi(-l_off, 0), SKIN)


func _head(facing: String, bob: int) -> void:
	var hair := _col("hair_color")
	var style := String(_p["hair"])
	var y0 := 2 + bob
	# Head shape: an 8x9 block with rounded corners.
	_rect(5, y0 + 1, 6, 9, SKIN)
	_rect(4, y0 + 2, 8, 7, SKIN)
	match facing:
		"down":
			_rect(4, y0 + 1, 8, 3, hair)
			_rect(5, y0, 6, 1, hair)
			_px(4, y0 + 4, hair)
			_px(11, y0 + 4, hair)
			_px(5, y0 + 4, hair)
			_px(10, y0 + 4, hair)
			_rect(6, y0 + 5, 1, 2, EYE)
			_rect(9, y0 + 5, 1, 2, EYE)
			_px(5, y0 + 7, Color("f8a8a0"))
			_px(10, y0 + 7, Color("f8a8a0"))
			if _p.get("glasses", false):
				_rect(5, y0 + 5, 2, 1, Color("606878"))
				_rect(9, y0 + 5, 2, 1, Color("606878"))
				_px(7, y0 + 5, Color("606878"))
				_px(8, y0 + 5, Color("606878"))
		"up":
			_rect(4, y0 + 1, 8, 8, hair)
			_rect(5, y0, 6, 1, hair)
		"left":
			_rect(4, y0 + 1, 8, 3, hair)
			_rect(5, y0, 6, 1, hair)
			_rect(8, y0 + 1, 4, 7, hair)
			_rect(5, y0 + 5, 1, 2, EYE)
			_px(4, y0 + 7, SKIN)
			_px(6, y0 + 7, Color("f8a8a0"))
			if _p.get("glasses", false):
				_rect(4, y0 + 5, 3, 1, Color("606878"))
	match style:
		"spiky":
			for x in [4, 6, 8, 10]:
				_px(x, y0 - 1, hair)
			_px(3, y0 + 2, hair)
			_px(12, y0 + 2, hair)
		"long":
			if facing == "down":
				_rect(3, y0 + 2, 2, 9, hair)
				_rect(11, y0 + 2, 2, 9, hair)
			elif facing == "up":
				_rect(3, y0 + 2, 10, 10, hair)
			else:
				_rect(8, y0 + 1, 5, 11, hair)
		"bun":
			_rect(6, y0 - 2, 4, 2, hair)
			if facing == "left":
				_rect(10, y0, 3, 3, hair)
		"cap", "hardhat":
			var hat := _col("hat")
			_rect(4, y0, 8, 3, hat)
			_rect(5, y0 - 1, 6, 1, hat)
			if facing == "down":
				_rect(3, y0 + 3, 10, 1, hat.darkened(0.2))
			elif facing == "left":
				_rect(2, y0 + 3, 5, 1, hat.darkened(0.2))
			if style == "hardhat":
				_rect(3, y0 + 2, 10, 1, hat.darkened(0.1))
		"straw":
			var hat := _col("hat")
			_rect(5, y0 - 1, 6, 3, hat)
			_rect(2, y0 + 2, 12, 1, hat.darkened(0.15))
			_rect(5, y0 + 1, 6, 1, Color("d05040"))


## Soft shading: the right edge of every shape is a touch darker.
func _shade() -> void:
	var copy := _img.duplicate() as Image
	for y in H:
		for x in range(1, W):
			var c := copy.get_pixel(x, y)
			if c.a == 0.0:
				continue
			var right := copy.get_pixel(x + 1, y) if x + 1 < W else Color(0, 0, 0, 0)
			if right.a == 0.0 or x >= 11:
				_img.set_pixel(x, y, c.darkened(0.12))


func _outline() -> void:
	var copy := _img.duplicate() as Image
	for y in H:
		for x in W:
			if copy.get_pixel(x, y).a > 0.0:
				continue
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < W and n.y < H and copy.get_pixel(n.x, n.y).a > 0.0:
					_img.set_pixel(x, y, OUTLINE)
					break
