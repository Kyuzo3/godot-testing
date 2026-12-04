@tool
class_name Player
extends GridWalker
## The player on the map: d-pad walks tile by tile (a tap only turns), B held runs, A talks or reads,
## Start opens the menu. Emits stepped(cell) after every finished step: encounters, trainers'
## line of sight and story triggers listen to it.

signal stepped(cell: Vector2i)
signal menu_requested

@export_group("Movement")
## Seconds per tile when walking (REFERENCE §10).
@export_range(0.05, 1.0, 0.005) var walk_seconds: float = 0.266
## Seconds per tile when running with B held.
@export_range(0.05, 1.0, 0.005) var run_seconds: float = 0.133
## Holding a direction this long after a turn starts walking; a shorter tap only turns.
@export_range(0.0, 0.5, 0.01) var turn_hold_seconds: float = 0.1
## Seconds per tile of a ledge hop.
@export_range(0.05, 1.0, 0.01) var hop_seconds: float = 0.2

## Story scripts turn this off while they move the player or talk.
var controllable: bool = true
var _held_for: float = 0.0
var _busy: bool = false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _busy or moving or not World.input_free() or not controllable:
		return
	if Input.is_action_just_pressed(&"a"):
		_busy = true
		await _press_a()
		_busy = false
		return
	if Input.is_action_just_pressed(&"start"):
		Log.info("player", "menu opened (Start)")
		menu_requested.emit()
		return
	var direction := _held_direction()
	if direction == Vector2i.ZERO:
		_held_for = 0.0
		_turned = false
		_was_walking = false
		return
	# Standing still, pressing a new direction turns first; walking on only if it is held.
	if facing_of(direction) != facing:
		facing = facing_of(direction)
		_turned = not _was_walking
		_held_for = 0.0
	_held_for += delta
	if _turned and _held_for < turn_hold_seconds:
		return
	_turned = false
	_busy = true
	await _walk(direction)
	_busy = false


var _was_walking: bool = false
var _turned: bool = false


func _held_direction() -> Vector2i:
	for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if Input.is_action_pressed(action):
			return {&"move_up": Vector2i.UP, &"move_down": Vector2i.DOWN, &"move_left": Vector2i.LEFT, &"move_right": Vector2i.RIGHT}[action]
	return Vector2i.ZERO


## Takes one step (or a ledge hop) and reports it. Story scripts may call this too.
func _walk(direction: Vector2i) -> bool:
	var target := cell() + direction
	var map := World.map
	var hop := map != null and map.ledge_facing(target) == int(facing_of(direction))
	var seconds := hop_seconds if hop else (run_seconds if Input.is_action_pressed(&"b") else walk_seconds)
	var ok := await step(direction, seconds, hop)
	_was_walking = ok
	if not ok:
		return false
	if hop:
		Log.info("player", "hopped down a ledge to %s" % cell())
	stepped.emit(cell())
	for obj in map.objects_at(cell()):
		obj.on_step(self)
	return true


## Walks `count` tiles toward `direction`, for story scripts. Stops early if blocked.
func walk_tiles(direction: Vector2i, count: int) -> void:
	for i in count:
		if not await step(direction, walk_seconds):
			return
		stepped.emit(cell())


func _press_a() -> void:
	var map := World.map
	if map == null:
		return
	var ahead := cell() + facing_vector()
	for obj in map.objects_at(ahead):
		if obj.can_interact():
			Log.info("player", "A: %s at %s" % [obj.name, ahead])
			await obj.interact(self)
			return
	# Talking over a counter: the person stands one tile further.
	if map.tile_data(ahead, "counter", false):
		for obj in map.objects_at(ahead + facing_vector()):
			if obj.can_interact():
				Log.info("player", "A over the counter: %s" % obj.name)
				await obj.interact(self)
				return
	Log.info("player", "A: nothing at %s" % ahead)
