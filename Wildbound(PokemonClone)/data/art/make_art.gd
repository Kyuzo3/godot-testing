extends SceneTree
## Paints every creature's battle pictures and menu icon and saves them as PNGs in data/art/.
## Each creature is built from shaded shapes (ellipses, capsules, polygons) in a 64-unit design
## space; the canvas shades them with a light from the top left, then outlines them dark.
##   godot --headless --path . --script res://data/art/make_art.gd [-- --sheet=C:/abs/path.png --only=a,b]
## --sheet also writes an enlarged contact sheet of the pictures, for looking at the art;
## --only paints just the named species.
## Uses no autoloads, so it runs as a plain --script.

const OUT_DIR := "res://data/art/"
const BATTLE_SIZE := 64
const ICON_SIZE := 24
## Pixels the icon's longer side fills, leaving room for the outline.
const ICON_FILL := 21.0
const SHEET_ZOOM := 4

enum View { FRONT, BACK, ICON }

## Light from the top left and a bit toward the viewer.
const LIGHT := Vector3(-0.5, -0.68, 0.53)
const EYE_DARK := Color("1c1424")
const EYE_SHINE := Color("ffffff")

const SPECIES: PackedStringArray = ["leafawn", "emberkit", "ripplet", "peckit", "nibblet", "squirmle",
	"dozemoth", "puffhog", "zaplet"]


## A picture being painted: per-pixel material, shade step and part id, flattened at the end.
class Canvas:
	var size: int
	var mat: PackedInt32Array
	var shade: PackedInt32Array
	var part: PackedInt32Array
	## Ramps: [highlight, light, base, shadow, line] per material.
	var ramps: Array[PackedColorArray] = []
	var decals: Array = []
	var cur_part: int = 0
	## Design space (64 units) to pixels.
	var scale: float = 1.0
	var offset: Vector2 = Vector2.ZERO
	## Smallest radius in pixels a limb or eye may shrink to (keeps icons readable).
	var min_r: float = 0.6

	func _init(px: int) -> void:
		size = px
		mat.resize(px * px)
		mat.fill(-1)
		shade.resize(px * px)
		part.resize(px * px)

	## Adds a material from a base colour; returns its index.
	func ramp(base: Color) -> int:
		ramps.append(Art.make_ramp(base))
		return ramps.size() - 1

	## Starts a new part: later parts sit in front and get a dark line where they meet earlier ones.
	func p() -> Canvas:
		cur_part += 1
		return self

	func tp(v: Vector2) -> Vector2:
		return offset + v * scale

	func rs(r: float) -> float:
		return maxf(r * scale, min_r)

	func _put(x: int, y: int, m: int, s: int) -> void:
		if x < 0 or y < 0 or x >= size or y >= size:
			return
		var i := y * size + x
		mat[i] = m
		shade[i] = s
		part[i] = cur_part

	## Shade step from a surface normal.
	static func _step(n: Vector3) -> int:
		var d := n.normalized().dot(LIGHT.normalized())
		if d > 0.86:
			return 0
		if d > 0.5:
			return 1
		if d > 0.05:
			return 2
		return 3

	## A rounded body part, shaded like a ball.
	func ellipse(c: Vector2, r: Vector2, m: int, puff: float = 1.0) -> void:
		var pc := tp(c)
		var pr := Vector2(rs(r.x), rs(r.y))
		for y in range(floori(pc.y - pr.y) - 1, ceili(pc.y + pr.y) + 1):
			for x in range(floori(pc.x - pr.x) - 1, ceili(pc.x + pr.x) + 1):
				var nx := (x + 0.5 - pc.x) / pr.x
				var ny := (y + 0.5 - pc.y) / pr.y
				var d2 := nx * nx + ny * ny
				if d2 <= 1.0:
					_put(x, y, m, _step(Vector3(nx, ny, sqrt(1.0 - d2) * puff)))

	## An ellipse turned by `degrees` (an ear, a wing), shaded like a ball.
	func oval(c: Vector2, r: Vector2, degrees: float, m: int) -> void:
		var pc := tp(c)
		var pr := Vector2(rs(r.x), rs(r.y))
		var a := deg_to_rad(degrees)
		var reach := maxf(pr.x, pr.y) + 1.0
		for y in range(floori(pc.y - reach), ceili(pc.y + reach)):
			for x in range(floori(pc.x - reach), ceili(pc.x + reach)):
				var local := (Vector2(x + 0.5, y + 0.5) - pc).rotated(-a)
				var n := Vector2(local.x / pr.x, local.y / pr.y)
				var d2 := n.length_squared()
				if d2 <= 1.0:
					var sn := n.rotated(a)
					_put(x, y, m, _step(Vector3(sn.x, sn.y, sqrt(1.0 - d2))))

	## A pointed leaf from `base` to `tip`, with a darker midrib.
	func leaf(base: Vector2, tip: Vector2, width: float, m: int, rib: bool = true) -> void:
		var axis := tip - base
		var side := axis.orthogonal().normalized()
		var pts := PackedVector2Array()
		var n := 10
		for k in n + 1:
			var t := float(k) / n
			pts.append(base + axis * t + side * width * pow(sin(PI * t), 0.75) * (1.0 - 0.25 * t))
		for k in range(n - 1, 0, -1):
			var t := float(k) / n
			pts.append(base + axis * t - side * width * pow(sin(PI * t), 0.75) * (1.0 - 0.25 * t))
		poly(pts, m)
		if rib:
			line(base + axis * 0.12, base + axis * 0.78, ramps[m][3])

	## A three-tongued flame standing on `base`, with a pale core.
	func flame(base: Vector2, size: Vector2, outer: int, inner: int) -> void:
		var shape: Array[Vector2] = [Vector2(-1, 0), Vector2(-0.95, -0.45), Vector2(-0.75, -0.8), Vector2(-0.5, -0.55),
			Vector2(-0.3, -1.05), Vector2(-0.02, -0.6), Vector2(0.2, -1.3), Vector2(0.45, -0.55), Vector2(0.75, -0.85),
			Vector2(0.95, -0.4), Vector2(1, 0), Vector2(0.6, 0.45), Vector2(0, 0.55), Vector2(-0.6, 0.45)]
		var pts := PackedVector2Array()
		for v in shape:
			pts.append(base + v * size)
		p().poly(pts, outer, 0.3)
		var core := PackedVector2Array()
		for v in shape:
			core.append(base + Vector2(0.05, 0.2) * size + v * size * 0.5)
		p().poly(core, inner, 0.2)

	## A limb or tail segment: a round-ended tube shaded like a cylinder.
	func capsule(a: Vector2, b: Vector2, r: float, m: int, r_end: float = -1.0) -> void:
		var pa := tp(a)
		var pb := tp(b)
		var ra := rs(r)
		var rb := rs(r_end if r_end >= 0.0 else r)
		var lo := Vector2(minf(pa.x, pb.x), minf(pa.y, pb.y)) - Vector2.ONE * (maxf(ra, rb) + 1)
		var hi := Vector2(maxf(pa.x, pb.x), maxf(pa.y, pb.y)) + Vector2.ONE * (maxf(ra, rb) + 1)
		var ab := pb - pa
		var len2 := maxf(ab.length_squared(), 0.0001)
		for y in range(floori(lo.y), ceili(hi.y)):
			for x in range(floori(lo.x), ceili(hi.x)):
				var q := Vector2(x + 0.5, y + 0.5)
				var t := clampf((q - pa).dot(ab) / len2, 0.0, 1.0)
				var closest := pa + ab * t
				var rr := lerpf(ra, rb, t)
				var off := q - closest
				var dist := off.length()
				if dist <= rr:
					var nn := off / maxf(rr, 0.001)
					_put(x, y, m, _step(Vector3(nn.x, nn.y, sqrt(maxf(1.0 - nn.length_squared(), 0.0)))))

	## A pointed or flat shape (ear, beak, leaf, flame), shaded as if it bulged from its middle.
	func poly(points: PackedVector2Array, m: int, puff: float = 0.6) -> void:
		var pts := PackedVector2Array()
		for v in points:
			pts.append(tp(v))
		var lo := pts[0]
		var hi := pts[0]
		for v in pts:
			lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y))
			hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
		var mid := (lo + hi) * 0.5
		var half := ((hi - lo) * 0.5).max(Vector2.ONE)
		for y in range(floori(lo.y), ceili(hi.y) + 1):
			for x in range(floori(lo.x), ceili(hi.x) + 1):
				var q := Vector2(x + 0.5, y + 0.5)
				if Geometry2D.is_point_in_polygon(q, pts):
					var n := (q - mid) / half
					_put(x, y, m, _step(Vector3(n.x, n.y, maxf(1.0 - n.length_squared(), 0.15) * puff + 0.35)))

	## Recolours already painted pixels inside an ellipse (a belly, a spot), keeping their shading.
	func patch(c: Vector2, r: Vector2, m: int, lighten: int = 0, degrees: float = 0.0) -> void:
		var pc := tp(c)
		var pr := Vector2(rs(r.x), rs(r.y))
		var reach := maxf(pr.x, pr.y) + 1.0
		var a := deg_to_rad(degrees)
		for y in range(floori(pc.y - reach), ceili(pc.y + reach)):
			for x in range(floori(pc.x - reach), ceili(pc.x + reach)):
				if x < 0 or y < 0 or x >= size or y >= size:
					continue
				var local := (Vector2(x + 0.5, y + 0.5) - pc).rotated(-a)
				var nx := local.x / pr.x
				var ny := local.y / pr.y
				var i := y * size + x
				if nx * nx + ny * ny <= 1.0 and mat[i] >= 0:
					mat[i] = m
					shade[i] = maxi(shade[i] - lighten, 0)

	## Recolours painted pixels inside a polygon, keeping their shading.
	func patch_poly(points: PackedVector2Array, m: int) -> void:
		var pts := PackedVector2Array()
		for v in points:
			pts.append(tp(v))
		for i in mat.size():
			if mat[i] < 0:
				continue
			var q := Vector2(i % size + 0.5, i / size + 0.5)
			if Geometry2D.is_point_in_polygon(q, pts):
				mat[i] = m

	## A round eye drawn over everything: dark with a white shine at the top left.
	func eye(c: Vector2, r: float, shine: bool = true) -> void:
		# Pixel-art oval: a block with its corners cut, taller than wide.
		var pc := tp(c)
		var w := maxi(roundi(r * scale * 1.6), 1)
		var h := maxi(roundi(r * scale * 2.0), 2)
		var x0 := roundi(pc.x - w * 0.5)
		var y0 := roundi(pc.y - h * 0.5)
		for y in h:
			for x in w:
				var corner := (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
				if corner and w >= 3 and h >= 4:
					continue
				decals.append([Vector2i(x0 + x, y0 + y), EYE_DARK])
		if shine and w >= 3:
			decals.append([Vector2i(x0 + 1, y0 + 1), EYE_SHINE])
			if h >= 5:
				decals.append([Vector2i(x0 + 1, y0 + 2), EYE_SHINE])

	## A sleepy or closed eye: a short dark arc.
	func lid(a: Vector2, b: Vector2, sag: float) -> void:
		var steps := 8
		for k in steps + 1:
			var t := float(k) / steps
			var v := a.lerp(b, t) + Vector2(0, sag * sin(t * PI))
			var pv := tp(v)
			decals.append([Vector2i(floori(pv.x), floori(pv.y)), EYE_DARK])

	## A thin dark line drawn over everything (mouth, nose, rib of a leaf).
	func line(a: Vector2, b: Vector2, color: Color) -> void:
		var pa := tp(a)
		var pb := tp(b)
		var n := maxi(ceili(pa.distance_to(pb)) * 2, 1)
		for k in n + 1:
			var v := pa.lerp(pb, float(k) / n)
			decals.append([Vector2i(floori(v.x), floori(v.y)), color])

	## A solid dot drawn over everything.
	func dot(c: Vector2, r: float, color: Color) -> void:
		var pc := tp(c)
		var pr := maxf(r * scale, 0.5)
		_decal_ellipse(pc, Vector2(pr, pr), color)

	func _decal_ellipse(pc: Vector2, pr: Vector2, color: Color) -> void:
		var any := false
		for y in range(floori(pc.y - pr.y) - 1, ceili(pc.y + pr.y) + 1):
			for x in range(floori(pc.x - pr.x) - 1, ceili(pc.x + pr.x) + 1):
				var nx := (x + 0.5 - pc.x) / pr.x
				var ny := (y + 0.5 - pc.y) / pr.y
				if nx * nx + ny * ny <= 1.0:
					decals.append([Vector2i(x, y), color])
					any = true
		if not any:
			decals.append([Vector2i(floori(pc.x), floori(pc.y)), color])

	## Flattens shapes, lines and decals into an image.
	func render() -> Image:
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for y in size:
			for x in size:
				var i := y * size + x
				if mat[i] >= 0:
					var color: Color = ramps[mat[i]][shade[i]]
					# A part in front of this one draws a dark line on this side of the seam.
					for d in dirs:
						var q := Vector2i(x, y) + d
						if q.x < 0 or q.y < 0 or q.x >= size or q.y >= size:
							continue
						var j := q.y * size + q.x
						if mat[j] >= 0 and part[j] > part[i]:
							color = ramps[mat[i]][4]
							break
					img.set_pixel(x, y, color)
				else:
					# Outer outline: the darkest neighbour's line colour.
					for d in dirs:
						var q := Vector2i(x, y) + d
						if q.x < 0 or q.y < 0 or q.x >= size or q.y >= size:
							continue
						var j := q.y * size + q.x
						if mat[j] >= 0:
							img.set_pixel(x, y, ramps[mat[j]][4])
							break
		for d in decals:
			var at: Vector2i = d[0]
			if at.x >= 0 and at.y >= 0 and at.x < size and at.y < size:
				img.set_pixel(at.x, at.y, d[1])
		return img


## Colour helpers, kept apart so Canvas can call them statically.
class Art:
	## Five steps from one colour: highlight, light, base, shadow, line. Lights lean warm, shadows cool.
	static func make_ramp(base: Color) -> PackedColorArray:
		var h := base.h
		var s := base.s
		var v := base.v
		return PackedColorArray([
			Color.from_hsv(_toward(h, 0.14, 0.04), s * 0.55, minf(v + 0.25, 1.0)),
			Color.from_hsv(_toward(h, 0.14, 0.02), s * 0.8, minf(v + 0.11, 1.0)),
			base,
			Color.from_hsv(_toward(h, 0.72, 0.04), minf(s * 1.1 + 0.05, 1.0), v * 0.72),
			Color.from_hsv(_toward(h, 0.72, 0.07), minf(s * 0.9 + 0.2, 1.0), minf(v * 0.32, 0.24)),
		])

	## Moves hue `h` toward `target` by `amount` the short way round.
	static func _toward(h: float, target: float, amount: float) -> float:
		var diff := wrapf(target - h, -0.5, 0.5)
		return wrapf(h + clampf(diff, -amount, amount), 0.0, 1.0)


func _initialize() -> void:
	var sheet_path := ""
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--sheet="):
			sheet_path = arg.trim_prefix("--sheet=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	var made: Array[Image] = []
	var shown := 0
	for id in SPECIES:
		if not only.is_empty() and not only.has(id):
			continue
		shown += 1
		for view in [View.FRONT, View.BACK, View.ICON]:
			var img := _paint(id, view)
			var suffix: String = ["front", "back", "icon"][view]
			var path := OUT_DIR + "%s_%s.png" % [id, suffix]
			var err := img.save_png(path)
			if err != OK:
				push_error("[art] could not save %s: %s" % [path, error_string(err)])
			else:
				print("[art] saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
			made.append(img)
	if not sheet_path.is_empty():
		_save_sheet(made, shown, sheet_path)
	quit(0)


func _paint(id: String, view: View) -> Image:
	var px := ICON_SIZE if view == View.ICON else BATTLE_SIZE
	var c := Canvas.new(px)
	if view == View.ICON:
		# Fit the front picture's used box into the icon, centred.
		var used := _paint(id, View.FRONT).get_used_rect()
		c.scale = ICON_FILL / float(maxi(used.size.x, used.size.y))
		c.offset = (Vector2(ICON_SIZE, ICON_SIZE) - Vector2(used.size) * c.scale) * 0.5 - Vector2(used.position) * c.scale
		c.min_r = 0.9
	match id:
		"leafawn": _leafawn(c, view)
		"emberkit": _emberkit(c, view)
		"ripplet": _ripplet(c, view)
		"peckit": _peckit(c, view)
		"nibblet": _nibblet(c, view)
		"squirmle": _squirmle(c, view)
		"dozemoth": _dozemoth(c, view)
		"puffhog": _puffhog(c, view)
		"zaplet": _zaplet(c, view)
		_:
			push_error("[art] no painter for %s" % id)
	return c.render()


## One row per species: front, back, icon, enlarged with a checker behind so transparency shows.
func _save_sheet(images: Array[Image], rows: int, path: String) -> void:
	var cell := BATTLE_SIZE * SHEET_ZOOM + 8
	var sheet := Image.create(cell * 3, cell * rows, false, Image.FORMAT_RGBA8)
	for y in sheet.get_height():
		for x in sheet.get_width():
			var light := ((x / 8) + (y / 8)) % 2 == 0
			sheet.set_pixel(x, y, Color("d8d8e0") if light else Color("c4c4d0"))
	for i in images.size():
		var img: Image = images[i].duplicate()
		img.resize(img.get_width() * SHEET_ZOOM, img.get_height() * SHEET_ZOOM, Image.INTERPOLATE_NEAREST)
		var at := Vector2i((i % 3) * cell + 4, (i / 3) * cell + 4)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)
	sheet.save_png(path)
	print("[art] contact sheet %s" % path)


# --- Creatures ------------------------------------------------------------------------------
# Front views face the player, turned a little to the left. Back views show the creature from
# behind, larger and cut off at the bottom, the way the player's own creature stands in battle.
# Icons repaint the front view at icon scale. Parts are painted back to front.


## Grass starter: a green fawn with leaf ears, a sprout on its head and pale dapples.
func _leafawn(c: Canvas, view: View) -> void:
	var body := c.ramp(Color("86c45c"))
	var cream := c.ramp(Color("f2e6b6"))
	var leaf := c.ramp(Color("2c8a44"))
	var hoof := c.ramp(Color("7a5236"))
	var nose := Color("3a2a2a")
	if view == View.BACK:
		c.p().leaf(Vector2(12, 50), Vector2(2, 36), 4.5, leaf)
		c.p().leaf(Vector2(27, 24), Vector2(10, 8), 5.5, leaf)
		c.p().leaf(Vector2(46, 22), Vector2(60, 6), 5.5, leaf)
		# Body and head are one part, so no seam runs between them.
		c.p().ellipse(Vector2(30, 56), Vector2(23, 14), body)
		c.ellipse(Vector2(36, 32), Vector2(14, 13), body)
		for s in [Vector2(18, 52), Vector2(27, 49), Vector2(22, 59), Vector2(33, 58), Vector2(45, 57)]:
			c.patch(s, Vector2(2.6, 2.0), cream, 1)
		c.patch(Vector2(49, 38), Vector2(3, 4), cream)
		c.p().capsule(Vector2(36, 20), Vector2(36, 13), 1.4, leaf)
		c.p().leaf(Vector2(36, 13), Vector2(26, 6), 3.5, leaf, false)
		c.p().leaf(Vector2(36, 13), Vector2(46, 5), 3.5, leaf, false)
		return
	# Far legs first, then body, then near legs.
	c.p().capsule(Vector2(45, 44), Vector2(47, 57), 2.4, body)
	c.p().capsule(Vector2(31, 46), Vector2(32, 57), 2.4, body)
	c.p().ellipse(Vector2(47.5, 58), Vector2(2.6, 1.8), hoof)
	c.p().ellipse(Vector2(32, 58), Vector2(2.6, 1.8), hoof)
	c.p().leaf(Vector2(49, 36), Vector2(59, 25), 3.5, leaf)
	c.p().ellipse(Vector2(38, 40), Vector2(14, 9.5), body)
	c.patch(Vector2(37, 47), Vector2(9, 3.5), cream)
	for s in [Vector2(38, 35), Vector2(44, 37), Vector2(48, 41), Vector2(33, 37)]:
		c.patch(s, Vector2(1.8, 1.4), cream, 1)
	c.p().capsule(Vector2(40, 47), Vector2(41, 58), 2.6, body)
	c.p().capsule(Vector2(26, 46), Vector2(25, 58), 2.6, body)
	c.p().ellipse(Vector2(41, 59), Vector2(2.8, 1.8), hoof)
	c.p().ellipse(Vector2(25, 59), Vector2(2.8, 1.8), hoof)
	c.p().capsule(Vector2(28, 40), Vector2(23, 30), 5.0, body)
	c.patch(Vector2(24, 39), Vector2(3.5, 5), cream)
	# Leaf ears.
	c.p().leaf(Vector2(15, 20), Vector2(2, 12), 4.2, leaf)
	c.p().leaf(Vector2(29, 18), Vector2(42, 9), 4.2, leaf)
	c.p().ellipse(Vector2(22, 25), Vector2(10.5, 9.5), body)
	c.patch(Vector2(20.5, 30.5), Vector2(5.5, 3.6), cream, 1)
	# Head sprout.
	c.p().capsule(Vector2(22, 16.5), Vector2(22, 11), 1.2, leaf)
	c.p().leaf(Vector2(22, 11), Vector2(14, 6), 3.0, leaf, false)
	c.p().leaf(Vector2(22, 11), Vector2(30, 5), 3.0, leaf, false)
	c.eye(Vector2(17, 24), 2.6)
	c.eye(Vector2(26.5, 24), 2.6)
	c.dot(Vector2(20.5, 29), 1.1, nose)
	c.line(Vector2(19.5, 32), Vector2(21.5, 32), nose)


## Fire starter: a red-orange fox kit with big ears, dark socks and a flame at the tip of its tail.
func _emberkit(c: Canvas, view: View) -> void:
	var fur := c.ramp(Color("e2612c"))
	var cream := c.ramp(Color("f6e2c0"))
	var sock := c.ramp(Color("4a3440"))
	var inner := c.ramp(Color("8a3426"))
	var fire := c.ramp(Color("ffa424"))
	var core := c.ramp(Color("fff0a0"))
	var nose := Color("2a1a20")
	if view == View.BACK:
		c.p().capsule(Vector2(14, 64), Vector2(9, 44), 6.0, fur, 8.0)
		c.patch(Vector2(9, 40), Vector2(7, 5), cream)
		c.flame(Vector2(9, 36), Vector2(8, 11), fire, core)
		c.p().ellipse(Vector2(33, 56), Vector2(20, 14), fur)
		c.p().poly(PackedVector2Array([Vector2(20, 26), Vector2(18, 2), Vector2(34, 18)]), fur)
		c.p().poly(PackedVector2Array([Vector2(40, 18), Vector2(56, 3), Vector2(52, 28)]), fur)
		c.p().ellipse(Vector2(36, 32), Vector2(15, 12.5), fur)
		c.patch(Vector2(51, 37), Vector2(4, 4), cream)
		c.patch(Vector2(36, 40), Vector2(8, 3), cream)
		return
	# Bushy tail with a flame tip, behind the body.
	c.p().capsule(Vector2(44, 54), Vector2(51, 33), 4.5, fur, 7.0)
	c.patch(Vector2(51, 29), Vector2(6, 4.5), cream)
	c.flame(Vector2(51, 26), Vector2(6.5, 9), fire, core)
	c.p().ellipse(Vector2(35, 46), Vector2(12, 11.5), fur)
	c.patch(Vector2(29, 44), Vector2(6, 8), cream)
	c.p().ellipse(Vector2(42, 52), Vector2(6.5, 6.5), fur)
	c.p().ellipse(Vector2(46, 58), Vector2(4.5, 2.2), sock)
	c.p().capsule(Vector2(28, 48), Vector2(27, 58), 2.6, fur)
	c.patch(Vector2(27, 57), Vector2(3.2, 3.2), sock)
	c.p().capsule(Vector2(35, 49), Vector2(35, 58), 2.6, fur)
	c.patch(Vector2(35, 57), Vector2(3.2, 3.2), sock)
	# Big ears, then head.
	c.p().poly(PackedVector2Array([Vector2(15, 26), Vector2(9, 6), Vector2(25, 19)]), fur)
	c.patch_poly(PackedVector2Array([Vector2(15.5, 22), Vector2(12, 10), Vector2(21, 19)]), inner)
	c.p().poly(PackedVector2Array([Vector2(29, 19), Vector2(41, 5), Vector2(39, 25)]), fur)
	c.patch_poly(PackedVector2Array([Vector2(32, 19), Vector2(39.5, 10), Vector2(38, 22)]), inner)
	c.p().ellipse(Vector2(26, 29), Vector2(12, 9.5), fur)
	# Cheek ruff and muzzle.
	c.patch(Vector2(25.5, 34.5), Vector2(10, 4), cream, 1)
	c.p().ellipse(Vector2(23, 32.5), Vector2(5, 3.4), cream)
	c.patch_poly(PackedVector2Array([Vector2(24, 20), Vector2(28, 20), Vector2(26, 25)]), fire)
	c.eye(Vector2(20.5, 27.5), 2.5)
	c.eye(Vector2(30.5, 27.5), 2.5)
	c.dot(Vector2(22.5, 31), 1.1, nose)
	c.line(Vector2(21.5, 34), Vector2(24, 34), nose)


## Water starter: a stocky blue otter with a cream face, a wave-crest tuft and a paddle tail.
func _ripplet(c: Canvas, view: View) -> void:
	var fur := c.ramp(Color("3c8ad0"))
	var cream := c.ramp(Color("f2ead2"))
	var deep := c.ramp(Color("2a5ea8"))
	var crest := c.ramp(Color("8ee2f2"))
	var nose := Color("1e1e36")
	if view == View.BACK:
		c.p().capsule(Vector2(24, 64), Vector2(8, 50), 5.0, deep, 7.0)
		c.p().poly(PackedVector2Array([Vector2(8, 50), Vector2(0, 40), Vector2(6, 42), Vector2(12, 38), Vector2(13, 46)]), deep)
		c.p().ellipse(Vector2(32, 54), Vector2(19, 15), fur)
		c.p().capsule(Vector2(15, 44), Vector2(12, 56), 4.0, fur)
		c.p().capsule(Vector2(49, 44), Vector2(52, 56), 4.0, fur)
		c.p().ellipse(Vector2(23, 20), Vector2(3, 2.8), fur)
		c.p().ellipse(Vector2(47, 20), Vector2(3, 2.8), fur)
		c.p().ellipse(Vector2(35, 29), Vector2(15, 12.5), fur)
		c.patch(Vector2(49, 34), Vector2(4, 5), cream)
		c.p().poly(PackedVector2Array([Vector2(28, 19), Vector2(30, 8), Vector2(40, 6), Vector2(46, 11), Vector2(40, 10),
			Vector2(37, 14), Vector2(40, 18)]), crest)
		return
	# Paddle tail behind.
	c.p().capsule(Vector2(38, 54), Vector2(53, 52), 4.0, deep, 6.0)
	c.p().poly(PackedVector2Array([Vector2(53, 48), Vector2(62, 42), Vector2(60, 50), Vector2(63, 58), Vector2(53, 56)]), deep)
	c.p().ellipse(Vector2(19.5, 18), Vector2(2.4, 2.2), fur)
	c.p().ellipse(Vector2(39.5, 18), Vector2(2.4, 2.2), fur)
	c.p().ellipse(Vector2(30, 43), Vector2(13, 15), fur)
	c.patch(Vector2(28, 47), Vector2(8, 11), cream)
	c.p().ellipse(Vector2(23, 59), Vector2(5, 2.6), deep)
	c.p().ellipse(Vector2(37, 59), Vector2(5, 2.6), deep)
	c.p().capsule(Vector2(19, 37), Vector2(15, 45), 3.2, fur)
	c.p().capsule(Vector2(41, 37), Vector2(45, 44), 3.2, fur)
	c.p().ellipse(Vector2(29.5, 24), Vector2(12, 10), fur)
	c.patch(Vector2(28.5, 28), Vector2(8, 5), cream)
	c.p().poly(PackedVector2Array([Vector2(24, 16), Vector2(26, 7), Vector2(35, 4), Vector2(41, 9), Vector2(35, 8),
		Vector2(32, 12), Vector2(35, 16)]), crest)
	c.eye(Vector2(24, 22.5), 2.4)
	c.eye(Vector2(34, 22.5), 2.4)
	c.dot(Vector2(28.5, 26.5), 1.4, nose)
	c.line(Vector2(27, 29), Vector2(30, 29), nose)
	c.line(Vector2(21, 27), Vector2(16, 26), nose)
	c.line(Vector2(21, 28.5), Vector2(16, 29.5), nose)
	c.line(Vector2(36, 27), Vector2(41, 26), nose)
	c.line(Vector2(36, 28.5), Vector2(41, 29.5), nose)


## Early bird: a plump sparrow with a rust cap, cream breast and a fanned tail.
func _peckit(c: Canvas, view: View) -> void:
	var body := c.ramp(Color("b98552"))
	var cream := c.ramp(Color("f4e2bc"))
	var wing := c.ramp(Color("80522f"))
	var cap := c.ramp(Color("c4442e"))
	var beak := c.ramp(Color("f2b630"))
	var feet := c.ramp(Color("e08a3a"))
	if view == View.BACK:
		c.p().poly(PackedVector2Array([Vector2(22, 58), Vector2(40, 58), Vector2(46, 64), Vector2(16, 64)]), wing)
		c.p().ellipse(Vector2(31, 50), Vector2(20, 16), body)
		c.p().oval(Vector2(13, 50), Vector2(7, 13), 15, wing)
		c.p().oval(Vector2(49, 50), Vector2(7, 13), -15, wing)
		for x in [9.0, 13.0, 45.0, 49.0]:
			c.line(Vector2(x, 54), Vector2(x, 60), c.ramps[wing][3])
		c.p().poly(PackedVector2Array([Vector2(46, 26), Vector2(54, 28), Vector2(46, 31)]), beak)
		c.p().ellipse(Vector2(34, 27), Vector2(14, 12), body)
		c.patch(Vector2(33, 21), Vector2(13, 7), cap)
		c.patch(Vector2(46, 31), Vector2(3, 3), cream)
		c.p().poly(PackedVector2Array([Vector2(30, 16), Vector2(28, 10), Vector2(34, 14)]), cap)
		return
	c.p().capsule(Vector2(28, 50), Vector2(27, 58), 1.2, feet)
	c.p().capsule(Vector2(36, 50), Vector2(37, 58), 1.2, feet)
	c.p().poly(PackedVector2Array([Vector2(42, 42), Vector2(58, 30), Vector2(61, 36), Vector2(57, 38), Vector2(60, 43), Vector2(46, 48)]), wing)
	c.p().ellipse(Vector2(32, 39), Vector2(16, 14), body)
	c.patch(Vector2(28, 45), Vector2(10, 8), cream)
	c.p().oval(Vector2(41, 40), Vector2(7, 10), -20, wing)
	c.line(Vector2(41, 46), Vector2(44, 50), c.ramps[wing][3])
	c.line(Vector2(38, 47), Vector2(40, 51), c.ramps[wing][3])
	c.p().ellipse(Vector2(26, 25), Vector2(11, 10), body)
	c.patch(Vector2(27, 18), Vector2(10, 5.5), cap)
	c.patch(Vector2(19, 28), Vector2(4, 3.5), cream, 1)
	c.patch(Vector2(31, 28), Vector2(4, 3.5), cream, 1)
	c.p().poly(PackedVector2Array([Vector2(25, 11), Vector2(22, 5), Vector2(28, 9)]), cap)
	c.p().poly(PackedVector2Array([Vector2(21.5, 26), Vector2(27, 26), Vector2(23, 31)]), beak)
	c.eye(Vector2(20, 23), 2.4)
	c.eye(Vector2(29, 23), 2.4)
	c.line(Vector2(25, 58), Vector2(30, 58), c.ramps[feet][3])
	c.line(Vector2(34, 58), Vector2(39, 58), c.ramps[feet][3])


## Early rodent: a brown mouse with round ears, buck teeth and a long thin tail.
func _nibblet(c: Canvas, view: View) -> void:
	var fur := c.ramp(Color("a08268"))
	var cream := c.ramp(Color("eee2cc"))
	var pink := c.ramp(Color("f0a2a8"))
	var tooth := c.ramp(Color("fcfcf4"))
	var nose := Color("3a2228")
	if view == View.BACK:
		c.p().capsule(Vector2(26, 62), Vector2(10, 58), 2.0, pink)
		c.p().capsule(Vector2(10, 58), Vector2(5, 46), 2.0, pink)
		c.p().capsule(Vector2(5, 46), Vector2(9, 37), 2.0, pink)
		c.p().ellipse(Vector2(17, 15), Vector2(9, 9), fur)
		c.p().ellipse(Vector2(48, 15), Vector2(9, 9), fur)
		c.p().ellipse(Vector2(31, 53), Vector2(20, 15), fur)
		c.ellipse(Vector2(33, 29), Vector2(15, 12.5), fur)
		c.patch(Vector2(48, 35), Vector2(4, 4), cream)
		c.patch(Vector2(33, 41), Vector2(7, 3), cream)
		return
	c.p().capsule(Vector2(42, 55), Vector2(52, 52), 1.3, pink)
	c.p().capsule(Vector2(52, 52), Vector2(57, 42), 1.3, pink)
	c.p().capsule(Vector2(57, 42), Vector2(53, 34), 1.3, pink, 1.0)
	c.p().ellipse(Vector2(34, 45), Vector2(13, 12.5), fur)
	c.patch(Vector2(31, 49), Vector2(8, 8), cream)
	c.p().ellipse(Vector2(26, 58), Vector2(4.5, 2.2), pink)
	c.p().ellipse(Vector2(40, 58), Vector2(4.5, 2.2), pink)
	c.p().ellipse(Vector2(25, 46), Vector2(2.6, 2.4), pink)
	c.p().ellipse(Vector2(36, 47), Vector2(2.6, 2.4), pink)
	c.p().ellipse(Vector2(15, 18), Vector2(7, 7), fur)
	c.patch(Vector2(15, 18.5), Vector2(4.2, 4.2), pink)
	c.p().ellipse(Vector2(41, 17), Vector2(7, 7), fur)
	c.patch(Vector2(41, 17.5), Vector2(4.2, 4.2), pink)
	c.p().ellipse(Vector2(28, 29), Vector2(12, 10.5), fur)
	c.patch(Vector2(27, 33.5), Vector2(7, 4.2), cream, 1)
	c.p().poly(PackedVector2Array([Vector2(25.5, 35.5), Vector2(29.5, 35.5), Vector2(29.5, 39.5), Vector2(25.5, 39.5)]), tooth, 0.1)
	c.line(Vector2(27.5, 36), Vector2(27.5, 39), c.ramps[tooth][4])
	c.eye(Vector2(23, 27), 2.5)
	c.eye(Vector2(32.5, 27), 2.5)
	c.dot(Vector2(27.5, 32), 1.2, Color("d0606e"))
	c.line(Vector2(25.5, 34.5), Vector2(29.5, 34.5), nose)
	c.line(Vector2(21, 32), Vector2(15, 31), nose)
	c.line(Vector2(21, 33.5), Vector2(15, 35), nose)
	c.line(Vector2(34, 32), Vector2(40, 31), nose)
	c.line(Vector2(34, 33.5), Vector2(40, 35), nose)


## Caterpillar: a lime larva rearing up in an S, blue dots on each segment, orange feelers.
func _squirmle(c: Canvas, view: View) -> void:
	var body := c.ramp(Color("b0d24a"))
	var head := c.ramp(Color("c6e06a"))
	var spot := c.ramp(Color("3a9cc0"))
	var feeler := c.ramp(Color("ef8a36"))
	var foot := c.ramp(Color("6c8c2c"))
	if view == View.BACK:
		var back_segs: Array[Vector3] = [Vector3(14, 62, 11), Vector3(22, 52, 12), Vector3(32, 44, 12)]
		for s in back_segs:
			c.p().ellipse(Vector2(s.x, s.y), Vector2(s.z, s.z * 0.85), body)
			c.patch(Vector2(s.x - s.z * 0.2, s.y - s.z * 0.35), Vector2(s.z * 0.28, s.z * 0.24), spot)
			c.patch(Vector2(s.x + s.z * 0.45, s.y - s.z * 0.25), Vector2(s.z * 0.22, s.z * 0.2), spot)
		c.p().capsule(Vector2(30, 18), Vector2(24, 6), 1.8, feeler)
		c.p().ellipse(Vector2(24, 5), Vector2(3, 3), feeler)
		c.p().capsule(Vector2(44, 18), Vector2(50, 6), 1.8, feeler)
		c.p().ellipse(Vector2(50, 5), Vector2(3, 3), feeler)
		c.p().ellipse(Vector2(38, 27), Vector2(14, 12), head)
		return
	var segs: Array[Vector3] = [Vector3(50, 56, 5.5), Vector3(42, 55, 6.5), Vector3(34, 51, 7.2), Vector3(29, 43, 7.2), Vector3(27, 35, 6.5)]
	for s in segs:
		c.p().ellipse(Vector2(s.x - 1, s.y + s.z * 0.8), Vector2(1.6, 1.4), foot)
	for s in segs:
		c.p().ellipse(Vector2(s.x, s.y), Vector2(s.z, s.z * 0.9), body)
		c.patch(Vector2(s.x - s.z * 0.15, s.y - s.z * 0.4), Vector2(s.z * 0.3, s.z * 0.25), spot)
	c.p().capsule(Vector2(19, 17), Vector2(14, 8), 1.4, feeler)
	c.p().ellipse(Vector2(13.5, 7), Vector2(2.4, 2.4), feeler)
	c.p().capsule(Vector2(29, 16), Vector2(33, 7), 1.4, feeler)
	c.p().ellipse(Vector2(33.5, 6), Vector2(2.4, 2.4), feeler)
	c.p().ellipse(Vector2(24, 24), Vector2(11, 10), head)
	c.eye(Vector2(19.5, 23), 2.6)
	c.eye(Vector2(28.5, 23), 2.6)
	c.lid(Vector2(21.5, 28), Vector2(26.5, 28), 1.5)
	c.patch(Vector2(16, 27), Vector2(1.8, 1.2), feeler)
	c.patch(Vector2(32, 27), Vector2(1.8, 1.2), feeler)


## Night moth: indigo wings with pale crescent-moon spots and violet tips, a fluffy collar,
## feathery feelers and sleepy half-shut eyes.
func _dozemoth(c: Canvas, view: View) -> void:
	var wing := c.ramp(Color("4b4fa6"))
	var low := c.ramp(Color("3a3c8a"))
	var moon := c.ramp(Color("f0dc78"))
	var tip := c.ramp(Color("a452bc"))
	var body := c.ramp(Color("6a5a8a"))
	var collar := c.ramp(Color("e6dcc4"))
	var head := c.ramp(Color("8a7ab0"))
	var feeler := c.ramp(Color("c8b8e0"))
	var back := view == View.BACK
	var k := 1.0
	var mid := Vector2(32, 34) if not back else Vector2(32, 46)
	# Wings: lower pair, then upper pair, mirrored about the body.
	for sx in [-1.0, 1.0]:
		c.p().oval(mid + Vector2(sx * 13, 10) * k, Vector2(10, 7) * k, sx * -35, low)
		c.patch(mid + Vector2(sx * 19, 14) * k, Vector2(4, 3) * k, tip)
	for sx in [-1.0, 1.0]:
		c.p().oval(mid + Vector2(sx * 16, -6) * k, Vector2(15, 9.5) * k, sx * 25, wing)
		c.patch(mid + Vector2(sx * 28, -13) * k, Vector2(5, 4.5) * k, tip, 0, sx * 25)
		c.patch(mid + Vector2(sx * 17, -6) * k, Vector2(4.2, 4.2) * k, moon)
		c.patch(mid + Vector2(sx * 15.4, -7.4) * k, Vector2(3.6, 3.6) * k, wing)
	c.p().ellipse(mid + Vector2(0, 8) * k, Vector2(6, 11) * k, body)
	for i in 3:
		c.line(mid + Vector2(-4, 8 + i * 4) * k, mid + Vector2(4, 8 + i * 4) * k, c.ramps[body][3])
	for fx in [-6.0, -2.0, 2.0, 6.0]:
		c.p().ellipse(mid + Vector2(fx, -2) * k, Vector2(3.6, 3.2) * k, collar)
	var hc := mid + Vector2(0, -9) * k
	for sx in [-1.0, 1.0]:
		c.p().capsule(hc + Vector2(sx * 3, -5) * k, hc + Vector2(sx * 9, -17) * k, 1.0, feeler)
		c.p().oval(hc + Vector2(sx * 10, -18) * k, Vector2(4, 2) * k, sx * 50, feeler)
	c.p().ellipse(hc, Vector2(8, 7) * k, head)
	if back:
		return
	# Sleepy eyes: dark ovals with the top half hidden under a heavy lid.
	for sx in [-1.0, 1.0]:
		var e := hc + Vector2(sx * 3.6, 0.6)
		c.eye(e, 2.4, false)
		c.line(e + Vector2(-2.4, -1.2), e + Vector2(2.4, -1.2), c.ramps[head][2])
		c.line(e + Vector2(-2.4, -0.4), e + Vector2(2.4, -0.4), EYE_DARK)
		c.dot(e + Vector2(-0.8, 1.0), 0.5, EYE_SHINE)


## Round hedgehog: a puffball of swept-back brown quills, a cream face and a pointed pink-nosed snout.
func _puffhog(c: Canvas, view: View) -> void:
	var quill := c.ramp(Color("8a5e40"))
	var tipc := c.ramp(Color("d8b48a"))
	var face := c.ramp(Color("f2dcbc"))
	var pink := c.ramp(Color("e88a96"))
	var back := view == View.BACK
	var mid := Vector2(35, 40) if not back else Vector2(32, 50)
	var r := 15.5 if not back else 21.0
	if not back:
		c.p().ellipse(Vector2(27, 56), Vector2(4, 2.4), face)
		c.p().ellipse(Vector2(41, 56), Vector2(4, 2.4), face)
	# Quills: spikes swept back (clockwise) over the top and the back, then the round body.
	var from := -200.0 if not back else -195.0
	var to := 70.0 if not back else 15.0
	var spikes := PackedVector2Array([mid])
	var a := from
	while a <= to:
		var rad := deg_to_rad(a)
		spikes.append(mid + Vector2.from_angle(rad) * r * 0.9)
		spikes.append(mid + Vector2.from_angle(rad + deg_to_rad(16)) * r * 1.42)
		a += 20.0
	spikes.append(mid + Vector2.from_angle(deg_to_rad(to + 10)) * r * 0.9)
	c.p().poly(spikes, quill, 0.9)
	var tips := spikes.duplicate()
	for i in range(1, tips.size()):
		if i % 2 == 0:
			c.dot(tips[i] + (mid - tips[i]).normalized() * 1.6, 0.6, c.ramps[tipc][1])
	c.p().ellipse(mid, Vector2(r, r * 0.95), quill)
	for i in 6:
		var t := deg_to_rad(-150 + i * 30)
		c.line(mid + Vector2.from_angle(t) * r * 0.45, mid + Vector2.from_angle(t + 0.25) * r * 0.85, c.ramps[quill][3])
	if back:
		c.patch(mid + Vector2(r * 0.9, 6), Vector2(4, 7), face)
		c.p().ellipse(mid + Vector2(r + 2, 8), Vector2(3.5, 3), face)
		return
	c.p().ellipse(Vector2(25, 31.5), Vector2(2.6, 2.6), face)
	c.p().ellipse(Vector2(26, 44), Vector2(11, 9.5), face)
	c.p().ellipse(Vector2(16.5, 47), Vector2(5, 3.4), face)
	c.p().ellipse(Vector2(12, 46.5), Vector2(1.8, 1.6), pink)
	c.eye(Vector2(21.5, 42), 2.3)
	c.eye(Vector2(29.5, 42), 2.3)
	c.patch(Vector2(30, 47.5), Vector2(2.4, 1.4), pink, 1)
	c.line(Vector2(15, 50), Vector2(18, 50.5), c.ramps[face][4])


## Rare spark critter: a teal jerboa with tall pointed ears, big hind feet and a long tail that ends
## in a glowing yellow orb. Its yellow markings are a zigzag stripe and a star on its brow.
func _zaplet(c: Canvas, view: View) -> void:
	var fur := c.ramp(Color("3e9098"))
	var cream := c.ramp(Color("f4f0dc"))
	var spark := c.ramp(Color("ffd23a"))
	var glow := c.ramp(Color("fff6b0"))
	var nose := Color("23203a")
	if view == View.BACK:
		c.p().capsule(Vector2(22, 62), Vector2(10, 50), 1.8, fur)
		c.p().capsule(Vector2(10, 50), Vector2(8, 30), 1.8, fur)
		c.p().ellipse(Vector2(8, 24), Vector2(6, 6), spark)
		c.patch(Vector2(7, 23), Vector2(3, 3), glow)
		c.p().ellipse(Vector2(32, 56), Vector2(17, 13), fur)
		c.patch_poly(PackedVector2Array([Vector2(30, 44), Vector2(36, 50), Vector2(30, 54), Vector2(36, 60), Vector2(34, 64),
			Vector2(27, 60), Vector2(33, 54), Vector2(27, 50)]), spark)
		c.p().oval(Vector2(21, 13), Vector2(5, 14), -16, fur)
		c.p().oval(Vector2(45, 13), Vector2(5, 14), 16, fur)
		c.p().ellipse(Vector2(33, 32), Vector2(14, 12), fur)
		c.patch(Vector2(46, 37), Vector2(3.5, 4), cream)
		_sparks(c, Vector2(8, 24), 9.0, spark)
		return
	c.p().capsule(Vector2(40, 53), Vector2(52, 49), 1.3, fur)
	c.p().capsule(Vector2(52, 49), Vector2(56, 33), 1.3, fur)
	c.p().ellipse(Vector2(56, 27), Vector2(4.6, 4.6), spark)
	c.patch(Vector2(55.2, 26), Vector2(2.2, 2.2), glow)
	c.p().ellipse(Vector2(24, 58), Vector2(6.5, 2.4), fur)
	c.p().ellipse(Vector2(40, 58), Vector2(6.5, 2.4), fur)
	c.p().ellipse(Vector2(32, 47), Vector2(9, 10), fur)
	c.patch(Vector2(31, 50), Vector2(5, 6.5), cream)
	c.p().capsule(Vector2(26, 45), Vector2(24, 50), 1.8, fur)
	c.p().capsule(Vector2(37, 45), Vector2(39, 50), 1.8, fur)
	c.p().oval(Vector2(20, 13), Vector2(4.2, 11), -16, fur)
	c.patch(Vector2(20.3, 14), Vector2(2.2, 8), spark, 0, -16)
	c.p().oval(Vector2(40, 12), Vector2(4.2, 11), 16, fur)
	c.patch(Vector2(39.7, 13), Vector2(2.2, 8), spark, 0, 16)
	c.p().ellipse(Vector2(30, 31), Vector2(11, 9.5), fur)
	c.patch(Vector2(29, 35.5), Vector2(6, 3.6), cream, 1)
	c.patch_poly(PackedVector2Array([Vector2(30, 21.5), Vector2(31.3, 24), Vector2(33.5, 24.5), Vector2(31.3, 25.5),
		Vector2(30, 28), Vector2(28.7, 25.5), Vector2(26.5, 24.5), Vector2(28.7, 24)]), spark)
	c.eye(Vector2(25, 30), 2.6)
	c.eye(Vector2(34.5, 30), 2.6)
	c.dot(Vector2(29.5, 34), 0.9, nose)
	c.lid(Vector2(28, 36), Vector2(31, 36), 0.6)
	_sparks(c, Vector2(56, 27), 6.0, spark)


## Short spark ticks around a glowing point.
func _sparks(c: Canvas, at: Vector2, reach: float, m: int) -> void:
	for a in [-150.0, -90.0, -30.0, 30.0]:
		var d := Vector2.from_angle(deg_to_rad(a))
		c.line(at + d * reach, at + d * (reach + 2.5), c.ramps[m][1])
