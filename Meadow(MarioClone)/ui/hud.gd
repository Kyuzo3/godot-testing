class_name Hud
extends CanvasLayer
## The top bar (score, gems, level, time, lives) and the end screens.

signal confirm_pressed

const FONT_SIZE := 10

var _score: Label
var _gems: Label
var _time: Label
var _lives: Label
var _panel: PanelContainer
var _panel_text: Label
var _waiting_confirm: bool = false


func _ready() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 12
	bar.offset_right = -12
	bar.offset_top = 6
	add_child(bar)
	_score = _add_label(bar)
	_gems = _add_label(bar)
	var level_name := _add_label(bar)
	level_name.text = "MEADOW 1"
	_time = _add_label(bar)
	_lives = _add_label(bar)

	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.1, 0.16, 0.92)
	style.border_color = Color("f5c542")
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", style)
	_panel_text = Label.new()
	_panel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_text.add_theme_font_size_override("font_size", FONT_SIZE)
	_panel.add_child(_panel_text)
	_panel.visible = false
	add_child(_panel)

	Game.score_changed.connect(func(value: int) -> void: _score.text = "SCORE %06d" % value)
	Game.gems_changed.connect(func(value: int) -> void: _gems.text = "GEMS x%02d" % value)
	Game.time_changed.connect(func(value: int) -> void: _time.text = "TIME %03d" % maxi(value, 0))
	Game.lives_changed.connect(func(value: int) -> void: _lives.text = "LIVES %d" % value)


func _add_label(parent: Control) -> Label:
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("outline_size", 3)
	parent.add_child(label)
	return label


func show_victory(time_bonus: int) -> void:
	_show_panel("VICTORY!\n\nScore  %d\nGems  %d\nTime bonus  %d\n\nPress Jump or Enter to play again" % [Game.score, Game.gems, time_bonus])


func show_game_over() -> void:
	_show_panel("GAME OVER\n\nScore  %d\n\nPress Jump or Enter to try again" % Game.score)


func _show_panel(text: String) -> void:
	_panel_text.text = text
	_panel.visible = true
	_waiting_confirm = true


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_confirm and (event.is_action_pressed("confirm") or event.is_action_pressed("jump")):
		_waiting_confirm = false
		confirm_pressed.emit()
