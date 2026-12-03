@tool
class_name Npc
extends GridWalker
## A person the player can talk to. Plain NPCs say their lines; story NPCs extend this and override talk().

## What this person says, one text box per line. {player} and {rival} are replaced.
@export_multiline var lines: PackedStringArray = []
## Turn to face the player when talked to.
@export var faces_player: bool = true


func can_interact() -> bool:
	return true


func interact(player: Node) -> void:
	var facing_before := facing
	if faces_player:
		face_toward((player as GridWalker).cell())
	Log.info("npc", "%s talks" % name)
	await talk(player)
	if faces_player:
		facing = facing_before


## Override for story people. The default says `lines`.
func talk(_player: Node) -> void:
	if lines.is_empty():
		push_warning("[npc] %s has nothing to say" % name)
		return
	await Dialog.say(Array(lines))
