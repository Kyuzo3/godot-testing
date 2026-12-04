class_name OpeningEvent
extends Node
## Lines that play once when the player is first on this map (the wake-up in the bedroom).

## Set once it has played.
@export var done_flag: StringName = &"woke_up"
@export_multiline var lines: PackedStringArray = []


func _ready() -> void:
	if GameState.flag(done_flag):
		return
	_play.call_deferred()


func _play() -> void:
	while not World.input_free():
		await get_tree().process_frame
	if GameState.flag(done_flag):
		return
	World.busy_count += 1
	GameState.set_flag(done_flag)
	Log.info("story", "%s plays" % name)
	await Dialog.say(Array(lines))
	World.busy_count -= 1
