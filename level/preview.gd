## Captures pictures of the level into user://level_previews/ so it can be looked at without playing.
##   powershell -File .claude/scripts/play.ps1 -Scene res://level/test_main.tscn -Scenario res://level/preview.gd -Seconds 60
## With a real renderer it saves top-down and first-person camera shots. Headless runs use the dummy
## renderer, which draws nothing, so there it saves floor plans instead: one per storey, traced with
## physics rays from above (walls, floors, furniture by height), marked with the spots, the
## extraction point, doors, lamps, monster spots, the truck and the navmesh.
extends Scenario

const OUT_DIR := "user://level_previews"
## Plan resolution in pixels per metre.
const PX_PER_M := 8.0
## Area of the plans: x and z from, x and z to.
const AREA := Rect2(-27, -18, 58, 60)
## Storeys: label, height the rays start from (just under that storey's ceiling), floor height.
const STOREYS := [["ground", 3.5, 0.0], ["upper", 7.5, 4.0]]
## Camera shots for a real renderer: label, position, point looked at.
const SHOTS := [
	["top_down", Vector3(2, 70, 11), Vector3(2, 0, 10.9)],
	["fp_truck_to_entrance", Vector3(0, 1.7, 26), Vector3(0, 1.5, 15)],
	["fp_lobby", Vector3(6, 1.7, 17), Vector3(-4, 2.5, 3)],
	["fp_dining", Vector3(-11, 1.7, 12), Vector3(-22, 1.0, 10)],
	["fp_corridor", Vector3(-8, 1.7, -2), Vector3(9, 1.5, -2)],
	["fp_ballroom", Vector3(11.5, 1.7, -2.5), Vector3(22, 1.0, -8)],
	["fp_mezzanine", Vector3(-7, 5.7, 3), Vector3(5, 2.0, 14)],
]


func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	await frames(10)
	if _renderer_draws():
		await _camera_shots()
	else:
		Log.info("preview", "renderer is %s: no camera shots, writing floor plans instead" % RenderingServer.get_current_rendering_method())
	for s in STOREYS:
		_plan(s[0], s[1], s[2])
	Log.info("preview", "pictures in %s" % ProjectSettings.globalize_path(OUT_DIR))


func _renderer_draws() -> bool:
	return DisplayServer.get_name() != "headless" and RenderingServer.get_rendering_device() != null


func _camera_shots() -> void:
	var cam := Camera3D.new()
	cam.far = 200.0
	level().add_child(cam)
	cam.make_current()
	for s in SHOTS:
		cam.position = s[1]
		var up := Vector3.FORWARD if s[0] == "top_down" else Vector3.UP
		# The top-down shot looks in through the roofs.
		var ceilings := level().get_node_or_null(^"Ceilings") as Node3D
		if ceilings != null:
			ceilings.visible = s[0] != "top_down"
		cam.look_at(s[2], up)
		await frames(8)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "%s/%s.png" % [OUT_DIR, s[0]]
		img.save_png(path)
		Log.info("preview", "saved %s" % path)
	cam.queue_free()
	player().camera.make_current()


func _plan(label: String, from_y: float, floor_y: float) -> void:
	var w := int(AREA.size.x * PX_PER_M)
	var h := int(AREA.size.y * PX_PER_M)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var space := player().get_world_3d().direct_space_state
	for py in h:
		for px in w:
			var p := _world(px, py)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x, from_y, p.y), Vector3(p.x, floor_y - 0.5, p.y), Layers.WORLD)
			ray.hit_from_inside = true
			var hit := space.intersect_ray(ray)
			img.set_pixel(px, py, _shade(hit, floor_y))
	_mark_navmesh(img, floor_y)
	for n in get_tree().get_nodes_in_group(&"doors"):
		_mark(img, (n as Node3D).global_position, floor_y, Color(0.9, 0.9, 0.9), 2)
	for n in get_tree().get_nodes_in_group(&"level_lights"):
		var lamp := n as Lamp
		_mark(img, lamp.global_position, floor_y, lamp.light_color, 3, 3.6)
	var spot_colors := [Color(1, 0.95, 0.3), Color(1, 0.6, 0.1), Color(1, 0.2, 0.8)]
	for n in get_tree().get_nodes_in_group(&"valuable_spot"):
		var spot := n as ValuableSpot
		_mark(img, spot.global_position, floor_y, spot_colors[mini(spot.size, 2)], 1)
	for n in get_tree().get_nodes_in_group(&"monster_spot"):
		_mark(img, (n as Node3D).global_position, floor_y, Color(1, 0.1, 0.1), 4)
	for n in level().extraction_points():
		_mark(img, (n as Node3D).global_position, floor_y, Color(0.2, 0.6, 1.0), 12)
	var truck := level().truck()
	if floor_y == 0.0 and truck != null:
		_mark(img, truck.global_position, floor_y, Color(0.3, 0.9, 0.4), 10)
	var path := "%s/plan_%s.png" % [OUT_DIR, label]
	img.save_png(path)
	Log.info("preview", "saved %s (%dx%d px, %.0f px/m): grey = walls by height, navmesh tinted green, yellow/orange/pink = tiny/small/medium spots, red = monster spots, blue = extraction, white = doors, dots = lamps" % [path, w, h, PX_PER_M])


func _world(px: int, py: int) -> Vector2:
	return Vector2(AREA.position.x + (px + 0.5) / PX_PER_M, AREA.position.y + (py + 0.5) / PX_PER_M)


func _pixel(at: Vector3) -> Vector2i:
	return Vector2i(int((at.x - AREA.position.x) * PX_PER_M), int((at.z - AREA.position.y) * PX_PER_M))


## Floors are dark, furniture lighter by height, walls (anything reaching the ray start) brightest.
func _shade(hit: Dictionary, floor_y: float) -> Color:
	if hit.is_empty():
		return Color(0.02, 0.02, 0.04)
	var rise := (hit.position as Vector3).y - floor_y
	if rise < -0.3:
		return Color(0.05, 0.05, 0.08)
	var t := clampf(rise / 3.0, 0.0, 1.0)
	return Color(0.12, 0.12, 0.14).lerp(Color(0.85, 0.82, 0.75), t)


func _mark_navmesh(img: Image, floor_y: float) -> void:
	var map := player().get_world_3d().navigation_map
	for py in range(0, img.get_height(), 2):
		for px in range(0, img.get_width(), 2):
			var p := _world(px, py)
			var probe := Vector3(p.x, floor_y + 0.3, p.y)
			var c := NavigationServer3D.map_get_closest_point(map, probe)
			if Vector2(c.x - probe.x, c.z - probe.z).length() < 0.1 and absf(c.y - floor_y) < 0.8:
				img.set_pixel(px, py, img.get_pixel(px, py).lerp(Color(0.2, 0.7, 0.3), 0.5))


func _mark(img: Image, at: Vector3, floor_y: float, color: Color, radius: int, below: float = 0.5) -> void:
	# Only marks what belongs to this storey.
	if at.y < floor_y - 0.5 or at.y > floor_y + below + 3.4:
		return
	var c := _pixel(at)
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var q := c + Vector2i(dx, dy)
			if q.x >= 0 and q.y >= 0 and q.x < img.get_width() and q.y < img.get_height() and dx * dx + dy * dy <= radius * radius:
				img.set_pixel(q.x, q.y, color)
