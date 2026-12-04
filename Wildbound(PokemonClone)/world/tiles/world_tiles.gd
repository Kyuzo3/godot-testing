class_name WorldTiles
## The world tile set's tile names, where each sits in its atlas, and what each does.
## The order is the atlas layout that saved maps point to: only ever APPEND names, never reorder or remove.
## Art: world/tiles/draw_tiles.gd paints world/tiles/outdoor.png and indoor.png from these names.
## Tile set: world/tiles/world_tileset.tres (built by world/maps/build_world.gd).

const TILE := 16
const COLUMNS := 16
const OUTDOOR_SOURCE := 0
const INDOOR_SOURCE := 1
const OUTDOOR_PNG := "res://world/tiles/outdoor.png"
const INDOOR_PNG := "res://world/tiles/indoor.png"
const TILESET := "res://world/tiles/world_tileset.tres"
## House palettes, each with the same set of house parts.
const HOUSE_STYLES: Array[String] = ["red", "blue", "lab"]
const HOUSE_PARTS: Array[String] = ["roof_tl", "roof_t", "roof_tr", "roof_bl", "roof_b", "roof_br",
	"wall_l", "wall", "wall_r", "window", "door"]

const OUTDOOR: Array[String] = [
	# Ground
	"grass", "grass_b", "grass_c", "path",
	"water", "water_n", "water_s", "water_e", "water_w", "water_ne", "water_nw", "water_se", "water_sw",
	# Things on the ground (transparent)
	"tall_grass", "flowers_red", "flowers_yellow",
	"tree_tl", "tree_tr", "tree_bl", "tree_br", "bush", "rock",
	"ledge", "ledge_l", "ledge_r", "fence", "fence_l", "fence_r", "barrier", "mailbox",
	# Houses: red_roof_tl ... lab_door (see HOUSE_STYLES x HOUSE_PARTS), then appended tiles.
	"red_roof_tl", "red_roof_t", "red_roof_tr", "red_roof_bl", "red_roof_b", "red_roof_br",
	"red_wall_l", "red_wall", "red_wall_r", "red_window", "red_door",
	"blue_roof_tl", "blue_roof_t", "blue_roof_tr", "blue_roof_bl", "blue_roof_b", "blue_roof_br",
	"blue_wall_l", "blue_wall", "blue_wall_r", "blue_window", "blue_door",
	"lab_roof_tl", "lab_roof_t", "lab_roof_tr", "lab_roof_bl", "lab_roof_b", "lab_roof_br",
	"lab_wall_l", "lab_wall", "lab_wall_r", "lab_window", "lab_door",
]

const INDOOR: Array[String] = [
	# Ground
	"void", "wall_top", "wall", "wall_window", "lab_wall_top", "lab_inner_wall", "lab_inner_window",
	"wood_floor", "lab_floor", "rug",
	# Furniture (transparent, over a floor)
	"mat", "stairs_down", "stairs_up", "bed_top", "bed_bottom", "desk_pc", "tv", "plant",
	"table_l", "table_m", "table_r", "table", "chair", "shelf_top", "shelf_bottom",
	"counter", "stove", "sink", "fridge_top", "fridge_bottom",
	"machine", "heal_machine", "lab_table_l", "lab_table_m", "lab_table_r", "lab_pc",
]

## Tiles nobody can walk on.
const BLOCKED: Array[String] = [
	"water", "water_n", "water_s", "water_e", "water_w", "water_ne", "water_nw", "water_se", "water_sw",
	"tree_tl", "tree_tr", "tree_bl", "tree_br", "bush", "rock", "fence", "fence_l", "fence_r", "barrier", "mailbox",
	"void", "wall_top", "wall", "wall_window", "lab_wall_top", "lab_inner_wall", "lab_inner_window",
	"bed_top", "bed_bottom", "desk_pc", "tv", "plant", "table_l", "table_m", "table_r", "table",
	"shelf_top", "shelf_bottom", "counter", "stove", "sink", "fridge_top", "fridge_bottom",
	"machine", "heal_machine", "lab_table_l", "lab_table_m", "lab_table_r", "lab_pc",
]
## Tall grass: wild encounters.
const GRASS: Array[String] = ["tall_grass"]
## Ledges: Facing + 1 of the hop direction (GridWalker.Facing.DOWN = 0, so 1 hops down).
const LEDGE := {"ledge": 1, "ledge_l": 1, "ledge_r": 1}
## Talk over these to the person behind.
const COUNTER: Array[String] = ["counter"]


static func _all_house_tiles_listed() -> bool:
	for style in HOUSE_STYLES:
		for part in HOUSE_PARTS:
			if not OUTDOOR.has("%s_%s" % [style, part]):
				return false
	return true


static func source_of(tile_name: String) -> int:
	if OUTDOOR.has(tile_name):
		return OUTDOOR_SOURCE
	if INDOOR.has(tile_name):
		return INDOOR_SOURCE
	push_error("[tiles] unknown tile %s" % tile_name)
	return -1


static func coord_of(tile_name: String) -> Vector2i:
	var list := OUTDOOR if OUTDOOR.has(tile_name) else INDOOR
	var i := list.find(tile_name)
	if i < 0:
		push_error("[tiles] unknown tile %s" % tile_name)
		return Vector2i.ZERO
	return Vector2i(i % COLUMNS, i / COLUMNS)


static func rows_of(list: Array[String]) -> int:
	return (list.size() + COLUMNS - 1) / COLUMNS
