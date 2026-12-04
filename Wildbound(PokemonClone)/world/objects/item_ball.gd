@tool
class_name WorldItemBall
extends MapObject
## An item lying on the ground. A while facing it puts it in the bag; a story flag keeps it gone.

## Item id in the bag (GameState.bag).
@export var item_id: StringName = &"potion"
@export_range(1, 99) var count: int = 1
## Story flag set once picked up; must be unique per item ball.
@export var picked_flag: StringName = &""


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	if picked_flag.is_empty():
		push_error("[item] %s has no picked_flag" % name)
	elif GameState.flag(picked_flag):
		queue_free()


func can_interact() -> bool:
	return true


func interact(_player: Node) -> void:
	Log.info("item", "picked up %d %s (%s)" % [count, item_id, picked_flag])
	GameState.add_item(item_id, count)
	if not picked_flag.is_empty():
		GameState.set_flag(picked_flag)
	visible = false
	blocks_movement = false
	var item_name := String(item_id).capitalize()
	await Dialog.say(["{player} found %s!" % (item_name if count == 1 else "%d %ss" % [count, item_name])])
	queue_free()
