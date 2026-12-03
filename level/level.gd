class_name Level
extends Node2D
## Builds a level from a text map. One character is one 16x16 tile:
##   .  empty           #  ground          X  stone block      P  pillar
##   B  brick           ?  gem block        M  power block (a sprout grows out)
##   o  floating gem    E  beetle walker    S  hero start
##   F  goal pole (on a stone base)         C  fort (bottom-left corner)

const TILE := 16
const POLE_HEIGHT := 9 * TILE

var width_px: float = 0.0
var height_px: float = 0.0
var start_position: Vector2 = Vector2.ZERO
var pole: GoalPole
var fort: Fort


func build(path: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("[level] map %s is missing or empty" % path)
		return
	var rows := text.replace("\r", "").split("\n", false)
	var columns := 0
	for row in rows:
		columns = maxi(columns, row.length())
	width_px = columns * TILE
	height_px = rows.size() * TILE

	var terrain := Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.setup(rows)

	var counts := {}
	for y in rows.size():
		for x in rows[y].length():
			var ch := rows[y][x]
			if _place(ch, x, y):
				counts[ch] = counts.get(ch, 0) + 1
	if pole == null:
		push_error("[level] map %s has no goal pole (F)" % path)
	if fort == null:
		push_error("[level] map %s has no fort (C)" % path)
	Log.info("level", "built %s: %d x %d tiles, pieces %s" % [path, columns, rows.size(), counts])


func _place(ch: String, x: int, y: int) -> bool:
	var center := Vector2((x + 0.5) * TILE, (y + 0.5) * TILE)
	var feet := Vector2((x + 0.5) * TILE, (y + 1) * TILE)
	match ch:
		"B":
			_add_block(Block.Kind.BRICK, center)
		"?":
			_add_block(Block.Kind.GEM, center)
		"M":
			_add_block(Block.Kind.POWER, center)
		"o":
			var gem := Gem.new()
			gem.position = center
			add_child(gem)
		"E":
			var walker := Walker.new()
			walker.name = "Walker%d" % x
			walker.position = feet
			add_child(walker)
		"S":
			start_position = feet
		"F":
			pole = GoalPole.new()
			pole.name = "GoalPole"
			add_child(pole)
			pole.setup(Vector2(center.x, y * TILE), POLE_HEIGHT)
		"C":
			fort = Fort.new()
			fort.name = "Fort"
			fort.position = Vector2(x * TILE, (y + 1) * TILE)
			fort.z_index = -1
			add_child(fort)
		_:
			return false
	return true


func _add_block(kind: Block.Kind, center: Vector2) -> void:
	var block := Block.new(kind)
	block.position = center
	add_child(block)
