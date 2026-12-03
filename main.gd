class_name Main
extends Node2D
## Builds the level, the hero, the camera and the HUD, and runs the level flow:
## death and retry, the goal, the time bonus and the victory screen.

enum Phase { PLAYING, TIME_BONUS, VICTORY, GAME_OVER }

const LEVEL_FILE := "res://level/level_1.txt"
const PLAYER_TUNING: PlayerTuning = preload("res://player/player_tuning.tres")
const BONUS_TICK := 0.012

var phase: Phase = Phase.PLAYING
var level: Level
var player: Player
var camera: Camera2D
var hud: Hud
var _bonus_accum: float = 0.0
var _time_bonus: int = 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("8fd3ff"))
	var parallax := Parallax2D.new()
	parallax.scroll_scale = Vector2(0.4, 1.0)
	parallax.z_index = -10
	var backdrop := Backdrop.new()
	parallax.add_child(backdrop)
	add_child(parallax)

	level = Level.new()
	level.name = "Level"
	add_child(level)
	level.build(LEVEL_FILE)
	backdrop.width = level.width_px
	backdrop.height = level.height_px

	player = Player.new()
	player.name = "Player"
	player.tuning = PLAYER_TUNING
	player.position = level.start_position
	player.right_limit = level.width_px
	player.death_y = level.height_px + 32.0
	if level.fort != null:
		player.fort_door_x = level.fort.door_x
	add_child(player)
	player.died.connect(_on_player_died)
	player.reached_fort.connect(_on_player_reached_fort)

	var view := get_viewport_rect().size
	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(level.width_px)
	camera.limit_bottom = int(level.height_px)
	camera.position = Vector2(view.x * 0.5, level.height_px - view.y * 0.5)
	add_child(camera)
	camera.make_current()

	hud = Hud.new()
	add_child(hud)
	hud.confirm_pressed.connect(_on_confirm)
	Game.time_up.connect(_on_time_up)
	Game.start_level()


func _process(delta: float) -> void:
	_follow_player()
	if phase == Phase.TIME_BONUS:
		_bonus_accum += delta
		while phase == Phase.TIME_BONUS and _bonus_accum >= BONUS_TICK:
			_bonus_accum -= BONUS_TICK
			if Game.drain_time_bonus():
				_time_bonus += Game.RULES.time_bonus_per_unit
			else:
				_show_victory()


## The camera only scrolls right, like a side-scroller should.
func _follow_player() -> void:
	var half_width := get_viewport_rect().size.x * 0.5
	var target := clampf(player.global_position.x, half_width, level.width_px - half_width)
	camera.position.x = maxf(camera.position.x, target)
	player.left_limit = camera.position.x - half_width


func _on_time_up() -> void:
	player.die("the timer ran out")


func _on_player_died() -> void:
	if Game.lose_life():
		Log.info("main", "reloading the level after a death")
		get_tree().reload_current_scene.call_deferred()
	else:
		phase = Phase.GAME_OVER
		Log.info("main", "game over at score %d" % Game.score)
		hud.show_game_over()


func _on_player_reached_fort() -> void:
	phase = Phase.TIME_BONUS
	level.fort.raise_flag()
	Log.info("main", "hero reached the fort: counting %d time units into the score" % Game.time_left)


func _show_victory() -> void:
	phase = Phase.VICTORY
	Log.info("main", "victory: score %d, gems %d, time bonus %d" % [Game.score, Game.gems, _time_bonus])
	hud.show_victory(_time_bonus)


func _on_confirm() -> void:
	Log.info("main", "restarting a new game from the %s screen" % Phase.keys()[phase])
	Game.new_game()
	get_tree().reload_current_scene.call_deferred()
