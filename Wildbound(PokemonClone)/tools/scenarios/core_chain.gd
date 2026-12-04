## The skeleton's proof on the test field: walk, walls block, a tap turns, A talks and reads,
## a ledge hops one way, a door changes maps and back, and a battle starts and returns a result.
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/core_chain.gd -Seconds 60
extends Scenario


func run() -> void:
	var p := player()

	step("walk and walls")
	await place(Vector2i(5, 7), GridWalker.Facing.DOWN)
	check(await walk(Vector2i.LEFT, 3) == 3 and p.cell() == Vector2i(2, 7), "walked 3 tiles left to %s" % p.cell())
	await walk(Vector2i.LEFT, 3, 2.0)
	check(p.cell() == Vector2i(1, 7), "the wall stops the player at %s" % p.cell())

	step("a tap turns without walking")
	await place(Vector2i(5, 7), GridWalker.Facing.DOWN)
	await tap(&"move_up")
	await frames(10)
	check(p.facing == GridWalker.Facing.UP and p.cell() == Vector2i(5, 7), "tap up turned the player (cell %s)" % p.cell())

	step("talk and read")
	var lines: Array[String] = []
	var listen := func(text: String) -> void: lines.append(text)
	Dialog.line_shown.connect(listen)
	await place(Vector2i(5, 5), GridWalker.Facing.UP)
	await tap(&"a")
	await wait_free()
	check(lines.size() == 2 and lines[0].contains(GameState.player_name), "the villager said 2 lines with the player's name: %s" % [lines])
	lines.clear()
	await place(Vector2i(8, 5), GridWalker.Facing.UP)
	await tap(&"a")
	await wait_free()
	check(lines == ["TEST FIELD"], "the sign reads %s" % [lines])
	Dialog.line_shown.disconnect(listen)

	step("ledge")
	await place(Vector2i(4, 9), GridWalker.Facing.DOWN)
	await walk(Vector2i.DOWN, 1)
	check(p.cell() == Vector2i(4, 11), "hopped down the ledge to %s" % p.cell())
	await walk(Vector2i.UP, 1, 1.5)
	check(p.cell() == Vector2i(4, 11), "can't climb back up the ledge (%s)" % p.cell())

	step("door to the room and back")
	await place(Vector2i(3, 3), GridWalker.Facing.UP)
	await walk(Vector2i.UP, 1)
	await wait_free()
	check(World.map.map_name == "Test Room" and p.cell() == Vector2i(3, 5), "entered the room at %s" % p.cell())
	await walk(Vector2i.DOWN, 1)
	await wait_free()
	check(World.map.map_name == "Test Field" and p.cell() == Vector2i(3, 3), "back on the field at %s" % p.cell())

	step("battle")
	GameState.party.clear()
	GameState.add_to_party(Creature.create(load("res://data/species/ripplet.tres") as Species, 7, GameState.rng))
	var foe := Creature.create(load("res://data/species/nibblet.tres") as Species, 3, GameState.rng)
	check(foe.max_hp() == foe.hp and foe.max_hp() > 10, "a level 3 creature has %d HP" % foe.max_hp())
	var result: Battles.Result = await Battles.start(BattleRequest.wild(foe))
	check(result == Battles.Result.WON and not Battles.active, "the battle returned %s" % Battles.Result.keys()[result])
