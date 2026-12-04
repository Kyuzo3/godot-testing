class_name Stage
extends Node3D
## A stage: the ground, its navigation mesh, light, and the markers other parts read.
##   HeroSpawn                 Marker3D where the hero starts; its -Z is the way the camera looks.
##   group "chest_spot"        Marker3D nodes where the interactable spawner may put chests.
##   group "teleporter_spot"   Marker3D nodes where the teleporter may appear.
## The navigation mesh is baked in the editor and saved. If it is missing, it is baked at start, with a warning.
## At start the stage puts one teleporter on a teleporter spot picked at random.

@export_group("Teleporter")
## The teleporter placed on one of the teleporter spots at start.
@export var teleporter_scene: PackedScene
## Index of the teleporter spot to use (in scene order), or -1 to pick one at random. For testing a spot.
@export_range(-1, 15) var teleporter_spot_index: int = -1

## The teleporter placed this stage, or null.
var teleporter: Teleporter

@onready var navigation: NavigationRegion3D = $Navigation


func _ready() -> void:
	var nav_mesh := navigation.navigation_mesh
	if nav_mesh == null or nav_mesh.get_polygon_count() == 0:
		push_warning("[stage] %s has no baked navigation mesh: baking at start" % name)
		navigation.bake_navigation_mesh(false)
	Log.info("stage", "%s ready: navigation polygons %d, chest spots %d, teleporter spots %d" % [
		name, navigation.navigation_mesh.get_polygon_count(),
		get_tree().get_nodes_in_group(&"chest_spot").size(), get_tree().get_nodes_in_group(&"teleporter_spot").size()])
	_place_teleporter()


func hero_spawn() -> Transform3D:
	var marker := get_node_or_null(^"HeroSpawn") as Marker3D
	if marker == null:
		push_error("[stage] %s has no HeroSpawn marker" % name)
		return Transform3D.IDENTITY
	return marker.global_transform


func teleporter_spots() -> Array[Marker3D]:
	var spots: Array[Marker3D] = []
	for node in get_tree().get_nodes_in_group(&"teleporter_spot"):
		if node is Marker3D and is_ancestor_of(node):
			spots.append(node)
	return spots


func _place_teleporter() -> void:
	if teleporter_scene == null:
		push_error("[stage] %s has no teleporter scene set" % name)
		return
	var spots := teleporter_spots()
	if spots.is_empty():
		push_error("[stage] %s has no teleporter spots" % name)
		return
	var index := teleporter_spot_index
	var why := "set on the stage"
	if index < 0 or index >= spots.size():
		index = Net.layout_rng(2).randi() % spots.size()
		why = "random of %d" % spots.size()
	var spot := spots[index]
	teleporter = teleporter_scene.instantiate() as Teleporter
	if teleporter == null:
		push_error("[stage] teleporter scene's root is not a Teleporter")
		return
	add_child(teleporter)
	teleporter.global_transform = spot.global_transform
	var p := spot.global_position
	Log.info("stage", "teleporter placed at %s (%s), (%.0f, %.1f, %.0f)" % [spot.name, why, p.x, p.y, p.z])
