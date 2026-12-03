@tool
class_name MapSign
extends MapObject
## A sign, a mailbox, a bookshelf: read with A while facing it.

@export_multiline var lines: PackedStringArray = []
@export var color: Color = Color("a07040")


func can_interact() -> bool:
	return true


func interact(_player: Node) -> void:
	Log.info("sign", "%s read" % name)
	await Dialog.say(Array(lines))


func _draw() -> void:
	draw_rect(Rect2(3, 3, 10, 7), color)
	draw_rect(Rect2(7, 10, 2, 6), color.darkened(0.3))
