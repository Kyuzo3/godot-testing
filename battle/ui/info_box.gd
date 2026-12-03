class_name BattleInfoBox
extends Control
## The name, level and HP bar box. The player's box also shows HP numbers and the EXP bar.
## The bars show `shown_hp` and `shown_exp_ratio`, which BattleUI animates.

const HP_GREEN := Color("58d080")
const HP_YELLOW := Color("f8c830")
const HP_RED := Color("f05838")
const BAR_BACK := Color("405048")
const EXP_COLOR := Color("40a8f8")

var player_side: bool = false
var creature: Creature
var shown_hp: float = 0.0:
	set(value):
		shown_hp = value
		_update_numbers()
		queue_redraw()
var shown_exp_ratio: float = 0.0:
	set(value):
		shown_exp_ratio = value
		queue_redraw()

var _name: Label
var _level: Label
var _numbers: Label
var _status: Label


func _init(is_player: bool) -> void:
	player_side = is_player
	size = Vector2(112, 42) if is_player else Vector2(104, 30)
	_name = _label(Vector2(8, 2), 10, Color("303038"))
	_level = _label(Vector2(size.x - 34, 2), 10, Color("303038"))
	_status = _label(Vector2(8, 13), 7, Color.WHITE)
	_numbers = _label(Vector2(size.x - 52, 22), 9, Color("303038"))
	_numbers.visible = is_player
	_numbers.size.x = 46
	_numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _label(pos: Vector2, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_color", color)
	add_child(l)
	return l


func show_creature(c: Creature) -> void:
	creature = c
	_name.text = c.display_name()
	_level.text = "Lv%d" % c.level
	var st := BattleRules.status_name(c.status)
	_status.text = "" if st == "OK" else st
	shown_hp = c.hp
	shown_exp_ratio = exp_ratio(c, c.exp)
	queue_redraw()


## Share of the way from this level's experience to the next level's.
static func exp_ratio(c: Creature, total: int) -> float:
	if c.level >= 100:
		return 0.0
	var lo := Growth.exp_for_level(c.species.growth_rate, c.level)
	var hi := Growth.exp_for_level(c.species.growth_rate, c.level + 1)
	return clampf(float(total - lo) / float(maxi(hi - lo, 1)), 0.0, 1.0)


func _update_numbers() -> void:
	if creature != null and _numbers != null:
		_numbers.text = "%d/%d" % [roundi(shown_hp), creature.max_hp()]


func _draw() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f8f8e8")
	box.border_color = Color("404850")
	box.set_border_width_all(2)
	box.corner_radius_top_left = 2 if player_side else 8
	box.corner_radius_bottom_left = 8 if player_side else 2
	box.corner_radius_top_right = 8 if player_side else 2
	box.corner_radius_bottom_right = 2 if player_side else 8
	box.shadow_color = Color(0, 0, 0, 0.25)
	box.shadow_offset = Vector2(2, 2)
	box.shadow_size = 1
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if creature == null:
		return
	if _status.text != "":
		draw_rect(Rect2(6, 14, 20, 9), Color("b04848"))
	# HP bar
	var bar := Rect2(size.x - 66, 15, 58, 5)
	_draw_hp_label(Vector2(bar.position.x - 14, bar.position.y - 1))
	draw_rect(bar.grow(1), Color("383838"))
	draw_rect(bar, BAR_BACK)
	var ratio := clampf(shown_hp / float(maxi(creature.max_hp(), 1)), 0.0, 1.0)
	var fill := Rect2(bar.position, Vector2(ceili(bar.size.x * ratio) if shown_hp > 0 else 0, bar.size.y))
	var color := HP_GREEN if ratio > 0.5 else (HP_YELLOW if ratio > 0.2 else HP_RED)
	draw_rect(fill, color)
	draw_rect(Rect2(fill.position, Vector2(fill.size.x, 1)), color.lightened(0.4))
	if player_side:
		var exp_bar := Rect2(8, size.y - 7, size.x - 16, 3)
		draw_rect(exp_bar.grow(1), Color("383838"))
		draw_rect(exp_bar, Color("c8c8b8"))
		draw_rect(Rect2(exp_bar.position, Vector2(floorf(exp_bar.size.x * shown_exp_ratio), exp_bar.size.y)), EXP_COLOR)


func _draw_hp_label(at: Vector2) -> void:
	draw_rect(Rect2(at, Vector2(13, 7)), Color("e0a028"))
	var font := get_theme_default_font()
	draw_string(font, at + Vector2(1, 6), "HP", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)
