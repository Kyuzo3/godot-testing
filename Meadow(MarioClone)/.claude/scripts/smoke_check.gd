## Loads every script, scene and resource in the project and quits with 1 if any fails.
## Run by smoke.ps1; not part of the game.
extends SceneTree

const EXTENSIONS: PackedStringArray = ["gd", "tscn", "tres"]

var _failed: int = 0
var _checked: int = 0


func _initialize() -> void:
	_scan("res://")
	print("smoke: checked %d files, %d failed" % [_checked, _failed])
	quit(1 if _failed > 0 else 0)


func _scan(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for sub in dir.get_directories():
		# Skips .claude, .godot and other tool folders; loading this script again crashes Godot.
		if not sub.begins_with("."):
			_scan(dir_path.path_join(sub))
	for file in dir.get_files():
		if file.get_extension() in EXTENSIONS:
			_check(dir_path.path_join(file))


func _check(path: String) -> void:
	_checked += 1
	var res := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var ok := res != null
	if ok and res is Script:
		ok = (res as Script).can_instantiate() or (res as Script).is_abstract()
	if not ok:
		_failed += 1
		printerr("smoke: FAILED ", path)
