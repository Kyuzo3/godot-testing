@tool
class_name WorldRival
extends WorldPerson
## The rival in the lab. Once the player has a starter he appears by the door; a StoryZone calls
## challenge(): he takes the starter strong against the player's and battles (losing doesn't end the
## game), then storms out.

## The starter strong against each starter.
const STRONG_AGAINST := {&"leafawn": &"emberkit", &"emberkit": &"ripplet", &"ripplet": &"leafawn"}

@export_group("Battle")
## Level of the rival's creature.
@export_range(1, 100) var creature_level: int = 5
## Prize base payout (REFERENCE §9.2: rival about 80-100).
@export_range(0, 400) var prize_base: int = 80
## Where he leaves the room (the exit mat).
@export var exit_cell: Vector2i = Vector2i.ZERO


func challenge(player: Node) -> void:
	var p := player as Player
	World.busy_count += 1
	Log.info("story", "rival challenge at the lab door (player at %s)" % p.cell())
	await show_alert()
	await walk_next_to(p.cell())
	p.face_toward(cell())
	var mine: StringName = STRONG_AGAINST.get(StringName(str(GameState.flag(&"starter"))), &"emberkit")
	var species := load(WorldStarterCapsule.SPECIES_DIR % mine) as Species
	await Dialog.say([
		"{rival}: Hold it, {player}!",
		"{rival}: The professor gave YOU a partner? Then I'm taking one too!",
	])
	for node: Node in get_tree().get_nodes_in_group(&"starter_capsules"):
		var capsule := node as WorldStarterCapsule
		if capsule.species_id == mine:
			capsule.taken()
	GameState.set_flag(&"rival_starter", mine)
	Log.info("story", "rival takes %s (strong against %s)" % [mine, GameState.flag(&"starter")])
	await Dialog.say(["{rival} took %s from the table!" % species.display_name, "{rival}: Mine beats yours. Let's settle it right now!"])
	var team: Array[Creature] = [Creature.create(species, creature_level, GameState.rng)]
	var request := BattleRequest.trainer(GameState.rival_name, team, prize_base)
	request.intro_line = "%s wants to battle!" % GameState.rival_name
	request.defeat_line = "%s: No way... beginner's luck!" % GameState.rival_name
	request.loss_continues = true
	var result := await WorldRuntime.instance.fight(request)
	var won := result == Battles.Result.WON
	GameState.set_flag(&"rival_result", &"won" if won else &"lost")
	Log.info("story", "rival battle %s: the story goes on either way" % ("won" if won else "lost"))
	if won:
		await Dialog.say(["{rival}: Tch. Don't get used to winning, {player}."])
	else:
		await Dialog.say(["{rival}: Ha! Told you mine was stronger."])
	await Dialog.say(["{rival}: I'm going to be the toughest trainer anywhere. Just watch me!"])
	await walk_to(exit_cell)
	GameState.set_flag(&"rival_battled")
	GameState.heal_party("Prof. Linden after the rival battle")
	await Dialog.say([
		"PROF. LINDEN: My, what a racket! That boy is always in such a hurry.",
		"PROF. LINDEN: Let me patch up your partner... There, good as new.",
	])
	World.busy_count -= 1
