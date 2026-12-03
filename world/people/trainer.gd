@tool
class_name WorldTrainer
extends WorldPerson
## A trainer who battles on sight (REFERENCE §9.1). WorldRuntime asks spots() after each player step:
## if the player stands in the straight line ahead within sight_range, nothing blocking, the trainer
## shows "!", walks up, talks and battles. Once beaten (a flag) it only says after_lines.
## Talking to an unbeaten trainer from any side also starts the battle.

@export_group("Trainer")
## Class shown before the name ("Youngster").
@export var trainer_class: String = "Youngster"
@export var trainer_name: String = "Tobin"
## Tiles straight ahead the trainer watches.
@export_range(1, 8) var sight_range: int = 4
## Team species ids (data/species/<id>.tres), in send-out order.
@export var team_species: Array[StringName] = []
## Level of each team member.
@export var team_levels: PackedInt32Array = []
## Base payout: the prize is this x the level of the last creature (REFERENCE §9.2). Weak classes 16.
@export_range(0, 400) var prize_base: int = 16
## Said before the battle.
@export_multiline var intro_lines: PackedStringArray = []
## Said in battle when beaten.
@export var defeat_line: String = ""
## Said after the battle, and whenever talked to later.
@export_multiline var after_lines: PackedStringArray = []
## Story flag set when beaten; empty uses beat_<name>.
@export var defeated_flag: StringName = &""


func _ready() -> void:
	super()
	if not Engine.is_editor_hint():
		add_to_group(&"world_trainers")


func flag_name() -> StringName:
	return defeated_flag if not defeated_flag.is_empty() else StringName("beat_" + trainer_name.to_snake_case())


func defeated() -> bool:
	return bool(GameState.flag(flag_name()))


## True when the player on `player_cell` is in this trainer's line of sight.
func spots(player_cell: Vector2i) -> bool:
	if defeated() or not visible:
		return false
	var map := World.map
	var dir := facing_vector()
	for i in range(1, sight_range + 1):
		var c := cell() + dir * i
		if c == player_cell:
			Log.info("trainer", "%s %s sees the player %d tiles away at %s" % [trainer_class, trainer_name, i, c])
			return true
		if _blocks_sight(map, c):
			return false
	return false


## Walls, trees and people block sight; ledges and grass don't (REFERENCE §10 default).
func _blocks_sight(map: GameMap, c: Vector2i) -> bool:
	if not map.has_ground(c) or map.tile_data(c, "blocked", false):
		return true
	for obj in map.objects_at(c):
		if obj != self and obj.blocks_movement:
			return true
	return false


## Spotted: "!", walk up, talk, battle.
func engage(player: Node) -> void:
	var p := player as Player
	World.busy_count += 1
	await show_alert()
	await walk_next_to(p.cell())
	p.face_toward(cell())
	await _battle()
	World.busy_count -= 1


func talk(_player: Node) -> void:
	if defeated():
		await Dialog.say(Array(after_lines))
		return
	Log.info("trainer", "%s %s talked to: battle" % [trainer_class, trainer_name])
	World.busy_count += 1
	await _battle()
	World.busy_count -= 1


func _battle() -> void:
	await Dialog.say(Array(intro_lines))
	var request := BattleRequest.trainer("%s %s" % [trainer_class, trainer_name], team(), prize_base)
	request.intro_line = "%s %s wants to battle!" % [trainer_class, trainer_name]
	request.defeat_line = defeat_line
	var result := await WorldRuntime.instance.fight(request)
	if result == Battles.Result.WON and not WorldRuntime.instance.whiting_out:
		GameState.set_flag(flag_name())
		Log.info("trainer", "%s %s beaten: never battles again" % [trainer_class, trainer_name])
		await Dialog.say(Array(after_lines))
	else:
		Log.info("trainer", "%s %s not beaten (%s): will battle again" % [trainer_class, trainer_name, Battles.Result.keys()[result]])


func team() -> Array[Creature]:
	var members: Array[Creature] = []
	for i in team_species.size():
		var species := load(WorldStarterCapsule.SPECIES_DIR % team_species[i]) as Species
		if species == null:
			push_error("[trainer] %s: no species %s" % [trainer_name, team_species[i]])
			continue
		var level := team_levels[i] if i < team_levels.size() else 5
		members.append(Creature.create(species, level, GameState.rng))
	return members
