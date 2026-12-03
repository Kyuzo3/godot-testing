@tool
class_name WorldStarterCapsule
extends MapObject
## One of the three capsules on the professor's table. A while facing it: after the professor's talk,
## shows the creature and asks to take it (Yes first, so a scenario's auto-choice takes it).

const SPECIES_DIR := "res://data/species/%s.tres"

## Species id inside (data/species/<id>.tres).
@export var species_id: StringName = &"leafawn"
## Its type, as said aloud ("grass").
@export var type_word: String = "grass"


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	add_to_group(&"starter_capsules")
	if str(GameState.flag(&"starter")) == String(species_id) or str(GameState.flag(&"rival_starter")) == String(species_id):
		visible = false


func species() -> Species:
	return load(SPECIES_DIR % species_id) as Species


func can_interact() -> bool:
	return visible


func taken() -> void:
	visible = false
	Log.info("story", "capsule %s taken from the table" % species_id)


func interact(_player: Node) -> void:
	var kind := species()
	Log.info("story", "capsule %s looked at (intro %s, starter %s)" % [species_id, GameState.flag(&"prof_intro"), GameState.flag(&"got_starter")])
	if GameState.flag(&"got_starter"):
		await Dialog.say(["It's the capsule holding %s. Prof. Linden is keeping this one." % kind.display_name])
		return
	if not GameState.flag(&"prof_intro"):
		await Dialog.say(["A capsule with a creature inside.", "Better talk to Prof. Linden first."])
		return
	await Dialog.say(["It's %s, the %s-type creature!" % [kind.display_name, type_word]])
	var pick := await Dialog.choose("Will you take %s?" % kind.display_name, ["Yes", "No"])
	if pick != 0:
		Log.info("story", "starter %s declined" % species_id)
		await Dialog.say(["Think it over carefully."])
		return
	var professor := get_tree().get_first_node_in_group(&"professor") as WorldProfessor
	if professor == null:
		push_error("[story] no professor on the map to give %s" % species_id)
		return
	await professor.give_starter(self)
