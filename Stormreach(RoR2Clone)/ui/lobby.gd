extends Control
## The first screen: pick a name and a hero, then play alone, host, or join a host by address.
## The host sees who joined and starts the run for everyone. Net does the work; this only shows it.

const MAIN_SCENE := "res://main.tscn"

@onready var name_edit: LineEdit = $Panel/NameRow/NameEdit
@onready var hero_pick: OptionButton = $Panel/HeroRow/HeroPick
@onready var single_button: Button = $Panel/SinglePlayer
@onready var host_button: Button = $Panel/Host
@onready var address_edit: LineEdit = $Panel/JoinRow/AddressEdit
@onready var join_button: Button = $Panel/JoinRow/Join
@onready var players_label: Label = $Panel/Players
@onready var start_button: Button = $Panel/Start
@onready var status_label: Label = $Panel/Status

var _kinds: Array = []


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	name_edit.text = Net.local_name
	_kinds = Net.HEROES.keys()
	for kind: String in _kinds:
		hero_pick.add_item(kind.capitalize())
	hero_pick.select(maxi(_kinds.find(Net.local_hero), 0))
	single_button.pressed.connect(_on_single)
	host_button.pressed.connect(_on_host)
	join_button.pressed.connect(_on_join)
	start_button.pressed.connect(func() -> void: Net.start_game())
	Net.players_changed.connect(_show_players)
	Net.session_failed.connect(_on_session_problem)
	Net.session_ended.connect(_on_session_problem)
	_show_players()
	Log.info("lobby", "open (%s)" % ("in a session" if Net.online() else "offline"))


func _take_choices() -> void:
	Net.local_name = name_edit.text.strip_edges() if not name_edit.text.strip_edges().is_empty() else "Player"
	Net.local_hero = _kinds[hero_pick.selected]


func _on_single() -> void:
	_take_choices()
	Log.info("lobby", "single player as %s" % Net.local_hero)
	Net.leave("single player")
	Net.players = {1: {"name": Net.local_name, "hero": Net.local_hero}}
	get_tree().change_scene_to_file(MAIN_SCENE)


func _on_host() -> void:
	_take_choices()
	if Net.host():
		status_label.text = "Hosting on port %d. Friends join with your address." % Net.DEFAULT_PORT
		_lock_choices()


func _on_join() -> void:
	_take_choices()
	if Net.join(address_edit.text.strip_edges()):
		status_label.text = "Connecting to %s ..." % address_edit.text
		_lock_choices()


func _lock_choices() -> void:
	_set_choices_enabled(false)


func _set_choices_enabled(on: bool) -> void:
	for c: Control in [name_edit, hero_pick, single_button, host_button, address_edit, join_button]:
		if c is BaseButton:
			(c as BaseButton).disabled = not on
		else:
			(c as LineEdit).editable = on


func _show_players() -> void:
	start_button.visible = Net.online() and multiplayer.is_server()
	if Net.players.is_empty():
		players_label.text = ""
		return
	var lines: PackedStringArray = ["Players:"]
	for peer: int in Net.players:
		lines.append("  %s  %s%s" % [Net.players[peer].name, String(Net.players[peer].hero).capitalize(), "  (host)" if peer == 1 else ""])
	players_label.text = "\n".join(lines)
	if Net.online() and not multiplayer.is_server():
		status_label.text = "Connected. Waiting for the host to start."


func _on_session_problem(reason: String) -> void:
	status_label.text = "Session: %s" % reason
	_set_choices_enabled(true)
	start_button.visible = false
