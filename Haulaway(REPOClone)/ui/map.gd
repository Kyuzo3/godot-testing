class_name HaulMap
extends Control
## The map, shown while `map` (Tab) is held (REFERENCE §5.2, §3.7): a top-down view of the level's
## walls and floors, discovered valuables (yellow; bigger dot for big ones), extraction points by
## state, the truck, the cart and the player arrow, with the objective and a found counter.
## The layout is read once from the level's box-shaped static bodies on the world layer.

@export_group("Look")
## Share of the screen height the map square takes.
@export_range(0.3, 1.0, 0.05) var screen_share: float = 0.8
## Metres of margin around the level.
@export_range(0.0, 20.0, 0.5) var margin_m: float = 2.0
## Boxes taller than this (metres) are drawn as walls, the rest as floor.
@export_range(0.1, 3.0, 0.05) var wall_min_height: float = 0.5
@export var back_color: Color = Color(0.03, 0.05, 0.04, 0.88)
@export var floor_color: Color = Color(0.12, 0.2, 0.14, 1)
@export var wall_color: Color = Color(0.35, 0.85, 0.45, 1)
@export var valuable_color: Color = Color(1, 0.85, 0.2, 1)
@export var player_color: Color = Color(1, 1, 1, 1)
@export var truck_color: Color = Color(0.75, 0.75, 0.8, 1)
@export var cart_color: Color = Color(0.5, 0.75, 1, 1)
## Extraction point colours: idle, active, counting down, done (REFERENCE §3.7).
@export var point_colors: Array[Color] = [Color(1, 0.5, 0.15), Color(0.25, 0.9, 1), Color(0.25, 0.9, 1), Color(0.9, 0.2, 0.2)]

## Opened by a scenario or another script, regardless of the key.
var forced_open: bool = false
## Each box: {center: Vector2, size: Vector2, yaw: float, wall: bool}.
var _boxes: Array[Dictionary] = []
var _bounds: Rect2
var _read: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Haul.level_started.connect(func(_r: LevelRules) -> void: _read = false)


func _process(_delta: float) -> void:
	var want := forced_open or Input.is_action_pressed(&"map")
	if want != visible:
		visible = want
		if want and not _read:
			_read_layout()
		Log.info("map", "%s%s" % ["opened" if want else "closed", "" if not want else ": %d boxes, %d valuables found" % [_boxes.size(), found_count()]])
	if visible:
		queue_redraw()


func found_count() -> int:
	var n := 0
	for v in Haul.valuables:
		if is_instance_valid(v) and v.discovered:
			n += 1
	return n


func _level_root() -> Node:
	var main := get_tree().current_scene as Main
	if main != null and main.level != null:
		return main.level
	return get_tree().current_scene


func _read_layout() -> void:
	_read = true
	_boxes.clear()
	var root := _level_root()
	if root == null:
		return
	var first := true
	for n in root.find_children("*", "CollisionShape3D", true, false):
		var shape_node := n as CollisionShape3D
		var body := shape_node.get_parent() as StaticBody3D
		var box := shape_node.shape as BoxShape3D
		if body == null or box == null or (body.collision_layer & Layers.WORLD) == 0:
			continue
		var xf := shape_node.global_transform
		var size3 := xf.basis.get_scale() * box.size
		var x_axis := xf.basis.x.normalized()
		var entry := {
			"center": Vector2(xf.origin.x, xf.origin.z),
			"size": Vector2(size3.x, size3.z),
			"yaw": atan2(x_axis.z, x_axis.x),
			"wall": size3.y > wall_min_height,
		}
		_boxes.append(entry)
		# Axis-aligned extent of the turned box on the floor plane.
		var c := cos(entry.yaw)
		var s := sin(entry.yaw)
		var half := Vector2(absf(c) * size3.x + absf(s) * size3.z, absf(s) * size3.x + absf(c) * size3.z) / 2.0
		var r := Rect2(entry.center - half, half * 2.0)
		_bounds = r if first else _bounds.merge(r)
		first = false
	_boxes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return not a.wall and b.wall)
	if first:
		_bounds = Rect2(-15, -15, 30, 30)
	_bounds = _bounds.grow(margin_m)
	Log.info("map", "layout read: %d boxes, %.0f x %.0f m" % [_boxes.size(), _bounds.size.x, _bounds.size.y])


func _map_rect() -> Rect2:
	var side := size.y * screen_share
	return Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))


func _to_map(world: Vector2, area: Rect2) -> Vector2:
	var scale := minf(area.size.x / _bounds.size.x, area.size.y / _bounds.size.y)
	var offset := area.position + (area.size - _bounds.size * scale) / 2.0
	return offset + (world - _bounds.position) * scale


func _metres_to_px(area: Rect2) -> float:
	return minf(area.size.x / _bounds.size.x, area.size.y / _bounds.size.y)


func _draw() -> void:
	var area := _map_rect()
	draw_rect(area.grow(12), back_color)
	var px := _metres_to_px(area)
	for b in _boxes:
		_draw_box(b.center, b.size, b.yaw, wall_color if b.wall else floor_color, area, false)
	var truck := get_tree().get_first_node_in_group(&"truck") as Node3D
	if truck != null:
		_draw_box(_flat(truck.global_position), Vector2(3.2, 5.2), _yaw(truck), truck_color, area, true)
	for n in get_tree().get_nodes_in_group(&"extraction_point"):
		var point := n as ExtractionPoint
		var c: Color = point_colors[point.state] if point.state < point_colors.size() else Color.WHITE
		_draw_box(_flat(point.global_position), Vector2(3, 3), 0.0, Color(c, 0.35), area, false)
		_draw_box(_flat(point.global_position), Vector2(3, 3), 0.0, c, area, true)
	for n in get_tree().get_nodes_in_group(&"cart"):
		var cart := n as Node3D
		_draw_box(_flat(cart.global_position), Vector2(1.3, 0.9), _yaw(cart), cart_color, area, false)
	for v in Haul.valuables:
		if is_instance_valid(v) and v.discovered:
			var r := 0.35 if v.size <= Valuable.Size.MEDIUM else 0.7
			draw_circle(_to_map(_flat(v.global_position), area), maxf(r * px, 2.5), valuable_color)
	var p := get_tree().get_first_node_in_group(&"player") as Node3D
	if p != null:
		var at := _to_map(_flat(p.global_position), area)
		var fwd := -p.global_basis.z
		var dir := Vector2(fwd.x, fwd.z).normalized()
		var side := Vector2(-dir.y, dir.x)
		var s := maxf(0.6 * px, 7.0)
		draw_colored_polygon(PackedVector2Array([at + dir * s, at - dir * s * 0.6 + side * s * 0.6, at - dir * s * 0.6 - side * s * 0.6]), player_color)
	var font := get_theme_default_font()
	var hud := get_tree().get_first_node_in_group(&"hud") as Hud
	var objective := hud.objective_text() if hud != null else ""
	draw_string(font, area.position + Vector2(0, -20), objective, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
	draw_string(font, area.position + Vector2(0, area.size.y + 28), "Valuables found: %d / %d" % [found_count(), Haul.valuables.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, valuable_color)


func _draw_box(center: Vector2, size_m: Vector2, yaw: float, color: Color, area: Rect2, outline: bool) -> void:
	var half := size_m / 2.0
	var corners := PackedVector2Array()
	for c in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		corners.append(_to_map(center + (c as Vector2).rotated(yaw), area))
	if outline:
		corners.append(corners[0])
		draw_polyline(corners, color, 2.0, true)
	else:
		draw_colored_polygon(corners, color)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _yaw(n: Node3D) -> float:
	var x := n.global_basis.x
	return atan2(x.z, x.x)
