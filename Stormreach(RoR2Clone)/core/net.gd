extends Node
## Autoload `Net`: sessions, players, and the few calls every networked part goes through.
##
## Trust model (agreed with the developer): smooth clients over cheat-proofing.
## - Each player's machine owns its hero: movement, aim, skills and the hits its attacks land.
##   The host accepts those hits as sent. Nothing is rewound or re-checked.
## - A hit on a hero is decided by that hero's machine (it sees the projectile where the player sees it).
## - The host owns the world: monsters, the director, chests, pickups, the teleporter.
## - Offline (no session) every call works locally, so single player is unchanged.
##
## Command line (tests, quick starts): -- --net=host | --net=join:127.0.0.1 [--hero=ranger|engineer]
##   [--players=N: the host starts the game once N players are in] [--name=Name] [--bind=127.0.0.1]

signal players_changed
signal session_failed(reason: String)
signal session_ended(reason: String)
## Host and clients: every player has loaded the stage. World spawns and snapshots wait for it.
signal everyone_loaded

const DEFAULT_PORT := 24680
const MAIN_SCENE := "res://main.tscn"
const LOBBY_SCENE := "res://ui/lobby.tscn"
## Hero kinds players can pick, by id.
const HEROES := {
	"ranger": "res://hero/hero.tscn",
	"engineer": "res://heroes/engineer/engineer.tscn",
}

## Most players in one session.
@export_range(1, 16) var max_players: int = 4

## peer id -> {"name": String, "hero": String}
var players: Dictionary = {}
var local_name: String = "Player"
var local_hero: String = "ranger"
var in_game: bool = false
## Host only: start the game by itself once this many players are in (0 = wait for start_game()).
var auto_start_players: int = 0
## Host only: the address to listen on (empty = every network card). Local tests use 127.0.0.1.
var bind_address: String = ""
## Port from the command line (tests run several sessions side by side).
var port_arg: int = DEFAULT_PORT
## Seed every machine uses for the stage layout (chests, teleporter spot), so they match. 0 offline.
var run_seed: int = 0
## True once every player has the stage loaded (always true offline: see ready_to_play()).
var everyone_in: bool = false
var _loaded: Dictionary = {}
var _counter: int = 0


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _fail("could not reach the host"))
	multiplayer.server_disconnected.connect(func() -> void: _end("the host left"))
	_read_command_line()


# --- State --------------------------------------------------------------------------------------

## True in a real session (host or client); false offline.
func online() -> bool:
	return multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## The host, or offline.
func is_host() -> bool:
	return not online() or multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if online() else 1


func player_count() -> int:
	return maxi(players.size(), 1)


func hero_kind(peer: int) -> String:
	return players.get(peer, {}).get("hero", "ranger")


func peer_label(peer: int) -> String:
	return "%s (%d)" % [players.get(peer, {}).get("name", "?"), peer]


# --- Sessions -----------------------------------------------------------------------------------

func host(port: int = DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if not bind_address.is_empty():
		peer.set_bind_ip(bind_address)
	var err := peer.create_server(port, max_players - 1)
	if err != OK:
		_fail("could not host on port %d: %s" % [port, error_string(err)])
		return false
	multiplayer.multiplayer_peer = peer
	players = {1: {"name": local_name, "hero": local_hero}}
	Log.info("net", "hosting on port %d as %s with %s" % [port, local_name, local_hero])
	players_changed.emit()
	return true


func join(address: String, port: int = DEFAULT_PORT) -> bool:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		_fail("could not connect to %s:%d: %s" % [address, port, error_string(err)])
		return false
	multiplayer.multiplayer_peer = peer
	Log.info("net", "joining %s:%d as %s with %s" % [address, port, local_name, local_hero])
	return true


func leave(reason: String = "left") -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	in_game = false
	run_seed = 0
	everyone_in = false
	_loaded.clear()
	Log.info("net", "session closed: %s" % reason)


## Host: everyone loads the stage.
func start_game() -> void:
	if not is_host():
		push_warning("[net] start_game() on a client")
		return
	Log.info("net", "starting the game with %d players: %s" % [players.size(), players])
	_begin.rpc(players, randi() | 1)


@rpc("authority", "call_local", "reliable")
func _begin(final_players: Dictionary, seed_value: int) -> void:
	players = final_players
	run_seed = seed_value
	everyone_in = false
	_loaded.clear()
	in_game = true
	Log.info("net", "game begins (I am %s)" % peer_label(my_id()))
	get_tree().change_scene_to_file(MAIN_SCENE)


func _on_connected() -> void:
	Log.info("net", "connected as peer %d" % multiplayer.get_unique_id())
	_register.rpc_id(1, local_name, local_hero)


@rpc("any_peer", "reliable")
func _register(player_name: String, hero: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	if in_game:
		Log.info("net", "%s refused: the game already started" % player_name)
		multiplayer.multiplayer_peer.disconnect_peer(peer)
		return
	players[peer] = {"name": player_name, "hero": hero if HEROES.has(hero) else "ranger"}
	Log.info("net", "%s joined with %s (%d players)" % [peer_label(peer), players[peer].hero, players.size()])
	_set_players.rpc(players)
	if auto_start_players > 0 and players.size() >= auto_start_players:
		start_game()


@rpc("authority", "call_local", "reliable")
func _set_players(list: Dictionary) -> void:
	players = list
	players_changed.emit()


func _on_peer_connected(peer: int) -> void:
	Log.info("net", "peer %d connected" % peer)


func _on_peer_disconnected(peer: int) -> void:
	Log.info("net", "%s disconnected" % peer_label(peer))
	if multiplayer.is_server():
		players.erase(peer)
		_set_players.rpc(players)
		_loaded.erase(peer)
		_check_loaded()
	var main := get_tree().current_scene
	if main != null and main.has_method(&"on_player_left"):
		main.call(&"on_player_left", peer)


func _fail(reason: String) -> void:
	Log.info("net", "session failed: %s" % reason)
	session_failed.emit(reason)


func _end(reason: String) -> void:
	Log.info("net", "session ended: %s" % reason)
	leave(reason)
	if get_tree().current_scene != null and get_tree().current_scene.scene_file_path != LOBBY_SCENE:
		get_tree().change_scene_to_file.call_deferred(LOBBY_SCENE)
	session_ended.emit(reason)


# --- Loading -----------------------------------------------------------------------------------

## True offline, or online once every player has loaded the stage.
func ready_to_play() -> bool:
	return not online() or everyone_in


## Waits until ready_to_play().
func wait_for_everyone() -> void:
	if not ready_to_play():
		await everyone_loaded


## Main calls this once its stage is up.
func report_loaded() -> void:
	if online():
		_peer_loaded.rpc_id(1)


@rpc("any_peer", "call_local", "reliable")
func _peer_loaded() -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	_loaded[peer if peer != 0 else 1] = true
	Log.info("net", "%s has the stage loaded (%d/%d)" % [peer_label(peer if peer != 0 else 1), _loaded.size(), players.size()])
	_check_loaded()


func _check_loaded() -> void:
	if in_game and not everyone_in and multiplayer.is_server() and _loaded.size() >= players.size():
		_all_loaded.rpc()


@rpc("authority", "call_local", "reliable")
func _all_loaded() -> void:
	everyone_in = true
	Log.info("net", "everyone is in: the run starts")
	everyone_loaded.emit()


# --- Spawning -----------------------------------------------------------------------------------

## A name no other machine will use, for nodes spawned at runtime.
func unique_name(prefix: String) -> String:
	_counter += 1
	return "%s_%d_%d" % [prefix, my_id(), _counter]


## Creates a scene on every machine (or just here offline), owned by `owner_peer`.
## Call it on the machine that decides the spawn: the host for the world, a player for their own things.
## The new node gets `net_setup(data)` called before it enters the tree, if it has one.
func spawn(scene_path: String, parent: Node, node_name: String, xform: Transform3D, owner_peer: int = 1, data: Dictionary = {}) -> Node:
	if online():
		_spawn.rpc(scene_path, parent.get_path(), node_name, xform, owner_peer, data)
		return parent.get_node_or_null(NodePath(node_name))
	return _make(scene_path, parent, node_name, xform, owner_peer, data)


@rpc("any_peer", "call_local", "reliable")
func _spawn(scene_path: String, parent_path: NodePath, node_name: String, xform: Transform3D, owner_peer: int, data: Dictionary) -> void:
	var parent := get_node_or_null(parent_path)
	if parent == null:
		push_warning("[net] spawn of %s: no parent %s here" % [node_name, parent_path])
		return
	_make(scene_path, parent, node_name, xform, owner_peer, data)


func _make(scene_path: String, parent: Node, node_name: String, xform: Transform3D, owner_peer: int, data: Dictionary) -> Node:
	var scene := load(scene_path) as PackedScene
	if scene == null:
		push_error("[net] cannot load %s" % scene_path)
		return null
	var node := scene.instantiate()
	node.name = node_name
	node.set_multiplayer_authority(owner_peer, true)
	if node.has_method(&"net_setup"):
		node.call(&"net_setup", data)
	parent.add_child(node, true)
	if node is Node3D:
		(node as Node3D).global_transform = xform
	return node


## An RNG for the stage layout: seeded from the run seed online (same on every machine), random offline.
func layout_rng(salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	if online() and run_seed != 0:
		rng.seed = hash([run_seed, salt])
	else:
		rng.randomize()
	return rng


## Removes a node on every machine (or here offline).
func despawn(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if online():
		_despawn.rpc(node.get_path())
	else:
		node.queue_free()


@rpc("any_peer", "call_local", "reliable")
func _despawn(path: NodePath) -> void:
	var node := get_node_or_null(path)
	if node != null:
		node.queue_free()


## Shows `shot` on every other machine as a copy (see Projectile.is_copy).
func echo_projectile(shot: Projectile, from: Vector3, toward: Vector3, damage: DamageInfo, homing: Actor) -> void:
	if shot.scene_file_path.is_empty():
		push_warning("[net] a projectile with no scene file cannot be shown on other machines")
		return
	_echo_projectile.rpc(shot.scene_file_path, from, toward, shot.speed, shot.lifetime,
		damage.attacker.get_path(), homing.get_path() if homing != null and homing.is_inside_tree() else NodePath(),
		damage.amount, damage.source, damage.proc_coefficient, damage.crit, shot.homing_turn_rate)


@rpc("any_peer", "reliable")
func _echo_projectile(scene_path: String, from: Vector3, toward: Vector3, speed: float, lifetime: float,
		attacker_path: NodePath, homing_path: NodePath, amount: float, source: StringName, proc: float, crit: bool, turn_rate: float) -> void:
	var scene := load(scene_path) as PackedScene
	var main := get_tree().current_scene
	if scene == null or main == null:
		return
	var shot := scene.instantiate() as Projectile
	if shot == null:
		return
	var info := DamageInfo.new()
	info.attacker = find(attacker_path) as Actor
	if info.attacker == null:
		shot.free()
		return
	info.amount = amount
	info.source = source
	info.proc_coefficient = proc
	info.crit = crit
	shot.is_copy = true
	# The attacker's copy may go first (a monster dies): the shot must not name a freed node.
	info.attacker.tree_exiting.connect(func() -> void: info.attacker = null, CONNECT_ONE_SHOT)
	shot.speed = speed
	shot.lifetime = lifetime
	shot.homing_turn_rate = turn_rate
	main.add_child(shot)
	shot.launch(from, toward, info, find(homing_path) as Actor)


## The node at `path` here, or null (it may be gone already).
func find(path: NodePath) -> Node:
	return get_node_or_null(path) if not path.is_empty() else null


# --- Copies for show --------------------------------------------------------------------------

## Shows a scene on every other machine, for show only (a skill's zone, a boss's shard, a tracer).
## The copy gets `is_copy = true` if it has that property, before it enters the tree; then it is put at
## `xform` under the current scene and `setup` is called on it with `args` (no Nodes: send paths).
## A copy never deals damage, except a monster's attack to this machine's own hero (Projectile rule).
## `node_name` names the copy (so the owner can reach it by rpc); empty lets Godot pick.
func show_copy(scene_path: String, xform: Transform3D, setup: StringName = &"", args: Array = [], node_name: String = "") -> void:
	if online():
		_show_copy.rpc(scene_path, xform, setup, args, node_name)


@rpc("any_peer", "reliable")
func _show_copy(scene_path: String, xform: Transform3D, setup: StringName, args: Array, node_name: String) -> void:
	var scene := load(scene_path) as PackedScene
	var main := get_tree().current_scene
	if scene == null or main == null:
		push_warning("[net] cannot show a copy of %s" % scene_path)
		return
	var node := scene.instantiate()
	if &"is_copy" in node:
		node.set(&"is_copy", true)
	if not node_name.is_empty():
		node.name = node_name
	main.add_child(node)
	if node is Node3D:
		(node as Node3D).global_transform = xform
	if setup != &"" and node.has_method(setup):
		node.callv(setup, args)


# --- Command line -------------------------------------------------------------------------------

func _read_command_line() -> void:
	var net_arg := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--net="):
			net_arg = arg.trim_prefix("--net=")
		elif arg.begins_with("--hero="):
			local_hero = arg.trim_prefix("--hero=")
		elif arg.begins_with("--players="):
			auto_start_players = int(arg.trim_prefix("--players="))
		elif arg.begins_with("--name="):
			local_name = arg.trim_prefix("--name=")
		elif arg.begins_with("--port="):
			port_arg = int(arg.trim_prefix("--port="))
		elif arg.begins_with("--bind="):
			bind_address = arg.trim_prefix("--bind=")
	if net_arg.is_empty():
		return
	if local_name == "Player":
		local_name = "Host" if net_arg == "host" else "Client"
	# Wait a frame so the main scene is up before a session changes scenes.
	await get_tree().process_frame
	if net_arg == "host":
		host(port_arg)
		if auto_start_players <= 1:
			start_game()
	elif net_arg.begins_with("join:"):
		join(net_arg.trim_prefix("join:"), port_arg)
