## Bakes the navigation mesh of each stage and saves it to the stage's NavigationMesh resource file,
## so stages never bake at runtime. Same result as "Bake NavigationMesh" on the Navigation node in the editor.
## Run headless from the project folder after changing the ground or the props:
##   godot --headless --path . --script res://level/tools/bake_navigation.gd
extends SceneTree

const STAGES: PackedStringArray = ["res://level/stage_1.tscn"]


func _initialize() -> void:
	# The tree is not running yet inside _initialize, so the work starts on the first frame.
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var failed := 0
	for path in STAGES:
		if not await _bake(path):
			failed += 1
	quit(1 if failed > 0 else 0)


func _bake(path: String) -> bool:
	var stage := (load(path) as PackedScene).instantiate()
	# Only the geometry is needed: without its script the stage does not try to bake or place a teleporter.
	stage.set_script(null)
	root.add_child(stage)
	await physics_frame
	var region := stage.get_node_or_null(^"Navigation") as NavigationRegion3D
	if region == null or region.navigation_mesh == null:
		push_error("[bake] %s has no Navigation node with a NavigationMesh" % path)
		return false
	var nav_mesh := region.navigation_mesh
	if nav_mesh.resource_path.is_empty() or nav_mesh.resource_path.contains("::"):
		push_error("[bake] %s: the NavigationMesh must be saved in its own file" % path)
		return false
	var started := Time.get_ticks_msec()
	region.bake_navigation_mesh(false)
	var err := ResourceSaver.save(nav_mesh, nav_mesh.resource_path, ResourceSaver.FLAG_COMPRESS)
	print("[bake] %s: %d polygons, %d vertices in %.1f s, saved %s (%s)" % [
		path, nav_mesh.get_polygon_count(), nav_mesh.get_vertices().size(),
		(Time.get_ticks_msec() - started) / 1000.0, nav_mesh.resource_path, error_string(err)])
	stage.queue_free()
	return err == OK and nav_mesh.get_polygon_count() > 0
