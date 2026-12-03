class_name Stage
extends Node3D
## A stage: the ground, its navigation mesh, light, and the markers other parts read.
##   HeroSpawn                 Marker3D where the hero starts; its -Z is the way the camera looks.
##   group "chest_spot"        Marker3D nodes where the interactable spawner may put chests.
##   group "teleporter_spot"   Marker3D nodes where the teleporter may appear.
## The navigation mesh is baked in the editor and saved. If it is missing, it is baked at start, with a warning.

@onready var navigation: NavigationRegion3D = $Navigation


func _ready() -> void:
	var nav_mesh := navigation.navigation_mesh
	if nav_mesh == null or nav_mesh.get_polygon_count() == 0:
		push_warning("[stage] %s has no baked navigation mesh: baking at start" % name)
		navigation.bake_navigation_mesh(false)
	Log.info("stage", "%s ready: navigation polygons %d, chest spots %d, teleporter spots %d" % [
		name, navigation.navigation_mesh.get_polygon_count(),
		get_tree().get_nodes_in_group(&"chest_spot").size(), get_tree().get_nodes_in_group(&"teleporter_spot").size()])


func hero_spawn() -> Transform3D:
	var marker := get_node_or_null(^"HeroSpawn") as Marker3D
	if marker == null:
		push_error("[stage] %s has no HeroSpawn marker" % name)
		return Transform3D.IDENTITY
	return marker.global_transform
