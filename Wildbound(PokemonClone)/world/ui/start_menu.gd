class_name WorldStartMenu
extends CanvasLayer
## The start menu: Party (names, levels, HP), Bag (counts), the player card (name, money, time), Close.
## Opened by WorldRuntime on Player.menu_requested; raises World.busy_count while open.
## Up/down move, A picks, B or Start goes back / closes.

signal closed

const ITEMS: Array[String] = ["PARTY", "BAG", "CARD", "CLOSE"]
const INK := Color("303040")

var is_open: bool = false
var page: String = ""
var index: int = 0
var _opened_frame: int = -1
var _list: Label
var _detail_panel: Panel
var _detail: Label


func _ready() -> void:
	layer = 15
	visible = false
	var panel := _panel(Rect2(256 - 84, 4, 80, 4 * 14 + 12))
	_list = _label(panel, Vector2(8, 5))
	_detail_panel = _panel(Rect2(4, 4, 164, 120))
	_detail = _label(_detail_panel, Vector2(8, 5))
	_detail.size = Vector2(150, 110)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_panel.visible = false


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	page = ""
	index = 0
	_opened_frame = Engine.get_process_frames()
	World.busy_count += 1
	Log.info("menu", "opened (busy %d)" % World.busy_count)
	_render()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	Log.info("menu", "closed")
	# Keep input busy a moment so the closing press doesn't reach the player too. The player reads input
	# in physics ticks, so wait ticks (a fast display can run several frames per tick).
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	World.busy_count -= 1
	closed.emit()


func _process(_delta: float) -> void:
	if not is_open or Engine.get_process_frames() == _opened_frame:
		return
	var back := Input.is_action_just_pressed(&"b") or Input.is_action_just_pressed(&"start")
	if not page.is_empty():
		if back or Input.is_action_just_pressed(&"a"):
			Log.info("menu", "back from %s" % page)
			page = ""
			_render()
		return
	if Input.is_action_just_pressed(&"move_down"):
		index = (index + 1) % ITEMS.size()
		_render()
	elif Input.is_action_just_pressed(&"move_up"):
		index = (index - 1 + ITEMS.size()) % ITEMS.size()
		_render()
	elif Input.is_action_just_pressed(&"a"):
		select(ITEMS[index])
	elif back:
		close()


## Opens a page by its menu name; CLOSE closes.
func select(item: String) -> void:
	Log.info("menu", "picked %s" % item)
	if item == "CLOSE":
		close()
		return
	page = item
	_render()


func _render() -> void:
	var text := ""
	for i in ITEMS.size():
		var label := GameState.player_name.to_upper() if ITEMS[i] == "CARD" else ITEMS[i]
		text += ("▶ " if i == index else "   ") + label + "\n"
	_list.text = text
	_detail_panel.visible = not page.is_empty()
	if page.is_empty():
		return
	_detail.text = page_text(page)
	Log.info("menu", "%s page: %s" % [page, _detail.text.replace("\n", " | ")])


func page_text(which: String) -> String:
	match which:
		"PARTY":
			if GameState.party.is_empty():
				return "PARTY\nNo creatures yet."
			var lines: Array[String] = ["PARTY"]
			for c in GameState.party:
				lines.append("%s  Lv%d\n  HP %d/%d%s" % [c.display_name(), c.level, c.hp, c.max_hp(), "  (fainted)" if c.is_fainted() else ""])
			return "\n".join(lines)
		"BAG":
			if GameState.bag.is_empty():
				return "BAG\nThe bag is empty."
			var lines: Array[String] = ["BAG"]
			for id: StringName in GameState.bag:
				lines.append("%s  x%d" % [String(id).capitalize(), GameState.bag[id]])
			return "\n".join(lines)
		"CARD":
			var seconds := int(WorldRuntime.instance.play_seconds) if WorldRuntime.instance != null else 0
			return "TRAINER CARD\nName: %s\nMoney: $%d\nTime: %d:%02d\nCreatures: %d" % [GameState.player_name,
				GameState.money, seconds / 3600, (seconds / 60) % 60, GameState.party.size()]
	return ""


func _panel(rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f8f8f0")
	box.border_color = Color("5070a8")
	box.set_border_width_all(2)
	box.set_corner_radius_all(4)
	panel.add_theme_stylebox_override(&"panel", box)
	add_child(panel)
	return panel


func _label(parent: Control, at: Vector2) -> Label:
	var label := Label.new()
	label.position = at
	label.add_theme_color_override(&"font_color", INK)
	label.add_theme_font_size_override(&"font_size", 11)
	parent.add_child(label)
	return label
