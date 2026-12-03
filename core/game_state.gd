extends Node
## Autoload `GameState`: everything about the player's progress. The party, the bag, money,
## story flags, names and where to go back to after losing.

signal party_changed
signal money_changed(money: int)
signal bag_changed
signal flag_changed(flag: StringName, value: Variant)

const PARTY_MAX := 6

var player_name: String = "Rin"
var rival_name: String = "Corvin"
var money: int = 3000
var party: Array[Creature] = []
## Item id -> count.
var bag: Dictionary = {}
var flags: Dictionary = {}
## Where the player goes after losing every battle: a map scene path and a spawn marker name.
var heal_map: String = ""
var heal_spawn: StringName = &""
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.randomize()


func new_game() -> void:
	party.clear()
	bag.clear()
	flags.clear()
	money = 3000
	Log.info("state", "new game: %s, money %d" % [player_name, money])
	party_changed.emit()
	bag_changed.emit()
	money_changed.emit(money)


func add_to_party(creature: Creature) -> bool:
	if party.size() >= PARTY_MAX:
		Log.info("state", "party full: %s not added" % creature.display_name())
		return false
	if creature.original_trainer.is_empty():
		creature.original_trainer = player_name
	party.append(creature)
	Log.info("state", "party +%s (%d/%d)" % [creature.describe(), party.size(), PARTY_MAX])
	party_changed.emit()
	return true


## First creature that can still fight, or null.
func lead_creature() -> Creature:
	for c in party:
		if not c.is_fainted():
			return c
	return null


func heal_party(reason: String) -> void:
	for c in party:
		c.heal_fully()
	Log.info("state", "party healed (%s)" % reason)
	party_changed.emit()


func add_money(amount: int, reason: String) -> void:
	money = maxi(money + amount, 0)
	Log.info("state", "money %+d (%s), now %d" % [amount, reason, money])
	money_changed.emit(money)


func add_item(id: StringName, count: int = 1) -> void:
	bag[id] = bag.get(id, 0) + count
	Log.info("state", "bag +%d %s, now %d" % [count, id, bag[id]])
	bag_changed.emit()


func use_item(id: StringName) -> bool:
	if bag.get(id, 0) <= 0:
		Log.info("state", "bag has no %s" % id)
		return false
	bag[id] -= 1
	if bag[id] == 0:
		bag.erase(id)
	bag_changed.emit()
	return true


func flag(name: StringName) -> Variant:
	return flags.get(name, false)


func set_flag(name: StringName, value: Variant = true) -> void:
	flags[name] = value
	Log.info("state", "flag %s = %s" % [name, value])
	flag_changed.emit(name, value)


func set_heal_point(map_path: String, spawn: StringName) -> void:
	heal_map = map_path
	heal_spawn = spawn
	Log.info("state", "heal point set: %s at %s" % [map_path.get_file(), spawn])
