class_name Main
extends Node3D
## One stage of a run: the stage, the heroes, the director, the interactable spawner and the HUD.
## Starts the run, puts the heroes at the stage's HeroSpawn, and ends the run when the stage is cleared.
## Offline the scene's own Hero is the player. Online it is replaced by one hero per player
## (Hero_<peer>, the kind each picked), made the same way on every machine and owned by that player.

## Distance between heroes standing at the spawn, in meters.
@export_range(0.5, 10.0, 0.5) var spawn_spacing: float = 2.5

@onready var stage: Stage = $Stage
## This machine's hero.
var hero: Hero


func _enter_tree() -> void:
	# Before any child is ready, so the heroes register with a fresh run.
	Run.start_run()
	if _per_player():
		var placeholder := get_node_or_null(^"Hero")
		if placeholder != null:
			remove_child(placeholder)
			placeholder.free()


func _ready() -> void:
	var spawn := stage.hero_spawn()
	if _per_player():
		_spawn_heroes(spawn)
	else:
		hero = $Hero as Hero
		_place(hero, spawn, 0)
	Run.stage_cleared.connect(_on_stage_cleared)
	Run.set_objective("Find the teleporter")
	Net.report_loaded()
	Log.info("main", "stage %s started, %d hero(es) at (%.0f, %.0f, %.0f)" % [stage.name, Run.heroes.size(), spawn.origin.x, spawn.origin.y, spawn.origin.z])


## Online, or offline after the lobby (the hero picked there). Scenarios keep the scene's Hero.
func _per_player() -> bool:
	return Net.online() or not Net.players.is_empty()


func _spawn_heroes(spawn: Transform3D) -> void:
	var peers: Array = Net.players.keys()
	peers.sort()
	for i in peers.size():
		var peer: int = peers[i]
		var kind := Net.hero_kind(peer)
		var path: String = Net.HEROES.get(kind, Net.HEROES["ranger"])
		if not ResourceLoader.exists(path):
			push_warning("[main] hero %s has no scene at %s: using the ranger" % [kind, path])
			path = Net.HEROES["ranger"]
		var h := (load(path) as PackedScene).instantiate() as Hero
		h.name = "Hero_%d" % peer
		h.set_multiplayer_authority(peer, true)
		add_child(h)
		_place(h, spawn, i)
		Log.info("main", "spawned %s for %s (%s)" % [h.name, Net.peer_label(peer), "mine" if peer == Net.my_id() else "remote"])
		if peer == Net.my_id():
			hero = h


func _place(h: Hero, spawn: Transform3D, index: int) -> void:
	var side := spawn.basis.x * spawn_spacing * (index - 0.0)
	h.global_position = spawn.origin + side
	h.look_at_angles(rad_to_deg(spawn.basis.get_euler().y), -10.0)


## Net calls this when a player leaves: their hero goes on every machine.
func on_player_left(peer: int) -> void:
	var h := get_node_or_null(NodePath("Hero_%d" % peer))
	if h != null:
		Log.info("main", "%s left: removing their hero" % Net.peer_label(peer))
		h.queue_free()


func _on_stage_cleared() -> void:
	Run.end_run(true, "stage cleared through the teleporter")
