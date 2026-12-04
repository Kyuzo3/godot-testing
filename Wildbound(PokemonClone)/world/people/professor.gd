@tool
class_name WorldProfessor
extends WorldPerson
## Professor Linden. Explains, lets the player take one of the three capsules on the table
## (WorldStarterCapsule calls give_starter), and hands over capsules and potions.

@export_group("Gifts")
## Level of the starter.
@export_range(1, 100) var starter_level: int = 5
## Capsules given with the starter.
@export_range(0, 99) var capsules_given: int = 5
## Potions given with the starter (from the aide).
@export_range(0, 99) var potions_given: int = 3


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(&"professor")


func talk(_player: Node) -> void:
	if not GameState.flag(&"prof_intro"):
		await Dialog.say([
			"PROF. LINDEN: Ah, {player}! Right on time.",
			"PROF. LINDEN: I study wild creatures: how they live, and how they bond with people.",
			"PROF. LINDEN: Tall grass is full of them, and it's no place to go alone.",
			"PROF. LINDEN: So! I'd like you to have a partner of your own.",
			"PROF. LINDEN: Three capsules are on the table. Each holds a different creature. Choose one!",
		])
		GameState.set_flag(&"prof_intro")
		return
	if not GameState.flag(&"got_starter"):
		await Dialog.say(["PROF. LINDEN: Take your time. Look at each capsule on the table."])
		return
	var starter := _starter_name()
	if not GameState.flag(&"rival_battled"):
		await Dialog.say(["PROF. LINDEN: %s already looks happy with you!" % starter])
		return
	await Dialog.say([
		"PROF. LINDEN: Bramble Trail lies north of town.",
		"PROF. LINDEN: Weaken a wild creature, then throw a capsule to catch it!",
		"PROF. LINDEN: If your team gets tired, the machine over there will restore them.",
	])


func give_starter(capsule: WorldStarterCapsule) -> void:
	World.busy_count += 1
	var species := capsule.species()
	var creature := Creature.create(species, starter_level, GameState.rng)
	GameState.add_to_party(creature)
	GameState.set_flag(&"starter", capsule.species_id)
	GameState.set_flag(&"got_starter")
	capsule.taken()
	Log.info("story", "starter chosen: %s" % creature.describe())
	await Dialog.say([
		"{player} received %s!" % species.display_name,
		"PROF. LINDEN: A fine choice! Treat %s well, and it will trust you completely." % species.display_name,
		"PROF. LINDEN: Take these capsules too. Throw one at a weakened wild creature to catch it.",
	])
	GameState.add_item(&"capsule", capsules_given)
	await Dialog.say(["{player} received %d Capsules!" % capsules_given, "AIDE PIP: And some Potions from me! They restore a creature's health."])
	GameState.add_item(&"potion", potions_given)
	await Dialog.say(["{player} received %d Potions!" % potions_given])
	World.busy_count -= 1


func _starter_name() -> String:
	var party := GameState.party
	return party[0].display_name() if not party.is_empty() else "Your partner"
