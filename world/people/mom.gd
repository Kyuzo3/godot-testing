@tool
class_name WorldMom
extends WorldPerson
## Mom. She stops the player on the way out the first time (a StoryZone by the door calls stop_player)
## with the running-shoes tip, and later heals the party and makes home the heal point.

## Spawn on this map where the player comes back to after whiting out.
@export var heal_spawn: StringName = &"Heal"
## This map's scene, for the heal point.
@export_file("*.tscn") var home_map: String = "res://world/maps/home_1f.tscn"


func talk(player: Node) -> void:
	if not GameState.flag(&"met_mom"):
		await _intro(player)
		return
	if GameState.party.is_empty():
		await Dialog.say(["MOM: Professor Linden is waiting at his lab, {player}.", "MOM: It's the big building at the south of town!"])
		return
	await Dialog.say(["MOM: {player}! You look a little tired.", "MOM: Sit down and rest a moment..."])
	GameState.heal_party("Mom")
	GameState.set_heal_point(home_map, heal_spawn)
	await Dialog.say(["MOM: There! Everyone's full of energy again.", "MOM: Come home whenever you need a rest!"])


## The StoryZone by the door: Mom calls the player before they leave the first time.
func stop_player(player: Node) -> void:
	World.busy_count += 1
	Log.info("story", "Mom stops the player on the way out")
	(player as GridWalker).face_toward(cell())
	await _intro(player)
	World.busy_count -= 1


func _intro(player: Node) -> void:
	face_toward((player as GridWalker).cell())
	await Dialog.say([
		"MOM: Oh, {player}! Good morning, sleepyhead.",
		"MOM: Professor Linden came by. He wants to see you at his lab, south of town.",
		"MOM: And look at your new running shoes! Hold B while you walk to run.",
		"MOM: Be careful out there, and come home if you get tired. I'll fix you right up!",
	])
	GameState.set_flag(&"met_mom")
	GameState.set_heal_point(home_map, heal_spawn)
