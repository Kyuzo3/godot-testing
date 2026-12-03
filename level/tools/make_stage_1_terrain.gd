## Builds Stage 1's ground once and saves it: a height-field mesh with vertex colours and its
## matching collision (a concave shape made from the same triangles).
## Run headless from the project folder, then commit the two .res files it writes:
##   godot --headless --path . --script res://level/tools/make_stage_1_terrain.gd
## Running it again overwrites the terrain. Props and markers in stage_1.tscn are not moved,
## so re-check their heights (and re-bake navigation with bake_navigation.gd) after changing the shape.
extends SceneTree

const MESH_PATH := "res://level/terrain/stage_1_terrain_mesh.res"
const SHAPE_PATH := "res://level/terrain/stage_1_terrain_shape.res"

## Half the width of the whole terrain, mountains included, in meters.
const HALF_SIZE := 250.0
## Distance between height samples in meters.
const STEP := 2.5
## Seed for the rolling noise. Change it for a different roll of the same layout.
const SEED := 7421

## The playable area ends where the mountain rim starts rising (superellipse distance, meters).
const RIM_START := 165.0
const RIM_END := 240.0
const RIM_HEIGHT := 55.0

## The open meadow where the hero lands: flat ground at height 0.
const MEADOW := Vector2(0, 122)
const MEADOW_RADIUS := 44.0
const MEADOW_FADE := 30.0

## Rounded hills: x, z, height, radius.
const HILLS: Array[Vector4] = [
	Vector4(58, 45, 8, 22), Vector4(-65, 72, 7, 20), Vector4(140, 75, 12, 28),
	Vector4(-28, -62, 6, 24), Vector4(150, -150, 11, 30), Vector4(-160, -60, 9, 25),
	Vector4(35, -18, 4, 30), Vector4(-150, -150, 10, 26), Vector4(20, -150, 6, 22),
]

## The ruin hollow: a sunken bowl with a flat floor.
const HOLLOW := Vector2(-105, -20)
const HOLLOW_DEPTH := -5.0
const HOLLOW_RADIUS := 32.0
const HOLLOW_FADE := 24.0

## The mesa: a raised table with cliff walls, a long ramp on its south-west side.
const MESA := Vector2(105, -95)
const MESA_RADIUS := 34.0
const MESA_HEIGHT := 15.0
const RAMP_FROM := Vector2(46, -38)
const RAMP_TO := Vector2(86, -80)
const RAMP_HALF_WIDTH := 5.5
## Fraction of the ramp at which it reaches the mesa top; the rest runs level into the mesa.
const RAMP_FULL_AT := 0.7

## The terraced shelf in the south-west: three 3 m steps the hero climbs by jumping.
const SHELF := Vector2(-128, 118)
const SHELF_RADII: Array[float] = [40.0, 28.0, 16.0]
const SHELF_STEP := 3.0

## Flat pads under arches, ruins and teleporter spots: x, z, radius.
const PADS: Array[Vector3] = [
	Vector3(10, 10, 18), Vector3(-42, -148, 16), Vector3(110, 115, 16),
	Vector3(-72, -138, 11), Vector3(145, 15, 11),
]

const GRASS_DARK := Color(0.24, 0.38, 0.16)
const GRASS_LIGHT := Color(0.46, 0.56, 0.24)
const GRASS_DRY := Color(0.6, 0.58, 0.32)
const MOSS := Color(0.2, 0.32, 0.18)
const ROCK := Color(0.42, 0.4, 0.37)
const ROCK_HIGH := Color(0.55, 0.56, 0.58)

var _low := FastNoiseLite.new()
var _mid := FastNoiseLite.new()
var _tint := FastNoiseLite.new()
var _rim := FastNoiseLite.new()


func _initialize() -> void:
	_setup_noise()
	var count := int(HALF_SIZE * 2.0 / STEP) + 1
	var heights := PackedFloat32Array()
	heights.resize(count * count)
	for j in count:
		for i in count:
			heights[j * count + i] = height(_coord(i), _coord(j))
	var mesh := _build_mesh(heights, count)
	var shape := mesh.create_trimesh_shape()
	var mesh_error := ResourceSaver.save(mesh, MESH_PATH, ResourceSaver.FLAG_COMPRESS)
	var shape_error := ResourceSaver.save(shape, SHAPE_PATH, ResourceSaver.FLAG_COMPRESS)
	print("[terrain] %d x %d samples, %.1f m apart: mesh %s (%s), shape %s (%s)" % [
		count, count, STEP, MESH_PATH, error_string(mesh_error), SHAPE_PATH, error_string(shape_error)])
	quit(0 if mesh_error == OK and shape_error == OK else 1)


func _setup_noise() -> void:
	_low.seed = SEED
	_low.frequency = 0.008
	_low.fractal_octaves = 2
	_mid.seed = SEED + 1
	_mid.frequency = 0.03
	_mid.fractal_octaves = 2
	_tint.seed = SEED + 2
	_tint.frequency = 0.02
	_rim.seed = SEED + 3
	_rim.frequency = 0.02


func _coord(index: int) -> float:
	return -HALF_SIZE + index * STEP


## Ground height at a point, before pads are applied.
func _base_height(p: Vector2) -> float:
	var h := _low.get_noise_2dv(p) * 6.0 + _mid.get_noise_2dv(p) * 1.0
	for hill in HILLS:
		var d2 := p.distance_squared_to(Vector2(hill.x, hill.y))
		h += hill.z * exp(-d2 / (2.0 * hill.w * hill.w))
	h = lerpf(h, HOLLOW_DEPTH, _disc(p, HOLLOW, HOLLOW_RADIUS, HOLLOW_FADE))
	h += _shelf(p)
	var mesa := _mesa(p)
	if mesa > 0.0:
		h = maxf(h, mesa)
	return h


func height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := _base_height(p)
	for pad in PADS:
		var centre := Vector2(pad.x, pad.y)
		h = lerpf(h, _base_height(centre), _disc(p, centre, pad.z, 10.0))
	h = lerpf(h, 0.0, _disc(p, MEADOW, MEADOW_RADIUS, MEADOW_FADE))
	h += _rim_height(p)
	return h


## 1 inside `radius`, fading to 0 over `fade` meters.
func _disc(p: Vector2, centre: Vector2, radius: float, fade: float) -> float:
	return 1.0 - smoothstep(radius, radius + fade, p.distance_to(centre))


func _wobble(p: Vector2, centre: Vector2, amount: float) -> float:
	var angle := (p - centre).angle()
	return amount * (sin(angle * 3.0) + 0.5 * sin(angle * 7.0 + 1.3))


func _mesa(p: Vector2) -> float:
	var edge := MESA_RADIUS + _wobble(p, MESA, 3.0)
	var top := MESA_HEIGHT * (1.0 - smoothstep(edge, edge + 2.0, p.distance_to(MESA)))
	var axis := RAMP_TO - RAMP_FROM
	var t := clampf((p - RAMP_FROM).dot(axis) / axis.length_squared(), -1.0, 1.0)
	var side := p.distance_to(RAMP_FROM + axis * clampf(t, 0.0, 1.0))
	var ramp := 0.0
	if t > 0.0:
		ramp = MESA_HEIGHT * minf(t / RAMP_FULL_AT, 1.0) * (1.0 - smoothstep(RAMP_HALF_WIDTH, RAMP_HALF_WIDTH + 1.5, side))
	return maxf(top, ramp)


func _shelf(p: Vector2) -> float:
	var bonus := 0.0
	var d := p.distance_to(SHELF)
	for radius in SHELF_RADII:
		var edge := radius + _wobble(p, SHELF, 2.5)
		bonus += SHELF_STEP * (1.0 - smoothstep(edge, edge + 1.5, d))
	return bonus


func _rim_height(p: Vector2) -> float:
	var e := pow(pow(absf(p.x), 6.0) + pow(absf(p.y), 6.0), 1.0 / 6.0)
	var t := smoothstep(RIM_START, RIM_END, e)
	return pow(t, 1.3) * RIM_HEIGHT + _rim.get_noise_2dv(p) * 10.0 * smoothstep(RIM_START, RIM_START + 30.0, e)


func _build_mesh(heights: PackedFloat32Array, count: int) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(count * count)
	normals.resize(count * count)
	colors.resize(count * count)
	for j in count:
		for i in count:
			var h := heights[j * count + i]
			var left := heights[j * count + maxi(i - 1, 0)]
			var right := heights[j * count + mini(i + 1, count - 1)]
			var up := heights[maxi(j - 1, 0) * count + i]
			var down := heights[mini(j + 1, count - 1) * count + i]
			var normal := Vector3(left - right, 2.0 * STEP, up - down).normalized()
			var index := j * count + i
			vertices[index] = Vector3(_coord(i), h, _coord(j))
			normals[index] = normal
			colors[index] = _colour(Vector2(_coord(i), _coord(j)), h, normal)
	for j in count - 1:
		for i in count - 1:
			var a := j * count + i
			var b := a + 1
			var c := a + count
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _colour(p: Vector2, h: float, normal: Vector3) -> Color:
	var tint := _tint.get_noise_2dv(p) * 0.5 + 0.5
	var grass := GRASS_DARK.lerp(GRASS_LIGHT, tint)
	grass = grass.lerp(GRASS_DRY, smoothstep(0.7, 0.95, tint) * 0.6)
	grass = grass.lerp(MOSS, smoothstep(-2.0, -4.5, h) * 0.7)
	var slope := rad_to_deg(acos(clampf(normal.y, -1.0, 1.0)))
	var rock := ROCK.lerp(ROCK_HIGH, smoothstep(20.0, 45.0, h))
	return grass.lerp(rock, smoothstep(32.0, 42.0, slope))
