extends CanvasLayer
## Autoload `Dialog`: the text box at the bottom of the screen, and yes/no style choices.
##   await Dialog.say(["Hello!", "Nice day."])
##   var picked := await Dialog.choose("Take it?", ["Yes", "No"])
## A advances (or finishes the line being typed), B also advances. {player} and {rival} are replaced.

signal line_shown(text: String)

## Characters typed per second.
@export_range(5, 200) var chars_per_second: float = 45.0
## Scenarios set this so lines finish and advance by themselves.
var auto_advance: bool = false

var _panel: Panel
var _label: Label
var _arrow: Label
var _menu: Panel
var _menu_label: Label
var _open: bool = false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel = Panel.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 4
	_panel.offset_right = -4
	_panel.offset_top = -52
	_panel.offset_bottom = -4
	_panel.add_theme_stylebox_override(&"panel", _box_style())
	add_child(_panel)
	_label = Label.new()
	_label.position = Vector2(10, 7)
	_label.size = Vector2(228, 36)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override(&"font_color", Color("303040"))
	_label.add_theme_font_size_override(&"font_size", 11)
	_panel.add_child(_label)
	_arrow = Label.new()
	_arrow.text = "▼"
	_arrow.position = Vector2(232, 30)
	_arrow.add_theme_color_override(&"font_color", Color("d04040"))
	_arrow.add_theme_font_size_override(&"font_size", 8)
	_panel.add_child(_arrow)
	_menu = Panel.new()
	_menu.add_theme_stylebox_override(&"panel", _box_style())
	add_child(_menu)
	_menu_label = Label.new()
	_menu_label.position = Vector2(8, 5)
	_menu_label.add_theme_color_override(&"font_color", Color("303040"))
	_menu_label.add_theme_font_size_override(&"font_size", 11)
	_menu.add_child(_menu_label)
	_panel.visible = false
	_menu.visible = false


func is_open() -> bool:
	return _open


func say(lines: Array) -> void:
	_open = true
	_panel.visible = true
	for raw in lines:
		await _show_line(String(raw))
		await _wait_confirm()
	_panel.visible = false
	_open = false


## Shows `question`, then a menu of `options`. Returns the picked index; B picks the last option.
func choose(question: String, options: Array) -> int:
	_open = true
	_panel.visible = true
	await _show_line(question)
	_arrow.visible = false
	var index := 0
	_menu.visible = true
	var longest: int = options.map(func(o: Variant) -> int: return String(o).length()).max()
	var width := 16 + 7 * longest
	_menu.size = Vector2(width + 12, options.size() * 14 + 10)
	_menu.position = Vector2(256 - _menu.size.x - 4, 192 - 56 - _menu.size.y)
	while true:
		var text := ""
		for i in options.size():
			text += ("▶ " if i == index else "   ") + String(options[i]) + "\n"
		_menu_label.text = text
		if auto_advance:
			break
		await get_tree().process_frame
		if Input.is_action_just_pressed(&"move_down"):
			index = (index + 1) % options.size()
		elif Input.is_action_just_pressed(&"move_up"):
			index = (index - 1 + options.size()) % options.size()
		elif Input.is_action_just_pressed(&"a"):
			break
		elif Input.is_action_just_pressed(&"b"):
			index = options.size() - 1
			break
	Log.info("dialog", "choice \"%s\": %s" % [question, options[index]])
	_menu.visible = false
	_panel.visible = false
	_open = false
	return index


func _show_line(raw: String) -> void:
	var text := raw.replace("{player}", GameState.player_name).replace("{rival}", GameState.rival_name)
	Log.info("dialog", "\"%s\"" % text)
	line_shown.emit(text)
	_label.text = text
	_label.visible_characters = 0
	_arrow.visible = false
	var shown := 0.0
	while _label.visible_characters < text.length():
		await get_tree().process_frame
		if auto_advance or Input.is_action_just_pressed(&"a") or Input.is_action_just_pressed(&"b"):
			break
		shown += chars_per_second * get_process_delta_time()
		_label.visible_characters = int(shown)
	_label.visible_characters = -1
	_arrow.visible = true


func _wait_confirm() -> void:
	if auto_advance:
		await get_tree().process_frame
		return
	while true:
		await get_tree().process_frame
		if Input.is_action_just_pressed(&"a") or Input.is_action_just_pressed(&"b"):
			return


func _box_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f8f8f0")
	box.border_color = Color("5070a8")
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	return box
