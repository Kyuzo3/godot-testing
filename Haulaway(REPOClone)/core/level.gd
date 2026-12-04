class_name Level
extends Node3D
## The root of a level scene. It holds the geometry, the Truck, the extraction points,
## the ValuableSpots and MonsterSpots (Marker3D in group "monster_spot") and a NavigationRegion3D.

## The level's quota and timings.
@export var rules: LevelRules
## Bake the navigation mesh when the level starts (test scenes). Real levels save a baked mesh.
@export var bake_navigation_on_ready: bool = false

signal navigation_ready


func _ready() -> void:
	var nav := navigation_region()
	if bake_navigation_on_ready and nav != null:
		nav.bake_finished.connect(func() -> void:
			Log.info("level", "%s navigation baked" % name)
			navigation_ready.emit(), CONNECT_ONE_SHOT)
		nav.bake_navigation_mesh(false)


func navigation_region() -> NavigationRegion3D:
	return find_child("NavigationRegion3D", true, false) as NavigationRegion3D


func truck() -> Truck:
	return find_child("Truck", true, false) as Truck


func extraction_points() -> Array[Node]:
	var list: Array[Node] = []
	for n in find_children("*", "", true, false):
		if n is ExtractionPoint:
			list.append(n)
	return list
