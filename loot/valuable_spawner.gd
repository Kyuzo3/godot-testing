class_name ValuableSpawner
extends Node
## Fills the level's ValuableSpots (group "valuable_spot") with valuables when the level starts,
## until the level holds `max_total_value` (REFERENCE §3.4: $35k at level 1; hand-placed valuables count too).
## Follows the reference's level generation: shuffle the spots, then per item roll a number per
## size (ceilings `size_roll_ceilings`), the highest roll among sizes that still have a free spot,
## a scene and room under `size_caps` wins, and a random scene of that size goes in a fitting spot.
## A spot takes its own size, or a smaller one of TINY..BIG; a VERY_TALL spot also takes TALL.
## Add it under Main.

signal spawned(count: int, total_value: int)

@export_group("Catalogue")
## Every valuable scene the spawner may place. Each root is a Valuable (a LootValuable rolls its value).
@export var valuable_scenes: Array[PackedScene] = []

@export_group("Rules")
## Most valuables of each size, in Valuable.Size order: TINY, SMALL, MEDIUM, BIG, WIDE, TALL, VERY_TALL.
## The reference's level 1 allows 15/10/2 and no bigger ones (bigger scenes are hand-placed or for later levels).
@export var size_caps: Array[int] = [15, 10, 2, 0, 0, 0, 0]
## Ceiling of each size's random roll (same order): lower ceilings make a size win less often.
@export var size_roll_ceilings: Array[int] = [100, 100, 100, 75, 50, 50, 50]
## Hard cap on spawned valuables.
@export_range(1, 200, 1) var max_count: int = 50
## Most value the level holds once filled (REFERENCE §3.4: $35k at level 1). 0 uses the
## level's quota × value_budget_factor instead.
@export_range(0, 500000, 500) var max_total_value: int = 35000
## Height above the spot at which an item's bottom is placed, in metres.
@export_range(0.0, 0.5, 0.01) var drop_height: float = 0.03
## Random seed; 0 picks a new one each level.
@export var seed_value: int = 0

var placed: Array[Valuable] = []
var _done: bool = false
var _rng := RandomNumberGenerator.new()
## Size of each scene, read once from a test instance.
var _scene_sizes: Dictionary = {}


func _ready() -> void:
	add_to_group(&"valuable_spawner")
	Haul.level_started.connect(_on_level_started)
	if Haul.state == Haul.State.PLAYING:
		Log.info("spawner", "level already running when the spawner arrived: filling now")
		_fill.call_deferred()


func _on_level_started(_rules: LevelRules) -> void:
	Log.info("spawner", "level started: filling spots")
	_fill()


func _fill() -> void:
	if _done:
		Log.info("spawner", "fill skipped: already filled this level")
		return
	_done = true
	if Haul.rules == null:
		push_error("[spawner] Haul has no rules; nothing to fill")
		return
	_rng.seed = seed_value if seed_value != 0 else randi()
	_read_catalogue()
	var budget := _budget()
	var total := Haul.value_left()
	var spots := _free_spots()
	Log.info("spawner", "%d valuables already in the level worth %d; %d spots, %d scenes, seed %d" % [Haul.valuables.size(), total, spots.size(), _scene_sizes.size(), _rng.seed])
	_shuffle(spots)
	if spots.is_empty():
		push_warning("[spawner] the level has no ValuableSpots")
	var counts: Array[int] = []
	counts.resize(Valuable.Size.size())
	counts.fill(0)
	while total < budget and placed.size() < max_count:
		var pick := _roll_size(spots, counts)
		if pick < 0:
			Log.info("spawner", "stopped: no size has a free spot, a scene and room under its cap")
			break
		var spot := _take_spot(spots, pick)
		var v := _spawn(_pick_scene(pick), spot)
		if v == null:
			continue
		counts[pick] += 1
		total += v.value()
		Log.info("spawner", "placed %s ($%d, %s, %s durability) at %s (%s spot): total %d/%d"
			% [v.display_name, v.value(), _size_name(pick), _durability(v), spot.name, _size_name(spot.size), total, budget])
	if total >= budget:
		Log.info("spawner", "stopped: budget reached (%d/%d)" % [total, budget])
	elif placed.size() >= max_count:
		Log.info("spawner", "stopped: hard cap of %d valuables" % max_count)
	var per_size := PackedStringArray()
	for s in counts.size():
		if counts[s] > 0:
			per_size.append("%s %d" % [_size_name(s), counts[s]])
	Log.info("spawner", "done: placed %d worth %d (%s); level now holds %d valuables worth %d, %d spots left empty"
		% [placed.size(), _placed_value(), ", ".join(per_size), Haul.valuables.size(), Haul.value_left(), spots.size()])
	spawned.emit(placed.size(), _placed_value())


func _placed_value() -> int:
	var sum := 0
	for v in placed:
		if is_instance_valid(v):
			sum += v.value()
	return sum


## Rolls each size that can still be placed; the highest roll wins. -1 when none can.
func _roll_size(spots: Array[ValuableSpot], counts: Array[int]) -> int:
	var best := -1
	var best_roll := -1
	var rolls := PackedStringArray()
	for s in Valuable.Size.size():
		if s >= size_caps.size() or counts[s] >= size_caps[s]:
			continue
		if not _has_scene(s) or not _has_spot(spots, s):
			continue
		var ceiling: int = size_roll_ceilings[s] if s < size_roll_ceilings.size() else 100
		var roll := _rng.randi_range(0, ceiling)
		rolls.append("%s %d" % [_size_name(s), roll])
		if roll > best_roll:
			best_roll = roll
			best = s
	if best >= 0:
		Log.info("spawner", "size roll: %s -> %s" % [", ".join(rolls), _size_name(best)])
	return best


static func fits(item: int, spot: int) -> bool:
	if item == spot:
		return true
	if item <= Valuable.Size.BIG and spot >= item:
		return true
	return item == Valuable.Size.TALL and spot == Valuable.Size.VERY_TALL


func _has_spot(spots: Array[ValuableSpot], s: int) -> bool:
	for spot in spots:
		if fits(s, spot.size):
			return true
	return false


## Takes a free spot for size `s`: one of exactly that size first, else the smallest that fits.
func _take_spot(spots: Array[ValuableSpot], s: int) -> ValuableSpot:
	var chosen := -1
	for i in spots.size():
		var size := spots[i].size
		if size == s:
			chosen = i
			break
		if fits(s, size) and (chosen < 0 or size < spots[chosen].size):
			chosen = i
	var spot := spots[chosen]
	spots.remove_at(chosen)
	return spot


func _has_scene(s: int) -> bool:
	return _scene_sizes.values().has(s)


func _pick_scene(s: int) -> PackedScene:
	var options: Array[PackedScene] = []
	for scene: PackedScene in _scene_sizes:
		if _scene_sizes[scene] == s:
			options.append(scene)
	return options[_rng.randi_range(0, options.size() - 1)]


func _spawn(scene: PackedScene, spot: ValuableSpot) -> Valuable:
	var v := scene.instantiate() as Valuable
	if v == null:
		push_error("[spawner] %s is not a Valuable" % scene.resource_path)
		return null
	if v is LootValuable:
		(v as LootValuable).roll_value(_rng)
	var parent := spot.get_parent()
	var xform := spot.global_transform.orthonormalized()
	xform.origin += Vector3.UP * (_bottom_offset(v) + drop_height)
	v.name = "%s_%s" % [v.name, spot.name]
	parent.add_child(v, true)
	v.global_transform = xform
	placed.append(v)
	return v


## Distance from the body's origin down to the bottom of its BodyShape.
func _bottom_offset(v: Valuable) -> float:
	var shape_node := v.get_node_or_null(^"BodyShape") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		push_warning("[spawner] %s has no BodyShape" % v.display_name)
		return 0.0
	var aabb := shape_node.transform * shape_node.shape.get_debug_mesh().get_aabb()
	return -aabb.position.y


func _free_spots() -> Array[ValuableSpot]:
	var list: Array[ValuableSpot] = []
	for n in get_tree().get_nodes_in_group(&"valuable_spot"):
		if n is ValuableSpot and n.is_inside_tree():
			list.append(n)
	return list


func _shuffle(spots: Array[ValuableSpot]) -> void:
	for i in range(spots.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t := spots[i]
		spots[i] = spots[j]
		spots[j] = t


func _read_catalogue() -> void:
	_scene_sizes.clear()
	for scene in valuable_scenes:
		if scene == null:
			continue
		var v := scene.instantiate() as Valuable
		if v == null:
			push_error("[spawner] %s is not a Valuable" % scene.resource_path)
			continue
		_scene_sizes[scene] = v.size
		v.free()
	if _scene_sizes.is_empty():
		push_error("[spawner] no valuable scenes set")


static func _size_name(s: int) -> String:
	return (Valuable.Size.keys()[s] as String).to_lower()


func _durability(v: Valuable) -> String:
	if v.impact_rules == null or v.impact_rules.resource_path.is_empty():
		return "core"
	return v.impact_rules.resource_path.get_file().get_basename()


func _budget() -> int:
	if max_total_value > 0:
		Log.info("spawner", "budget %d: max_total_value (REFERENCE §3.4)" % max_total_value)
		return max_total_value
	var b := roundi(Haul.rules.quota * Haul.rules.value_budget_factor)
	Log.info("spawner", "budget %d: quota %d x value_budget_factor %.2f" % [b, Haul.rules.quota, Haul.rules.value_budget_factor])
	return b
