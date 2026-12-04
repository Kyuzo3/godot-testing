class_name WorldRuntime
extends Node
## The world's systems while the game runs. Started by the first WorldMap (there is no world autoload),
## it lives under the scene root and:
## - gives the player its sprite,
## - handles each player step in order: story zones, then trainers' sight, then the grass roll,
## - opens the start menu on Start,
## - runs world battles through fight(), which sends the player home after whiting out,
## - puts the lead creature behind the player on every map (the following partner).
## Its tunables are in world/systems/world_runtime.tscn.

const SCENE := "res://world/systems/world_runtime.tscn"
const PLAYER_FRAMES := "res://world/people/sprites/player_frames.tres"
const PARTNER_SCENE := "res://world/people/partner.tscn"
const HOME_MAP := "res://world/maps/home_1f.tscn"
const HOME_HEAL_SPAWN := &"Heal"

static var instance: WorldRuntime

@export_group("Time of day")
## Hour used for encounter lists and partner moods; -1 reads the system clock.
@export_range(-1, 23) var hour_override: int = -1

@export_group("Player")
## Where the player's sprite sits relative to its tile (16x24 frames stand on the tile's bottom).
@export var player_sprite_offset: Vector2 = Vector2(0, -8)

var rng := RandomNumberGenerator.new()
var encounters := WildEncounters.new()
var menu: WorldStartMenu
var partner: WorldPartner
## Seconds played (shown on the player card).
var play_seconds: float = 0.0
## True from a lost battle until the player is home and healed.
var whiting_out: bool = false


## Starts the runtime once. Called from every WorldMap's _ready.
static func ensure(tree: SceneTree) -> void:
	if instance != null and is_instance_valid(instance):
		return
	var scene := load(SCENE) as PackedScene
	instance = scene.instantiate() as WorldRuntime if scene != null else WorldRuntime.new()
	instance.name = "WorldRuntime"
	# The map is being added right now; the root can't take a new child until the frame ends.
	tree.root.add_child.call_deferred(instance)


func _ready() -> void:
	rng.randomize()
	menu = WorldStartMenu.new()
	menu.name = "StartMenu"
	add_child(menu)
	var player := World.player
	if player == null:
		push_error("[world] no player: WorldRuntime needs Main to call World.setup first")
		return
	_attach_player_sprite(player)
	player.stepped.connect(_on_stepped)
	player.menu_requested.connect(_on_menu_requested)
	World.map_changed.connect(_on_map_changed)
	GameState.party_changed.connect(_refresh_partner)
	if GameState.heal_map.is_empty():
		GameState.set_heal_point(HOME_MAP, HOME_HEAL_SPAWN)
	Log.info("world", "runtime started (hour %d)" % hour())
	if World.map != null:
		_on_map_changed(World.map)


func _process(delta: float) -> void:
	play_seconds += delta


func hour() -> int:
	return hour_override if hour_override >= 0 else int(Time.get_datetime_dict_from_system()["hour"])


func _attach_player_sprite(player: Player) -> void:
	if player.get_node_or_null(^"Sprite") != null:
		return
	var sprite := AnimatedSprite2D.new()
	sprite.name = "Sprite"
	sprite.sprite_frames = load(PLAYER_FRAMES) as SpriteFrames
	sprite.centered = false
	sprite.position = player_sprite_offset
	sprite.animation = &"walk_down"
	player.add_child(sprite)
	player.facing = player.facing
	player.queue_redraw()
	Log.info("world", "player sprite attached")


# --- steps ---------------------------------------------------------------------

func _on_stepped(cell: Vector2i) -> void:
	# Steps a story script makes (walk_tiles while busy) start nothing.
	if not World.input_free() or whiting_out:
		return
	var player := World.player
	for zone: Node in get_tree().get_nodes_in_group(&"story_zones"):
		var z := zone as StoryZone
		if z.wants(cell):
			z.fire(player)
			return
	for node: Node in get_tree().get_nodes_in_group(&"world_trainers"):
		var trainer := node as WorldTrainer
		if trainer.spots(cell):
			trainer.engage(player)
			return
	_roll_encounter(cell)


func _roll_encounter(cell: Vector2i) -> void:
	var map := World.map
	if map == null or not map.is_grass(cell):
		return
	var table := map.encounters as WildEncounterTable
	if table == null:
		Log.info("encounter", "grass step %s: %s has no encounter table" % [cell, map.name])
		return
	if GameState.lead_creature() == null:
		Log.info("encounter", "grass step %s: no creature able to fight, no roll" % cell)
		return
	var wild := encounters.check(table, rng, hour(), cell)
	if wild != null:
		_wild_battle(wild)


func _wild_battle(wild: Creature) -> void:
	World.busy_count += 1
	var result := await fight(BattleRequest.wild(wild))
	Log.info("encounter", "wild battle over: %s" % Battles.Result.keys()[result])
	World.busy_count -= 1


# --- battles -------------------------------------------------------------------

## Runs a world battle. After it, a lost battle (GameState flag whited_out) sends the player home:
## that happens right after this returns, so callers balance World.busy_count and stop touching their
## map when `whiting_out` is true (the map is about to be replaced).
func fight(request: BattleRequest) -> Battles.Result:
	var result: Battles.Result = await Battles.start(request)
	encounters.reset("battle ended")
	if GameState.flag(&"whited_out"):
		if request.loss_continues:
			Log.info("world", "lost a story battle that goes on: healed, no whiteout")
			GameState.set_flag(&"whited_out", false)
			GameState.heal_party("story battle lost")
		else:
			whiting_out = true
			Log.info("world", "whited out: going back to %s at %s" % [GameState.heal_map.get_file(), GameState.heal_spawn])
			_white_out.call_deferred()
	# The lead may have fainted or changed: the partner follows whoever leads now.
	_refresh_partner()
	return result


func _white_out() -> void:
	World.busy_count += 1
	# The battle already said "...whited out!"; this is the trip back.
	await Dialog.say(["{player} hurried back to safety..."])
	if GameState.heal_map.is_empty():
		push_error("[world] whited out with no heal point")
	else:
		await World.go_to(GameState.heal_map, GameState.heal_spawn)
	GameState.heal_party("whited out")
	GameState.set_flag(&"whited_out", false)
	whiting_out = false
	if GameState.heal_map == HOME_MAP:
		await Dialog.say(["MOM: Oh, {player}! You look worn out.", "MOM: Rest a while... There! Everyone's full of energy again."])
	else:
		await Dialog.say(["Your creatures were fully restored."])
	World.busy_count -= 1
	Log.info("world", "whiteout done: at %s %s" % [World.map.name if World.map != null else "?", World.player.cell()])


# --- menu ----------------------------------------------------------------------

func _on_menu_requested() -> void:
	if not World.input_free():
		Log.info("menu", "Start ignored: input is busy")
		return
	menu.open()


# --- partner -------------------------------------------------------------------

func _on_map_changed(map: GameMap) -> void:
	partner = null
	_refresh_partner()
	Log.info("world", "map %s: partner %s" % [map.map_name, partner.creature.display_name() if partner != null else "none"])


## Puts the lead creature behind the player, or removes it when nobody can follow.
func _refresh_partner() -> void:
	var map := World.map
	var player := World.player
	if map == null or player == null:
		return
	var lead := GameState.lead_creature()
	if partner != null and not is_instance_valid(partner):
		partner = null
	if lead == null:
		if partner != null:
			Log.info("partner", "nobody can follow: partner removed")
			partner.queue_free()
			partner = null
		return
	if partner == null:
		var scene := load(PARTNER_SCENE) as PackedScene
		partner = scene.instantiate() as WorldPartner
		partner.name = "Partner"
		map.add_child(partner)
		var behind := player.cell() - player.facing_vector()
		partner.set_cell(behind if not map.is_blocked(behind, partner) else player.cell())
	if partner.creature != lead:
		partner.show_creature(lead)
