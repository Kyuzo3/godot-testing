class_name InteractableSpawner
extends Node3D
## Places chests on a random subset of the stage's chest spots (Marker3D nodes in group `chest_spot`)
## when the stage starts. The count follows design/REFERENCE.md §4d and §8: about 6 to 10 chests a
## stage, mostly small. If the stage has fewer spots than chests wanted, every spot gets one.

@export var chest_scene: PackedScene
@export var large_chest_scene: PackedScene

@export_group("Count")
## Fewest chests placed per stage (if there are enough spots).
@export_range(0, 50) var chests_min: int = 24
## Most chests placed per stage.
@export_range(0, 50) var chests_max: int = 28
## Chance in percent that a placed chest is a large one.
@export_range(0.0, 100.0, 0.5) var large_chest_chance: float = 15.0

var rng := RandomNumberGenerator.new()
var placed: Array[Chest] = []


func _ready() -> void:
	# Seeded from the run online, so every machine places the same chests with the same names.
	rng = Net.layout_rng(1)
	spawn_chests()


func spawn_chests() -> void:
	if chest_scene == null or large_chest_scene == null:
		push_error("[spawner] %s has no chest scenes" % get_path())
		return
	var spots: Array[Node] = get_tree().get_nodes_in_group(&"chest_spot")
	var wanted := rng.randi_range(chests_min, maxi(chests_min, chests_max))
	if spots.size() < wanted:
		Log.info("spawner", "only %d chest spots for %d chests wanted: filling every spot" % [spots.size(), wanted])
	# Shuffle with our own rng so the seed in the log reproduces the layout.
	for i in range(spots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := spots[i]
		spots[i] = spots[j]
		spots[j] = swap
	var smalls := 0
	var larges := 0
	for spot in spots.slice(0, mini(wanted, spots.size())):
		var marker := spot as Node3D
		if marker == null:
			continue
		var large := rng.randf() * 100.0 < large_chest_chance
		var chest := (large_chest_scene if large else chest_scene).instantiate() as Chest
		chest.name = "%s_%s" % ["LargeChest" if large else "Chest", marker.name]
		add_child(chest)
		chest.global_position = marker.global_position
		chest.rotation.y = rng.randf() * TAU
		placed.append(chest)
		if large:
			larges += 1
		else:
			smalls += 1
		Log.info("spawner", "%s at %s (%.0f, %.0f, %.0f), costs %d now" % [chest.def.display_name, marker.name,
			marker.global_position.x, marker.global_position.y, marker.global_position.z, chest.cost()])
	Log.info("spawner", "placed %d chests (%d small, %d large) on %d spots, seed %d" % [placed.size(), smalls, larges, spots.size(), rng.seed])
