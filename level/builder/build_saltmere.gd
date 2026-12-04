## Builds level/saltmere_hotel.tscn, the Saltmere Hotel, from the pieces in level/pieces/, and bakes
## its navigation mesh into level/saltmere_hotel_navmesh.res.
## The scene it writes is a normal scene: after the first build, edit it in the editor.
##   godot --headless --path . res://level/builder/build_saltmere.tscn             builds only if the scene is missing
##   godot --headless --path . res://level/builder/build_saltmere.tscn -- --force  rebuilds it, LOSING manual edits
##   godot --headless --path . res://level/builder/build_saltmere.tscn -- --bake   re-bakes the navmesh of the scene as it is now
## Coordinates: metres, X east, Z south, Y up. The truck parks south of the entrance (z 20).
extends Node

const OUT := "res://level/saltmere_hotel.tscn"
const NAVMESH := "res://level/saltmere_hotel_navmesh.res"
const RULES := "res://level/saltmere_rules.tres"

const WALL_T := 0.3
const GROUND_H := 3.6
const UPPER_Y := 4.0
const DOOR_W := 1.5
const DOOR_H := 2.3

const TINY := 0
const SMALL := 1
const MEDIUM := 2

var pieces := {}
var mats := {}
var level_root: Level
var nav: NavigationRegion3D
var room: Node3D
var spot_counts := {}
var _names := {}


func _ready() -> void:
	# The tree is busy adding this node; build once it is idle.
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	if "--bake" in args:
		await _bake_existing()
		return
	if FileAccess.file_exists(OUT) and not "--force" in args:
		print("[builder] %s exists; not touching it (manual edits win). Use -- --force to rebuild or -- --bake to re-bake the navmesh." % OUT)
		get_tree().quit(0)
		return
	_load_pieces()
	_build()
	await _bake_and_save(level_root, true)


func _load_pieces() -> void:
	for p in ["wall", "floor_tile", "ceiling", "counter", "door_frame", "stairs", "table", "shelf", "bed",
			"wardrobe", "sofa", "piano", "stove", "lamp", "chair", "crate_prop", "suitcase", "bucket"]:
		pieces[p] = load("res://level/pieces/%s.tscn" % p)
	pieces["door"] = load("res://level/door.tscn")
	pieces["truck"] = load("res://extraction/truck.tscn")
	pieces["extraction"] = load("res://extraction/extraction_point.tscn")
	for m in ["plaster", "wallpaper", "wallpaper_red", "wood_floor", "carpet", "tile", "concrete", "asphalt",
			"dark_wood", "light_wood", "metal", "hedge"]:
		mats[m] = load("res://level/pieces/materials/%s.tres" % m)


# --- Tree helpers -----------------------------------------------------------------------------

func _add(parent: Node, node: Node, node_name: String) -> Node:
	var n := node_name
	if _names.has(n):
		_names[n] += 1
		n = "%s%d" % [node_name, _names[n]]
	else:
		_names[n] = 1
	node.name = n
	parent.add_child(node)
	node.owner = level_root
	return node


func _group(parent: Node, node_name: String) -> Node3D:
	var g := Node3D.new()
	return _add(parent, g, node_name) as Node3D


func _piece(kind: String, parent: Node, node_name: String, at: Vector3, yaw_deg: float = 0.0, props: Dictionary = {}) -> Node3D:
	# GEN_EDIT_STATE_INSTANCE lets pack() save only what differs from the piece.
	var n := (pieces[kind] as PackedScene).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE) as Node3D
	for k in props:
		n.set(k, props[k])
	n.position = at
	n.rotation_degrees.y = yaw_deg
	return _add(parent, n, node_name) as Node3D


func _room(node_name: String) -> void:
	room = _group(nav, node_name)


# --- Geometry -------------------------------------------------------------------------------

## Floor slab whose top is at `top` over the rectangle [x0, x1] × [z0, z1].
func _floor(node_name: String, x0: float, x1: float, z0: float, z1: float, top: float, mat: String, thick: float = 0.2) -> void:
	_piece("floor_tile", room, node_name, Vector3((x0 + x1) / 2.0, top - thick / 2.0, (z0 + z1) / 2.0), 0.0,
		{"size": Vector3(x1 - x0, thick, z1 - z0), "material": mats[mat]})


## Ceiling slab whose underside is at `y`. Ceilings stay out of the navmesh (no roof islands).
func _ceiling(parent: Node, node_name: String, x0: float, x1: float, z0: float, z1: float, y: float, mat: String = "plaster") -> void:
	_piece("ceiling", parent, node_name, Vector3((x0 + x1) / 2.0, y + 0.15, (z0 + z1) / 2.0), 0.0,
		{"size": Vector3(x1 - x0 + 0.3, 0.3, z1 - z0 + 0.3), "material": mats[mat]})


## A wall along X at z, from x0 to x1. `openings` holds [centre x, width, height] for each opening.
func _wall_x(node_name: String, z: float, x0: float, x1: float, y0: float, h: float, openings: Array = [], mat: String = "plaster", thick: float = WALL_T) -> void:
	_wall(node_name, Vector3(0, y0, z), x0, x1, false, h, openings, mat, thick)


## A wall along Z at x, from z0 to z1. `openings` holds [centre z, width, height].
func _wall_z(node_name: String, x: float, z0: float, z1: float, y0: float, h: float, openings: Array = [], mat: String = "plaster", thick: float = WALL_T) -> void:
	_wall(node_name, Vector3(x, y0, 0), z0, z1, true, h, openings, mat, thick)


func _wall(node_name: String, base: Vector3, a0: float, a1: float, along_z: bool, h: float, openings: Array, mat: String, thick: float) -> void:
	# Walls reach half a thickness past their ends so corners close.
	a0 -= thick / 2.0
	a1 += thick / 2.0
	var sorted := openings.duplicate()
	sorted.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	# One DoorFrame per opening; the wall is cut halfway between neighbouring openings.
	var cuts: Array[float] = [a0]
	for i in range(1, sorted.size()):
		cuts.append((sorted[i - 1][0] + sorted[i][0]) / 2.0)
	cuts.append(a1)
	if sorted.is_empty():
		var mid := (a0 + a1) / 2.0
		var at := Vector3(base.x, base.y + h / 2.0, mid) if along_z else Vector3(mid, base.y + h / 2.0, base.z)
		_piece("wall", room, node_name, at, 90.0 if along_z else 0.0,
			{"size": Vector3(a1 - a0, h, thick), "material": mats[mat]})
		return
	for i in sorted.size():
		var s0 := cuts[i]
		var s1 := cuts[i + 1]
		var mid := (s0 + s1) / 2.0
		var o: Array = sorted[i]
		# With a 90° turn the frame's local X runs along world -Z.
		var offset: float = (mid - o[0]) if along_z else (o[0] - mid)
		var at := Vector3(base.x, base.y, mid) if along_z else Vector3(mid, base.y, base.z)
		_piece("door_frame", room, node_name, at, 90.0 if along_z else 0.0, {
			"length": s1 - s0, "height": h, "thickness": thick, "opening_width": o[1],
			"opening_height": minf(o[2], h), "opening_offset": offset, "material": mats[mat]})


## A hinged door in an opening centred at `at` (floor height) of a wall along X, or along Z.
func _door(node_name: String, at: Vector3, along_z: bool) -> void:
	_piece("door", doors, node_name, at, 90.0 if along_z else 0.0)


# --- Content helpers ----------------------------------------------------------------------

var doors: Node3D
var props: Node3D
var lights: Node3D
var spots: Node3D
var monster_spots: Node3D
var ceilings: Node3D


func _spot(size: int, at: Vector3, label: String) -> void:
	var s := ValuableSpot.new()
	s.size = size as Valuable.Size
	s.position = at + Vector3(0, 0.02, 0)
	var size_name: String = ["Tiny", "Small", "Medium"][size]
	spot_counts[size_name] = spot_counts.get(size_name, 0) + 1
	_add(spots, s, "%s%s" % [label, size_name])


func _monster_spot(at: Vector3, label: String) -> void:
	var m := Marker3D.new()
	m.position = at
	m.add_to_group(&"monster_spot", true)
	_add(monster_spots, m, label)


func _lamp(at: Vector3, label: String, color: Color, energy: float, reach: float, flicker: bool = false, emergency: bool = false) -> void:
	_piece("lamp", lights, label, at, 0.0, {"light_color": color, "energy": energy, "light_range": reach,
		"flicker": flicker, "emergency": emergency})


func _prop(kind: String, at: Vector3, yaw: float, label: String) -> void:
	_piece(kind, props, label, at + Vector3(0, 0.02, 0), yaw)


## Spots on shelf boards. `local` holds [x along the shelf, board index].
func _shelf_spots(shelf: Shelf, list: Array, label: String) -> void:
	for e in list:
		var local := Vector3(e[1], shelf.board_height(e[2]), 0.05)
		_spot(e[0], shelf.global_transform * local if shelf.is_inside_tree() else shelf.transform * local, label)


const WARM := Color(1.0, 0.68, 0.4)
const DIM_WARM := Color(0.95, 0.6, 0.35)
const COLD := Color(0.7, 0.85, 1.0)
const SODIUM := Color(1.0, 0.55, 0.25)
const EXIT_GREEN := Color(0.3, 1.0, 0.45)
const EXIT_RED := Color(1.0, 0.2, 0.15)


# --- The hotel ------------------------------------------------------------------------------

func _build() -> void:
	level_root = Level.new()
	level_root.name = "SaltmereHotel"
	level_root.rules = load(RULES) as LevelRules
	level_root.bake_navigation_on_ready = false
	_environment()
	nav = NavigationRegion3D.new()
	_add(level_root, nav, "NavigationRegion3D")
	ceilings = _group(level_root, "Ceilings")
	doors = _group(level_root, "Doors")
	props = _group(level_root, "Props")
	lights = _group(level_root, "Lights")
	spots = _group(level_root, "ValuableSpots")
	monster_spots = _group(level_root, "MonsterSpots")
	_exterior()
	_lobby()
	_dining()
	_kitchen()
	_corridor()
	_laundry()
	_office()
	_ballroom()
	_upstairs()
	_ceilings()
	var point := _piece("extraction", level_root, "ExtractionBallroom", Vector3(19, 0, -5))
	point.rotation_degrees.y = 0.0
	var blackout := Node.new()
	blackout.set_script(load("res://level/blackout.gd"))
	_add(level_root, blackout, "Blackout")
	blackout.set("environment", level_root.get_node(^"WorldEnvironment"))
	print("[builder] spots: %s" % spot_counts)


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.016, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.18, 0.26)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.025
	env.volumetric_fog_albedo = Color(0.55, 0.6, 0.7)
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_ambient_inject = 0.15
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	_add(level_root, we, "WorldEnvironment")
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.light_energy = 0.18
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-38, 150, 0)
	_add(level_root, moon, "Moon")


func _exterior() -> void:
	_room("Exterior")
	_floor("Forecourt", -24, 28, 20, 40, 0.0, "asphalt")
	_floor("Garden", 10, 28, 8, 20, 0.0, "concrete")
	_wall_z("HedgeWest", -24.5, 20, 40, 0.0, 2.5, [], "hedge", 0.8)
	_wall_x("HedgeSouth", 40.4, -24, 28, 0.0, 2.5, [], "hedge", 0.8)
	_wall_z("HedgeEast", 28.4, 8, 40, 0.0, 2.5, [], "hedge", 0.8)
	_piece("wall", room, "LampPost", Vector3(-5, 2.2, 25), 0.0, {"size": Vector3(0.15, 4.4, 0.15), "material": mats["metal"]})
	_lamp(Vector3(-5, 4.4, 25), "StreetLamp", SODIUM, 2.5, 14.0)
	_lamp(Vector3(18, 3.0, 19), "GardenLamp", COLD, 0.8, 8.0, true)
	# The truck's floor is 0.2 m up and the player can't step; a short ramp leads into its open back.
	_piece("truck", level_root, "Truck", Vector3(0, 0, 30), 180.0)
	_piece("stairs", room, "TruckRamp", Vector3(0, 0, 26.3), 180.0, {"rise": 0.2, "run": 1.1, "width": 2.8, "steps": 1, "material": mats["metal"]})
	_prop("crate_prop", Vector3(5, 0, 24), 20.0, "Crate")
	_prop("crate_prop", Vector3(5.3, 0, 24.8), -10.0, "Crate")


func _lobby() -> void:
	_room("Lobby")
	_floor("Floor", -10, 10, 0, 20, 0.0, "tile")
	_wall_x("Facade", 20, -10, 10, 0.0, 8.0, [[0.0, 3.2, 3.2]], "wallpaper_red")
	_wall_z("WestWall", -10, 0, 20, 0.0, 8.0, [[12.0, 3.0, 3.0]], "wallpaper_red")
	_wall_z("EastWall", 10, 0, 20, 0.0, 8.0, [], "wallpaper_red")
	_wall_x("NorthWallLow", 0, -10, 10, 0.0, UPPER_Y, [[6.0, DOOR_W, DOOR_H]], "wallpaper_red")
	_wall_x("NorthWallHigh", 0, -10, 10, UPPER_Y, 4.0, [[-8.0, DOOR_W, DOOR_H]], "wallpaper_red")
	_door("DoorLobbyCorridor", Vector3(6, 0, 0), false)
	# Grand stair along the north wall up to the mezzanine.
	_piece("stairs", room, "GrandStairs", Vector3(2, 0, 1.2), 90.0, {"rise": UPPER_Y, "run": 8.0, "width": 2.0, "steps": 16})
	_floor("Mezzanine", -10, -6, 0, 4, UPPER_Y, "carpet", 0.4)
	_wall_x("MezzanineRail", 4, -10, -6, UPPER_Y, 1.0, [], "dark_wood", 0.1)
	_wall_z("MezzanineRailSide", -6, 2.3, 4, UPPER_Y, 1.0, [], "dark_wood", 0.1)
	var desk := _piece("counter", room, "ReceptionDesk", Vector3(3, 0.55, 7), 0.0, {"size": Vector3(4, 1.1, 0.7)})
	_spot(TINY, desk.position + Vector3(-1.2, 0.55, 0), "ReceptionDesk")
	_spot(SMALL, desk.position + Vector3(0, 0.55, 0), "ReceptionDesk")
	_spot(TINY, desk.position + Vector3(1.3, 0.55, 0), "ReceptionDesk")
	var keys := _piece("shelf", room, "KeyShelf", Vector3(3, 0, 4.6)) as Shelf
	_shelf_spots(keys, [[TINY, -0.4, 1], [SMALL, 0.4, 2]], "KeyShelf")
	_piece("sofa", room, "SofaWest", Vector3(-6.6, 0, 13), 90.0)
	_piece("sofa", room, "SofaEast", Vector3(-1.4, 0, 13), -90.0)
	_piece("table", room, "CoffeeTable", Vector3(-4, 0, 13), 0.0, {"size": Vector3(0.8, 0.45, 1.4)})
	_spot(TINY, Vector3(-4, 0.45, 12.6), "CoffeeTable")
	_spot(SMALL, Vector3(-4, 0.45, 13.4), "CoffeeTable")
	_piece("table", room, "EntranceTable", Vector3(8.6, 0, 18.4), 0.0, {"size": Vector3(0.7, 0.8, 0.7)})
	_spot(TINY, Vector3(8.6, 0.8, 18.4), "EntranceTable")
	_piece("table", room, "MezzanineTable", Vector3(-9.4, UPPER_Y, 3.2), 0.0, {"size": Vector3(0.8, 0.8, 0.6)})
	_spot(TINY, Vector3(-9.4, UPPER_Y + 0.8, 3.2), "MezzanineTable")
	_spot(MEDIUM, Vector3(8, 0, 11), "LobbyFloor")
	_prop("suitcase", Vector3(6, 0, 16), 15.0, "Suitcase")
	_prop("suitcase", Vector3(6.9, 0, 16.7), -30.0, "Suitcase")
	_prop("suitcase", Vector3(-8, 0, 8), 80.0, "Suitcase")
	_prop("chair", Vector3(-4, 0, 15.6), 180.0, "LobbyChair")
	_lamp(Vector3(-3, 7.5, 10), "Chandelier", WARM, 1.6, 13.0)
	_lamp(Vector3(5, 7.5, 13), "Chandelier", WARM, 1.2, 12.0, true)
	_lamp(Vector3(0, 3.6, 19.5), "ExitSign", EXIT_GREEN, 0.5, 3.0, false, true)


func _dining() -> void:
	_room("Dining")
	_floor("Floor", -24, -10, 4, 20, 0.0, "wood_floor")
	_wall_x("SouthWall", 20, -24, -10, 0.0, GROUND_H, [], "wallpaper")
	_wall_z("WestWall", -24, 4, 20, 0.0, GROUND_H, [], "wallpaper")
	_wall_x("KitchenWall", 4, -24, -10, 0.0, GROUND_H, [[-17.0, DOOR_W, DOOR_H]], "wallpaper")
	_door("DoorDiningKitchen", Vector3(-17, 0, 4), false)
	# Banquet tables stand 1.15 m tall: crouch under them to hide.
	_piece("table", room, "BanquetTableSouth", Vector3(-17, 0, 9.5), 0.0, {"size": Vector3(4, 1.15, 1.2)})
	_spot(TINY, Vector3(-18.5, 1.15, 9.5), "BanquetSouth")
	_spot(SMALL, Vector3(-17, 1.15, 9.5), "BanquetSouth")
	_spot(TINY, Vector3(-15.5, 1.15, 9.5), "BanquetSouth")
	_piece("table", room, "BanquetTableNorth", Vector3(-17, 0, 15), 0.0, {"size": Vector3(4, 1.15, 1.2)})
	_spot(TINY, Vector3(-18.5, 1.15, 15), "BanquetNorth")
	_spot(MEDIUM, Vector3(-16.8, 1.15, 15), "BanquetNorth")
	_spot(SMALL, Vector3(-15.4, 1.15, 15.2), "BanquetNorth")
	var board := _piece("shelf", room, "Sideboard", Vector3(-23.5, 0, 12), 90.0, {"size": Vector3(2.4, 1.9, 0.45)}) as Shelf
	_shelf_spots(board, [[TINY, -0.6, 1], [SMALL, 0.6, 1], [TINY, 0.0, 2]], "Sideboard")
	_spot(MEDIUM, Vector3(-22.5, 0, 18.5), "DiningFloor")
	_prop("chair", Vector3(-18, 0, 8.3), 0.0, "DiningChair")
	_prop("chair", Vector3(-16, 0, 8.3), 0.0, "DiningChair")
	_prop("chair", Vector3(-18, 0, 16.3), 180.0, "DiningChair")
	_prop("chair", Vector3(-13.5, 0, 12.5), 70.0, "DiningChair")
	_lamp(Vector3(-17, 3.1, 9.5), "DiningLamp", WARM, 1.0, 8.0)
	_lamp(Vector3(-17, 3.1, 15.5), "DiningLamp", DIM_WARM, 0.8, 7.0, true)


func _kitchen() -> void:
	_room("Kitchen")
	_floor("Floor", -24, -10, -12, 4, 0.0, "tile")
	_wall_z("WestWall", -24, -12, 4, 0.0, GROUND_H, [], "tile")
	_wall_x("NorthWall", -12, -24, -10, 0.0, GROUND_H, [], "tile")
	_wall_z("EastWall", -10, -14, 0, 0.0, GROUND_H, [[-2.0, DOOR_W, DOOR_H]], "plaster")
	_door("DoorKitchenCorridor", Vector3(-10, 0, -2), true)
	_wall_z("PantryWall", -20, -12, -9, 0.0, GROUND_H, [], "tile")
	_wall_x("PantryFront", -9, -24, -20, 0.0, GROUND_H, [[-22.0, DOOR_W, DOOR_H]], "tile")
	_door("DoorPantry", Vector3(-22, 0, -9), false)
	var counter := _piece("counter", room, "CounterNorth", Vector3(-16, 0.475, -11.5), 0.0, {"size": Vector3(4.5, 0.95, 0.7), "material": mats["metal"]})
	_spot(TINY, counter.position + Vector3(-1.5, 0.475, 0), "CounterNorth")
	_spot(SMALL, counter.position + Vector3(0.3, 0.475, 0), "CounterNorth")
	_spot(TINY, counter.position + Vector3(1.8, 0.475, 0), "CounterNorth")
	_piece("stove", room, "Stove", Vector3(-12, 0, -11.45))
	var side := _piece("counter", room, "CounterWest", Vector3(-23.5, 0.475, -3), 0.0, {"size": Vector3(0.7, 0.95, 5), "material": mats["metal"]})
	_spot(TINY, side.position + Vector3(0, 0.475, -1.5), "CounterWest")
	_spot(SMALL, side.position + Vector3(0, 0.475, 1.5), "CounterWest")
	_piece("table", room, "PrepTable", Vector3(-17, 0, -4), 0.0, {"size": Vector3(2.4, 0.9, 1.0), "material": mats["metal"]})
	_spot(TINY, Vector3(-17.8, 0.9, -4), "PrepTable")
	_spot(SMALL, Vector3(-16.2, 0.9, -4), "PrepTable")
	var pantry := _piece("shelf", room, "PantryShelf", Vector3(-22, 0, -11.6), 0.0, {"size": Vector3(3.0, 1.9, 0.45)}) as Shelf
	_shelf_spots(pantry, [[TINY, -1.0, 1], [SMALL, 1.0, 1], [TINY, 0.0, 2], [SMALL, -0.8, 3]], "PantryShelf")
	_spot(MEDIUM, Vector3(-12, 0, 2.5), "KitchenFloor")
	_prop("bucket", Vector3(-21, 0, 1), 0.0, "Bucket")
	_prop("crate_prop", Vector3(-11.3, 0, -8.5), 90.0, "Crate")
	_lamp(Vector3(-17, 3.1, -4), "KitchenTube", COLD, 1.1, 9.0, true)
	_lamp(Vector3(-15, 3.1, -10), "KitchenTube", COLD, 0.8, 7.0)


func _corridor() -> void:
	_room("Corridor")
	_floor("Floor", -10, 10, -4, 0, 0.0, "carpet")
	_wall_x("NorthWall", -4, -10, 10, 0.0, GROUND_H, [[-5.0, DOOR_W, DOOR_H], [5.0, DOOR_W, DOOR_H]], "wallpaper")
	_door("DoorLaundry", Vector3(-5, 0, -4), false)
	_door("DoorOffice", Vector3(5, 0, -4), false)
	_floor("UpperFloor", -10, 10, -14, 0, UPPER_Y, "carpet", 0.4)
	_piece("table", room, "HallTable", Vector3(0, 0, -3.6), 0.0, {"size": Vector3(1.0, 0.8, 0.4)})
	_spot(TINY, Vector3(0, 0.8, -3.6), "HallTable")
	_prop("crate_prop", Vector3(-8.5, 0, -3.3), 0.0, "Crate")
	_prop("crate_prop", Vector3(2.5, 0, -0.6), 30.0, "Crate")
	_lamp(Vector3(-4, 3.1, -2), "CorridorLamp", DIM_WARM, 0.7, 6.0)
	_lamp(Vector3(9.5, 3.0, -0.6), "ExitSign", EXIT_RED, 0.5, 3.0, false, true)


func _laundry() -> void:
	_room("Laundry")
	_floor("Floor", -10, 0, -14, -4, 0.0, "concrete")
	_wall_x("NorthWall", -14, -10, 10, 0.0, GROUND_H, [], "plaster")
	_wall_z("OfficeWall", 0, -14, -4, 0.0, GROUND_H, [], "plaster")
	var m1 := _piece("stove", room, "WashingMachine", Vector3(-8, 0, -13.45), 0.0)
	var m2 := _piece("stove", room, "WashingMachine", Vector3(-5.8, 0, -13.45), 0.0)
	_spot(TINY, m1.position + Vector3(0, 0.95, 0), "WashingMachine")
	_spot(SMALL, m2.position + Vector3(0, 0.95, 0), "WashingMachine")
	_piece("table", room, "FoldingTable", Vector3(-5, 0, -9), 0.0, {"size": Vector3(2.0, 0.9, 1.0), "material": mats["light_wood"]})
	_spot(SMALL, Vector3(-5.5, 0.9, -9), "FoldingTable")
	_spot(TINY, Vector3(-4.4, 0.9, -9), "FoldingTable")
	var linen := _piece("shelf", room, "LinenShelf", Vector3(-0.4, 0, -9.5), -90.0, {"size": Vector3(2.4, 1.9, 0.45)}) as Shelf
	_shelf_spots(linen, [[TINY, -0.6, 1], [SMALL, 0.6, 2]], "LinenShelf")
	_spot(MEDIUM, Vector3(-8.5, 0, -6), "LaundryFloor")
	_prop("bucket", Vector3(-2, 0, -12.5), 0.0, "Bucket")
	_prop("crate_prop", Vector3(-9, 0, -11), 0.0, "Crate")
	_lamp(Vector3(-5, 3.1, -9), "LaundryTube", COLD, 0.6, 7.0, true)


func _office() -> void:
	_room("Office")
	_floor("Floor", 0, 10, -14, -4, 0.0, "wood_floor")
	_wall_z("EastWall", 10, -16, 0, 0.0, 7.6, [[-2.0, DOOR_W, DOOR_H], [-7.0, DOOR_W, DOOR_H]], "plaster")
	_door("DoorCorridorBallroom", Vector3(10, 0, -2), true)
	_door("DoorOfficeBallroom", Vector3(10, 0, -7), true)
	_wall_z("ClosetSide", 6, -14, -11, 0.0, GROUND_H, [], "plaster")
	_wall_x("ClosetFront", -11, 6, 10, 0.0, GROUND_H, [[8.0, DOOR_W, DOOR_H]], "plaster")
	_door("DoorOfficeCloset", Vector3(8, 0, -11), false)
	_piece("table", room, "Desk", Vector3(3, 0, -8), 0.0, {"size": Vector3(1.6, 0.78, 0.8)})
	_spot(TINY, Vector3(2.5, 0.78, -8), "Desk")
	_spot(SMALL, Vector3(3.5, 0.78, -8), "Desk")
	var files := _piece("shelf", room, "FileShelf", Vector3(0.4, 0, -9.5), 90.0, {"size": Vector3(2.4, 1.9, 0.45)}) as Shelf
	_shelf_spots(files, [[TINY, -0.6, 1], [TINY, 0.6, 2], [SMALL, 0.0, 3]], "FileShelf")
	var closet := _piece("shelf", room, "ClosetShelf", Vector3(8, 0, -13.6), 0.0, {"size": Vector3(3.0, 1.9, 0.4)}) as Shelf
	_shelf_spots(closet, [[TINY, -0.8, 1], [SMALL, 0.8, 2]], "ClosetShelf")
	_prop("chair", Vector3(3, 0, -7.2), 180.0, "OfficeChair")
	_lamp(Vector3(4, 3.1, -8), "OfficeLamp", WARM, 0.9, 7.0)


func _ballroom() -> void:
	_room("Ballroom")
	_floor("Floor", 10, 28, -16, 8, 0.0, "wood_floor")
	_wall_x("NorthWall", -16, 10, 28, 0.0, 6.0, [], "wallpaper_red")
	_wall_z("EastWall", 28, -16, 8, 0.0, 6.0, [], "wallpaper_red")
	_wall_x("SouthWall", 8, 10, 28, 0.0, 6.0, [], "wallpaper_red")
	_piece("floor_tile", room, "Stage", Vector3(19, 0.25, -14.4), 0.0, {"size": Vector3(6, 0.5, 3), "material": mats["dark_wood"]})
	_piece("stairs", room, "StageRamp", Vector3(19, 0, -11.4), 0.0, {"rise": 0.5, "run": 1.5, "width": 2.0, "steps": 3, "material": mats["dark_wood"]})
	_spot(MEDIUM, Vector3(17.5, 0.5, -14.5), "Stage")
	_piece("piano", room, "Piano", Vector3(24, 0, 7.4), 180.0)
	_spot(TINY, Vector3(23.5, 1.25, 7.4), "Piano")
	_spot(SMALL, Vector3(24.5, 1.25, 7.4), "Piano")
	for t in [[Vector3(14, 0, 4), TINY], [Vector3(14, 0, -12), SMALL], [Vector3(24, 0, -12), TINY], [Vector3(24, 0, -1), SMALL]]:
		_piece("table", room, "RoundTable", t[0], 0.0, {"size": Vector3(1.2, 0.8, 1.2), "material": mats["dark_wood"]})
		_spot(t[1], t[0] + Vector3(0.2, 0.8, 0), "RoundTable")
	_spot(MEDIUM, Vector3(26.5, 0, 6.3), "BallroomFloor")
	_spot(MEDIUM, Vector3(11.5, 0, -14.5), "BallroomFloor")
	_prop("chair", Vector3(13, 0, 4), 90.0, "BallroomChair")
	_prop("chair", Vector3(15, 0, 4.6), -100.0, "BallroomChair")
	_prop("chair", Vector3(25.1, 0, -12), -90.0, "BallroomChair")
	_prop("chair", Vector3(23, 0, -1.2), 60.0, "BallroomChair")
	_lamp(Vector3(14, 5.5, -8), "BallroomChandelier", WARM, 1.4, 12.0)
	_lamp(Vector3(24, 5.5, 2), "BallroomChandelier", WARM, 1.0, 11.0, true)
	_lamp(Vector3(27, 3.0, -14), "MoonWindow", COLD, 0.6, 7.0)


func _upstairs() -> void:
	_room("Upstairs")
	var y := UPPER_Y
	_wall_x("CorridorNorthWall", -4, -10, 10, y, GROUND_H, [[-3.0, DOOR_W, DOOR_H], [3.0, DOOR_W, DOOR_H]], "wallpaper")
	_door("DoorGuestRoom1", Vector3(-3, y, -4), false)
	_door("DoorGuestRoom2", Vector3(3, y, -4), false)
	_wall_z("RoomDivider", 0, -14, -4, y, GROUND_H, [], "wallpaper")
	_wall_x("NorthWall", -14, -10, 10, y, GROUND_H, [], "wallpaper")
	_wall_z("WestWall", -10, -14, 0, y, GROUND_H, [], "wallpaper")
	_wall_z("WardrobeSide", -7, -14, -11, y, GROUND_H, [], "wallpaper")
	_wall_x("WardrobeFront", -11, -10, -7, y, GROUND_H, [[-8.5, DOOR_W, DOOR_H]], "wallpaper")
	_door("DoorWalkInWardrobe", Vector3(-8.5, y, -11), false)
	_piece("table", room, "UpperHallTable", Vector3(6, y, -3.6), 0.0, {"size": Vector3(1.0, 0.8, 0.4)})
	_spot(TINY, Vector3(6, y + 0.8, -3.6), "UpperHallTable")
	# Guest room 1
	_piece("bed", room, "Bed", Vector3(-1.25, y, -13), 180.0)
	_spot(SMALL, Vector3(-1.25, y + 0.65, -13), "Bed1")
	_piece("table", room, "Nightstand", Vector3(-2.8, y, -13.5), 0.0, {"size": Vector3(0.5, 0.6, 0.5)})
	_spot(TINY, Vector3(-2.8, y + 0.6, -13.5), "Nightstand1")
	_piece("wardrobe", room, "Wardrobe", Vector3(-5, y, -13.6))
	var ws := _piece("shelf", room, "WalkInShelf", Vector3(-8.5, y, -13.6), 0.0, {"size": Vector3(2.6, 1.9, 0.4)}) as Shelf
	_shelf_spots(ws, [[TINY, -0.6, 1], [SMALL, 0.6, 2]], "WalkInShelf")
	_spot(MEDIUM, Vector3(-4, y, -6.5), "GuestRoom1Floor")
	_prop("suitcase", Vector3(-3.5, y, -11), 10.0, "Suitcase")
	# Guest room 2
	_piece("bed", room, "Bed", Vector3(8.75, y, -13), 180.0)
	_spot(SMALL, Vector3(8.75, y + 0.65, -13), "Bed2")
	_piece("table", room, "WritingDesk", Vector3(2, y, -13.4), 0.0, {"size": Vector3(1.2, 0.78, 0.6)})
	_spot(TINY, Vector3(1.6, y + 0.78, -13.4), "WritingDesk")
	_spot(SMALL, Vector3(2.4, y + 0.78, -13.4), "WritingDesk")
	_piece("wardrobe", room, "Wardrobe", Vector3(5, y, -13.6))
	_piece("sofa", room, "Sofa", Vector3(8.6, y, -7), -90.0)
	_prop("chair", Vector3(2, y, -12.5), 180.0, "DeskChair")
	_lamp(Vector3(0, y + 3.1, -2), "UpperCorridorLamp", DIM_WARM, 0.6, 7.0, true)
	_lamp(Vector3(-5, y + 3.1, -9), "GuestRoomLamp", DIM_WARM, 0.6, 6.0)
	_lamp(Vector3(5, y + 3.1, -9), "GuestRoomLamp", COLD, 0.5, 6.0)
	# Monster spots: far from the truck, all over the building.
	_monster_spot(Vector3(26, 0, -14), "MonsterBallroomFarCorner")
	_monster_spot(Vector3(-20, 0, -5), "MonsterKitchen")
	_monster_spot(Vector3(-5, 0, -11.5), "MonsterLaundry")
	_monster_spot(Vector3(4, 0, -12), "MonsterOffice")
	_monster_spot(Vector3(-20, 0, 17), "MonsterDiningCorner")
	_monster_spot(Vector3(8, y, -2), "MonsterUpperCorridorEnd")
	_monster_spot(Vector3(-4, y, -8), "MonsterGuestRoom1")
	_monster_spot(Vector3(5, y, -9.5), "MonsterGuestRoom2")


func _ceilings() -> void:
	_ceiling(ceilings, "LobbyRoof", -10, 10, 0, 20, 8.0, "plaster")
	_ceiling(ceilings, "WestWingCeiling", -24, -10, -12, 20, GROUND_H, "plaster")
	_ceiling(ceilings, "UpperCeiling", -10, 10, -14, 0, UPPER_Y + GROUND_H, "plaster")
	_ceiling(ceilings, "BallroomRoof", 10, 28, -16, 8, 6.0, "plaster")


# --- Navmesh and saving ---------------------------------------------------------------------

func _bake_existing() -> void:
	var scene := load(OUT) as PackedScene
	if scene == null:
		push_error("[builder] no %s to bake" % OUT)
		get_tree().quit(1)
		return
	level_root = scene.instantiate() as Level
	await _bake_and_save(level_root, false)


func _bake_and_save(level: Level, save_scene: bool) -> void:
	var region := level.navigation_region()
	var prop_group := level.get_node_or_null(^"Props")
	get_tree().root.add_child(level)
	# Props would fall a few millimetres while the bake runs; keep them out of the simulation.
	if prop_group != null:
		prop_group.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().physics_frame
	var nm := _navigation_mesh()
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, source, region)
	NavigationServer3D.bake_from_source_geometry_data(nm, source)
	print("[builder] navmesh baked: %d vertices, %d polygons" % [nm.get_vertices().size(), nm.get_polygon_count()])
	var err := ResourceSaver.save(nm, NAVMESH)
	if err != OK:
		push_error("[builder] could not save %s: %s" % [NAVMESH, error_string(err)])
		get_tree().quit(1)
		return
	nm.take_over_path(NAVMESH)
	region.navigation_mesh = nm
	print("[builder] saved %s" % NAVMESH)
	if save_scene:
		if prop_group != null:
			prop_group.process_mode = Node.PROCESS_MODE_INHERIT
		get_tree().root.remove_child(level)
		var packed := PackedScene.new()
		err = packed.pack(level)
		if err == OK:
			err = ResourceSaver.save(packed, OUT)
		if err != OK:
			push_error("[builder] could not save %s: %s" % [OUT, error_string(err)])
			get_tree().quit(1)
			return
		print("[builder] saved %s" % OUT)
	level.queue_free()
	get_tree().quit(0)


func _navigation_mesh() -> NavigationMesh:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = Layers.WORLD
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_radius = 0.5
	nm.agent_height = 1.75
	nm.agent_max_climb = 0.25
	nm.agent_max_slope = 40.0
	return nm
