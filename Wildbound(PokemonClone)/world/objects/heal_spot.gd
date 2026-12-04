@tool
class_name WorldHealSpot
extends MapObject
## A machine that heals the party and makes this spot the place to come back to after whiting out.

## This map's scene, for the heal point.
@export_file("*.tscn") var heal_map: String = ""
## Spawn marker on that map where the player comes back to.
@export var heal_spawn: StringName = &"Heal"
@export_multiline var lines: PackedStringArray = []


func can_interact() -> bool:
	return true


func interact(_player: Node) -> void:
	if GameState.party.is_empty():
		await Dialog.say(["A machine for restoring creatures. Nothing to restore yet."])
		return
	Log.info("story", "%s used" % name)
	await Dialog.say(Array(lines))
	GameState.heal_party(name)
	GameState.set_heal_point(heal_map, heal_spawn)
	await Dialog.say(["Your creatures were fully restored!"])
