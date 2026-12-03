class_name Terrain
extends StaticBody2D
## All solid, unbreakable tiles of a level: ground, stone blocks and pillars.
## Neighbouring tiles in a row share one collision box.

const SOLID := "#XPF"

var _rows: PackedStringArray


func setup(rows: PackedStringArray) -> void:
	_rows = rows
	collision_layer = Layers.WORLD
	collision_mask = 0
	var boxes := 0
	for y in rows.size():
		var row := rows[y]
		var x := 0
		while x < row.length():
			if not _is_solid(x, y):
				x += 1
				continue
			var start := x
			while x < row.length() and _is_solid(x, y):
				x += 1
			var rect := RectangleShape2D.new()
			rect.size = Vector2((x - start) * Level.TILE, Level.TILE)
			var shape := CollisionShape2D.new()
			shape.shape = rect
			shape.position = Vector2((start + x) * 0.5 * Level.TILE, (y + 0.5) * Level.TILE)
			add_child(shape)
			boxes += 1
	Log.info("terrain", "built %d collision boxes from %d rows" % [boxes, rows.size()])
	queue_redraw()


func _tile(x: int, y: int) -> String:
	if y < 0 or y >= _rows.size() or x < 0 or x >= _rows[y].length():
		return " "
	return _rows[y][x]


func _is_solid(x: int, y: int) -> bool:
	return SOLID.contains(_tile(x, y))


func _draw() -> void:
	for y in _rows.size():
		for x in _rows[y].length():
			var r := Rect2(x * Level.TILE, y * Level.TILE, Level.TILE, Level.TILE)
			match _tile(x, y):
				"#":
					Tiles.draw_ground(self, r, _tile(x, y - 1) != "#", x * 31 + y * 17)
				"X", "F":
					Tiles.draw_stone(self, r)
				"P":
					Tiles.draw_pillar(self, r, _tile(x, y - 1) != "P")
