extends Node
## Autoload `World`: the current map and the player, moving between maps with a fade,
## and whether the player may act (no text box, battle, menu or map change in the way).
##   await World.go_to("res://world/maps/home.tscn", &"Start")

signal map_changed(map: GameMap)

## Seconds for each half of the fade between maps.
@export_range(0.0, 1.0, 0.01) var fade_seconds: float = 0.2

var map: GameMap
var player: Player
## Where maps are added (Main's MapHolder).
var holder: Node2D
var camera: Camera2D
## Set by menus and story scripts that take over input.
var busy_count: int = 0
var _changing: bool = false
var _fade: ColorRect


func _ready() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)


## Called by Main when it starts.
func setup(map_holder: Node2D, the_player: Player, the_camera: Camera2D) -> void:
	holder = map_holder
	player = the_player
	camera = the_camera


func input_free() -> bool:
	return not _changing and not Dialog.is_open() and not Battles.active and busy_count == 0


## Replaces the current map with `map_path` and puts the player on spawn `spawn_name`.
func go_to(map_path: String, spawn_name: StringName, fade: bool = true) -> void:
	if _changing:
		return
	_changing = true
	if fade:
		await _fade_to(1.0)
	var scene := load(map_path) as PackedScene
	if scene == null:
		push_error("[world] can't load map %s" % map_path)
		_changing = false
		return
	if map != null:
		map.queue_free()
		await get_tree().process_frame
	map = scene.instantiate() as GameMap
	holder.add_child(map)
	var marker := map.spawn(spawn_name)
	if marker != null:
		player.set_cell(Vector2i(floori(marker.position.x / GameMap.TILE), floori(marker.position.y / GameMap.TILE)))
	_fit_camera()
	Log.info("world", "entered %s at %s, cell %s" % [map.map_name if not map.map_name.is_empty() else map.name, spawn_name, player.cell()])
	map_changed.emit(map)
	if fade:
		await _fade_to(0.0)
	_changing = false


func _fit_camera() -> void:
	if camera == null:
		return
	var rect := map.used_rect()
	camera.limit_left = rect.position.x * GameMap.TILE
	camera.limit_top = rect.position.y * GameMap.TILE
	camera.limit_right = rect.end.x * GameMap.TILE
	camera.limit_bottom = rect.end.y * GameMap.TILE
	camera.reset_smoothing()


func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, ^"color:a", alpha, fade_seconds)
	await tween.finished
