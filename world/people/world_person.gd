@tool
class_name WorldPerson
extends Npc
## A townsperson who reacts to the story: shown only once a flag is set, gone once another is,
## and saying `later_lines` once `later_flag` is set. Story people (Mom, the professor, the rival,
## trainers) extend this for its walking and "!" helpers.

@export_group("Story")
## Shown only once this story flag is set (empty: always).
@export var show_flag: StringName = &""
## Gone once this story flag is set (empty: never).
@export var hide_flag: StringName = &""
## Once this flag is set, says later_lines instead of lines.
@export var later_flag: StringName = &""
@export_multiline var later_lines: PackedStringArray = []

@export_group("Movement")
## Seconds per tile when this person walks in a story scene.
@export_range(0.05, 1.0, 0.005) var walk_seconds: float = 0.266
## Seconds the "!" balloon shows before walking up.
@export_range(0.1, 3.0, 0.05) var alert_seconds: float = 0.8


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	GameState.flag_changed.connect(_on_flag_changed)
	visible = present()
	blocks_movement = visible
	var alert := get_node_or_null(^"Alert") as CanvasItem
	if alert != null:
		alert.visible = false


func present() -> bool:
	if not show_flag.is_empty() and not GameState.flag(show_flag):
		return false
	if not hide_flag.is_empty() and GameState.flag(hide_flag):
		return false
	return true


func can_interact() -> bool:
	return visible


func _on_flag_changed(_flag: StringName, _value: Variant) -> void:
	_refresh()


func _refresh() -> void:
	var now := present()
	if now != visible:
		Log.info("npc", "%s %s" % [name, "appears" if now else "leaves"])
	visible = now
	blocks_movement = now


func talk(player: Node) -> void:
	if not later_flag.is_empty() and GameState.flag(later_flag) and not later_lines.is_empty():
		await Dialog.say(Array(later_lines))
		return
	await super(player)


## Shows the "!" balloon for alert_seconds.
func show_alert() -> void:
	var alert := get_node_or_null(^"Alert") as CanvasItem
	if alert == null:
		push_warning("[npc] %s has no Alert balloon" % name)
		return
	alert.visible = true
	await get_tree().create_timer(alert_seconds).timeout
	alert.visible = false


## Walks straight toward `target` until next to it (or blocked), then faces it.
func walk_next_to(target: Vector2i) -> void:
	for i in 32:
		var d := target - cell()
		if absi(d.x) + absi(d.y) <= 1:
			break
		var dir := Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i(0, signi(d.y))
		if not await step(dir, walk_seconds):
			# Try the other axis once before giving up.
			var other := Vector2i(0, signi(d.y)) if d.x != 0 and d.y != 0 else Vector2i.ZERO
			if other == Vector2i.ZERO or not await step(other, walk_seconds):
				Log.info("npc", "%s blocked on the way to %s" % [name, target])
				break
	face_toward(target)


## Walks toward `target` (onto it if free), for leaving a room.
func walk_to(target: Vector2i) -> void:
	for i in 32:
		var d := target - cell()
		if d == Vector2i.ZERO:
			return
		var first := Vector2i(signi(d.x), 0) if d.x != 0 else Vector2i(0, signi(d.y))
		var second := Vector2i(0, signi(d.y)) if d.x != 0 and d.y != 0 else Vector2i.ZERO
		if await step(first, walk_seconds):
			continue
		if second != Vector2i.ZERO and await step(second, walk_seconds):
			continue
		Log.info("npc", "%s can't reach %s (stopped at %s)" % [name, target, cell()])
		return
