class_name EndScreen
extends Control
## The win and lose screen: the haul, the time, why it ended, and Enter to play again.
## Restarting reloads the current scene; Main starts Haul again from there.

@export var win_color: Color = Color(0.45, 1, 0.55)
@export var lose_color: Color = Color(1, 0.35, 0.3)

@onready var title_label: Label = %TitleLabel
@onready var haul_label: Label = %EndHaulLabel
@onready var time_label: Label = %TimeLabel
@onready var reason_label: Label = %ReasonLabel
@onready var hint_label: Label = %HintLabel

var won: bool = false


func show_result(did_win: bool, reason: String) -> void:
	won = did_win
	title_label.text = "Hauled away!" if won else "You didn't make it"
	title_label.add_theme_color_override(&"font_color", win_color if won else lose_color)
	var quota := Haul.rules.quota if Haul.rules != null else 0
	haul_label.text = "Hauled $%s of $%s" % [Money.format(Haul.extracted), Money.format(quota)]
	time_label.text = "Time  %s" % time_text(Haul.time_played)
	reason_label.text = reason
	reason_label.visible = not reason.is_empty()
	hint_label.text = "Press Enter to play again"
	show()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Log.info("hud", "end screen: %s | %s | %s" % [title_label.text, haul_label.text, time_label.text])


static func time_text(seconds: float) -> String:
	var s := floori(seconds)
	return "%d:%02d" % [s / 60, s % 60]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER):
		get_viewport().set_input_as_handled()
		restart()


func restart() -> void:
	Log.info("hud", "restart: Enter pressed on the %s screen, reloading %s" % ["win" if won else "lose", get_tree().current_scene.scene_file_path])
	get_tree().reload_current_scene()
