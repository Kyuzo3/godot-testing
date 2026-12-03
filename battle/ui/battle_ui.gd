class_name BattleUI
extends Control
## The battle screen in a handheld style: field, creatures, info boxes, the text box and the menus.
## BattleScene calls these coroutines; the UI decides nothing about the rules.
## Menus read a, b and the d-pad through a press latch, so a scenario's tap() is never missed.
## In scenario mode (Dialog.auto_advance) text and animations finish at once; menus still need input.

const VIEW := Vector2(256, 192)
const TEXT_TOP := 144.0
const FOE_SPRITE := Rect2(164, 28, 48, 52)
const PLAYER_SPRITE := Rect2(34, 78, 72, 66)
const FOE_INFO_POS := Vector2(6, 14)
const PLAYER_INFO_POS := Vector2(140, 100)
const FOE_TRAINER := Rect2(168, 20, 40, 60)
const PLAYER_TRAINER := Rect2(42, 78, 48, 66)
const TEXT_COLOR := Color("383840")
const INPUTS: Array[StringName] = [&"a", &"b", &"move_up", &"move_down", &"move_left", &"move_right"]

var tuning: BattleTuning
var _fast: bool = false
var _held: Dictionary = {}
var _latched: Dictionary = {}

var _bg: BattleBackground
var _foe_clip: Control
var _foe_sprite: CreatureSprite
var _player_clip: Control
var _player_sprite: CreatureSprite
var _foe_info: BattleInfoBox
var _player_info: BattleInfoBox
var _foe_trainer: TrainerFigure
var _player_trainer: TrainerFigure
var _pips: TeamPips
var _ball: BallFigure
var _text_panel: Panel
var _text: Label
var _action_panel: Panel
var _action_labels: Array[Label] = []
var _move_panel: Panel
var _move_labels: Array[Label] = []
var _move_info: Label
var _list_panel: Panel
var _list_label: Label
var _party_view: PartyView
var _stats_panel: Panel
var _stats_label: Label
var _overlay: ColorRect


func setup(t: BattleTuning, fast: bool) -> void:
	tuning = t
	_fast = fast
	# A button already held when the battle opens (A from the overworld, a direction) is not a press.
	for action in INPUTS:
		_held[action] = Input.is_action_pressed(action)
	size = VIEW
	var theme_override := Theme.new()
	theme_override.default_font_size = 10
	theme = theme_override
	_bg = BattleBackground.new()
	_bg.size = VIEW
	add_child(_bg)
	_foe_trainer = _add(TrainerFigure.new(), FOE_TRAINER)
	_player_trainer = _add(TrainerFigure.new(), PLAYER_TRAINER)
	_player_trainer.back_view = true
	_foe_clip = _clip(FOE_SPRITE)
	_foe_sprite = _add_to(_foe_clip, CreatureSprite.new(), Rect2(Vector2.ZERO, FOE_SPRITE.size))
	_player_clip = _clip(PLAYER_SPRITE)
	_player_sprite = _add_to(_player_clip, CreatureSprite.new(), Rect2(Vector2.ZERO, PLAYER_SPRITE.size))
	_player_sprite.back_view = true
	_foe_info = BattleInfoBox.new(false)
	_foe_info.position = FOE_INFO_POS
	add_child(_foe_info)
	_player_info = BattleInfoBox.new(true)
	_player_info.position = PLAYER_INFO_POS
	add_child(_player_info)
	_pips = _add(TeamPips.new(), Rect2(150, 34, 100, 12))
	_ball = _add(BallFigure.new(), Rect2(0, 0, 10, 10))
	_ball.pivot_offset = Vector2(5, 9)
	_build_text_box()
	_build_menus()
	_overlay = ColorRect.new()
	_overlay.size = VIEW
	_overlay.color = Color(0, 0, 0, 1)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)
	for n: CanvasItem in [_foe_trainer, _player_trainer, _foe_clip, _player_clip, _foe_info, _player_info, _pips, _ball,
			_action_panel, _move_panel, _list_panel, _party_view, _stats_panel]:
		n.visible = false


func _process(_delta: float) -> void:
	for action in INPUTS:
		var now := Input.is_action_pressed(action)
		if now and not _held.get(action, false):
			_latched[action] = true
			Log.info("battle-ui", "input %s" % action)
		_held[action] = now


## Drops pending d-pad presses when a menu opens, so the cursor starts where it should.
func _open_menu() -> void:
	for action in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		_latched[action] = false


## True once per press of `action`.
func _take(action: StringName) -> bool:
	if _latched.get(action, false):
		_latched[action] = false
		return true
	return false


func _frame() -> void:
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	if _fast or seconds <= 0.0:
		return
	await get_tree().create_timer(seconds).timeout


func _tween() -> Tween:
	return create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# --- Building ----------------------------------------------------------------------------------

func _add(node: Control, rect: Rect2) -> Variant:
	return _add_to(self, node, rect)


func _add_to(parent: Control, node: Control, rect: Rect2) -> Variant:
	node.position = rect.position
	node.size = rect.size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(node)
	return node


func _clip(rect: Rect2) -> Control:
	var c := Control.new()
	c.clip_contents = true
	return _add(c, rect)


func _panel(rect: Rect2, dark: bool = false) -> Panel:
	var p := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("283848") if dark else Color("f8f8f8")
	box.border_color = Color("e0a038") if dark else Color("506880")
	box.set_border_width_all(3 if dark else 2)
	box.set_corner_radius_all(4)
	box.shadow_color = Color(0, 0, 0, 0.3)
	box.shadow_size = 1
	box.shadow_offset = Vector2(1, 1)
	p.add_theme_stylebox_override(&"panel", box)
	p.position = rect.position
	p.size = rect.size
	add_child(p)
	return p


func _text_label(parent: Control, pos: Vector2, color: Color = TEXT_COLOR, font_size: int = 10) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.18) if color.v < 0.5 else Color(0, 0, 0, 0.6))
	l.add_theme_constant_override(&"shadow_offset_x", 1)
	l.add_theme_constant_override(&"shadow_offset_y", 1)
	l.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(l)
	return l


func _build_text_box() -> void:
	_text_panel = _panel(Rect2(0, TEXT_TOP, VIEW.x, VIEW.y - TEXT_TOP), true)
	_text = _text_label(_text_panel, Vector2(10, 6), Color("f8f8f8"), 11)
	_text.size = Vector2(236, 36)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _build_menus() -> void:
	_action_panel = _panel(Rect2(124, TEXT_TOP, VIEW.x - 124, VIEW.y - TEXT_TOP))
	for i in 4:
		_action_labels.append(_text_label(_action_panel, Vector2(8 + (i % 2) * 60, 7 + (i / 2) * 17)))
	_move_panel = _panel(Rect2(0, TEXT_TOP, VIEW.x, VIEW.y - TEXT_TOP))
	for i in 4:
		var l := _text_label(_move_panel, Vector2(8 + (i % 2) * 84, 7 + (i / 2) * 17), TEXT_COLOR, 9)
		_move_labels.append(l)
	_move_info = _text_label(_move_panel, Vector2(178, 7), TEXT_COLOR, 9)
	_list_panel = _panel(Rect2(150, 60, 100, 80))
	_list_label = _text_label(_list_panel, Vector2(8, 5), TEXT_COLOR, 9)
	_party_view = PartyView.new()
	_party_view.size = Vector2(VIEW.x, TEXT_TOP)
	add_child(_party_view)
	_stats_panel = _panel(Rect2(148, 36, 102, 104))
	_stats_label = _text_label(_stats_panel, Vector2(8, 5), TEXT_COLOR, 9)


# --- Text --------------------------------------------------------------------------------------

## Types the line, then holds it (A skips). In scenario mode the line shows at once.
func say(line: String) -> void:
	_text.text = line
	if _fast:
		_text.visible_characters = -1
		return
	_text.visible_characters = 0
	var shown := 0.0
	while _text.visible_characters < line.length() and _text.visible_characters != -1:
		await _frame()
		if _take(&"a") or _take(&"b"):
			break
		shown += tuning.chars_per_second * get_process_delta_time()
		_text.visible_characters = int(shown)
	_text.visible_characters = -1
	var held := 0.0
	while held < tuning.message_hold_seconds:
		await _frame()
		held += get_process_delta_time()
		if _take(&"a") or _take(&"b"):
			break


func _prompt(line: String) -> void:
	_text.text = line
	_text.visible_characters = -1


# --- Menus -------------------------------------------------------------------------------------

## FIGHT / BAG / PARTY / RUN. Returns 0..3.
func choose_action(creature_name: String) -> int:
	_open_menu()
	_prompt("What will\n%s do?" % creature_name)
	_text.size.x = 112
	_action_panel.visible = true
	var names := ["FIGHT", "BAG", "PARTY", "RUN"]
	var index := 0
	while true:
		for i in 4:
			_action_labels[i].text = ("▶" if i == index else " ") + names[i]
		await _frame()
		index = _grid_move(index, 2, 4)
		if _take(&"a"):
			break
		if _take(&"b"):
			index = 3
	_action_panel.visible = false
	_text.size.x = 236
	Log.info("battle-ui", "action menu: %s" % names[index])
	return index


## The four moves in a 2×2 grid, with PP and type of the one under the cursor. -1 on B.
func choose_move(b: Battler) -> int:
	_open_menu()
	var c := b.creature
	_move_panel.visible = true
	var index := 0
	var count := c.moves.size()
	var picked := -1
	while true:
		for i in 4:
			if i < count:
				_move_labels[i].text = ("▶" if i == index else " ") + c.moves[i].display_name.to_upper()
			else:
				_move_labels[i].text = "  -"
		var m := c.moves[index]
		_move_info.text = "PP %d/%d\n%s" % [c.move_pp[index], m.pp, Types.type_name(m.type).to_upper()]
		var pp_ratio := float(c.move_pp[index]) / float(maxi(m.pp, 1))
		_move_info.add_theme_color_override(&"font_color", TEXT_COLOR if pp_ratio > 0.5 else (Color("c08000") if pp_ratio > 0.0 else Color("c03030")))
		await _frame()
		index = _grid_move(index, 2, count)
		if _take(&"a"):
			picked = index
			break
		if _take(&"b"):
			break
	_move_panel.visible = false
	Log.info("battle-ui", "move menu: %s" % (c.moves[picked].display_name if picked >= 0 else "back"))
	return picked


## A vertical list beside the text box. Returns the index, or -1 on B when cancellable.
func choose_list(question: String, options: PackedStringArray, cancellable: bool) -> int:
	_open_menu()
	_prompt(question)
	var longest := 0
	for o in options:
		longest = maxi(longest, o.length())
	_list_panel.size = Vector2(clampf(22 + longest * 6.0, 60, 200), options.size() * 13 + 12)
	_list_panel.position = Vector2(VIEW.x - _list_panel.size.x - 4, TEXT_TOP - _list_panel.size.y - 2)
	_list_panel.visible = true
	var index := 0
	var picked := -1
	while true:
		var lines: PackedStringArray = []
		for i in options.size():
			lines.append(("▶ " if i == index else "   ") + options[i])
		_list_label.text = "\n".join(lines)
		await _frame()
		if _take(&"move_down"):
			index = (index + 1) % options.size()
		elif _take(&"move_up"):
			index = (index - 1 + options.size()) % options.size()
		if _take(&"a"):
			picked = index
			break
		if _take(&"b"):
			if cancellable:
				break
			picked = options.size() - 1
			break
	_list_panel.visible = false
	Log.info("battle-ui", "list \"%s\": %s" % [question, options[picked] if picked >= 0 else "cancel"])
	return picked


func confirm(question: String) -> bool:
	return await choose_list(question, PackedStringArray(["YES", "NO"]), false) == 0


## The party screen. Returns a party index, or -1 on B when cancellable.
func choose_party(question: String, cancellable: bool, active: Creature) -> int:
	_open_menu()
	_prompt(question)
	_party_view.active = active
	_party_view.visible = true
	var index := 0
	var picked := -1
	var count := GameState.party.size()
	while true:
		_party_view.cursor = index
		_party_view.queue_redraw()
		await _frame()
		if _take(&"move_down"):
			index = (index + 1) % count
		elif _take(&"move_up"):
			index = (index - 1 + count) % count
		if _take(&"a"):
			picked = index
			break
		if _take(&"b") and cancellable:
			break
	_party_view.visible = false
	Log.info("battle-ui", "party \"%s\": %s" % [question, GameState.party[picked].display_name() if picked >= 0 else "cancel"])
	return picked


func _grid_move(index: int, columns: int, count: int) -> int:
	var next := index
	if _take(&"move_right") and index % columns < columns - 1:
		next = index + 1
	elif _take(&"move_left") and index % columns > 0:
		next = index - 1
	elif _take(&"move_down"):
		next = index + columns
	elif _take(&"move_up"):
		next = index - columns
	return next if next >= 0 and next < count else index


## Level-up box: the gains first, then the new totals, each until A.
func show_stats(old: Array[int], new: Array[int]) -> void:
	if _fast:
		return
	var order := [0, 1, 2, 3, 4, 5]
	var lines: PackedStringArray = []
	for s: int in order:
		lines.append("%-8s +%d" % [Types.STAT_NAMES[s], new[s] - old[s]])
	_stats_label.text = "\n".join(lines)
	_stats_panel.visible = true
	await _until_a()
	lines.clear()
	for s: int in order:
		lines.append("%-8s %d" % [Types.STAT_NAMES[s], new[s]])
	_stats_label.text = "\n".join(lines)
	await _until_a()
	_stats_panel.visible = false


func _until_a() -> void:
	while true:
		await _frame()
		if _take(&"a") or _take(&"b"):
			return


# --- Field: intro, send-outs, info -------------------------------------------------------------

func transition_in(trainer: bool) -> void:
	_overlay.visible = true
	if _fast:
		_overlay.color.a = 0.0
		_overlay.visible = false
		return
	# Two quick flashes, then the field fades in from black (bars for trainers).
	var flash := tuning.transition_seconds * 0.15
	for i in 2:
		_overlay.color = Color(1, 1, 1, 1)
		await _wait(flash * 0.5)
		_overlay.color = Color(0, 0, 0, 0)
		await _wait(flash * 0.5)
	_overlay.color = Color(0, 0, 0, 1)
	await _wait(tuning.transition_seconds * 0.2)
	var t := _tween()
	t.tween_property(_overlay, "color:a", 0.0, tuning.transition_seconds * 0.5)
	await t.finished
	_overlay.visible = false
	Log.info("battle-ui", "transition in done (%s)" % ("trainer" if trainer else "wild"))


func transition_out() -> void:
	if _fast:
		return
	_overlay.visible = true
	_overlay.color = Color(0, 0, 0, 0)
	var t := _tween()
	t.tween_property(_overlay, "color:a", 1.0, tuning.transition_seconds * 0.4)
	await t.finished


func show_trainer_now(texture: Texture2D, team_size: int) -> void:
	_foe_trainer.texture = texture
	_foe_trainer.visible = true
	_player_trainer.visible = true
	_pips.count = team_size
	_pips.visible = true


func slide_in_trainer_and_player() -> void:
	await _slide_pair(_foe_trainer, FOE_TRAINER.position)


func hide_trainer() -> void:
	_pips.visible = false
	if _fast:
		_foe_trainer.visible = false
		return
	var t := _tween()
	t.tween_property(_foe_trainer, "position:x", VIEW.x + 10, tuning.slide_in_seconds * 0.6)
	await t.finished
	_foe_trainer.visible = false


func show_trainer_again() -> void:
	_foe_clip.visible = false
	_foe_info.visible = false
	_foe_trainer.visible = true
	if _fast:
		_foe_trainer.position = FOE_TRAINER.position
		return
	_foe_trainer.position.x = VIEW.x + 10
	var t := _tween()
	t.tween_property(_foe_trainer, "position:x", FOE_TRAINER.position.x, tuning.slide_in_seconds * 0.6)
	await t.finished


## Foe and the player's trainer slide in from opposite sides (Gen IV opening).
func _slide_pair(foe_node: Control, foe_to: Vector2) -> void:
	foe_node.visible = true
	_player_trainer.visible = true
	if _fast:
		foe_node.position = foe_to
		_player_trainer.position = PLAYER_TRAINER.position
		return
	foe_node.position = Vector2(-foe_node.size.x - 20, foe_to.y)
	_player_trainer.position = Vector2(VIEW.x + 10, PLAYER_TRAINER.position.y)
	var t := create_tween().set_parallel(true)
	t.tween_property(foe_node, "position:x", foe_to.x, tuning.slide_in_seconds)
	t.tween_property(_player_trainer, "position:x", PLAYER_TRAINER.position.x, tuning.slide_in_seconds)
	await t.finished


func foe_appear(b: Battler, wild: bool) -> void:
	_foe_sprite.species = b.creature.species
	_foe_sprite.visible = true
	_foe_sprite.position = Vector2.ZERO
	_foe_sprite.modulate = Color.WHITE
	_foe_sprite.scale = Vector2.ONE
	_foe_sprite.pivot_offset = Vector2(FOE_SPRITE.size.x / 2.0, FOE_SPRITE.size.y)
	_foe_info.show_creature(b.creature)
	if wild:
		await _slide_pair(_foe_clip, FOE_SPRITE.position)
	else:
		_foe_clip.position = FOE_SPRITE.position
		_foe_clip.visible = true
		await _pop_out(_foe_sprite)
	await _show_info(_foe_info, FOE_INFO_POS, -1)


func player_appear(b: Battler) -> void:
	if _player_trainer.visible and not _fast:
		var t := _tween()
		t.tween_property(_player_trainer, "position:x", -PLAYER_TRAINER.size.x - 10, tuning.slide_in_seconds * 0.5)
		await t.finished
	_player_trainer.visible = false
	_player_sprite.species = b.creature.species
	_player_sprite.position = Vector2.ZERO
	_player_sprite.modulate = Color.WHITE
	_player_sprite.pivot_offset = Vector2(PLAYER_SPRITE.size.x / 2.0, PLAYER_SPRITE.size.y)
	_player_clip.visible = true
	_player_info.show_creature(b.creature)
	await _pop_out(_player_sprite)
	await _show_info(_player_info, PLAYER_INFO_POS, 1)


## Out of the capsule: a white flash growing into the creature.
func _pop_out(sprite: CreatureSprite) -> void:
	if _fast:
		sprite.scale = Vector2.ONE
		sprite.modulate = Color.WHITE
		return
	sprite.scale = Vector2(0.1, 0.1)
	sprite.modulate = Color(3, 3, 3, 1)
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(sprite, "scale", Vector2.ONE, tuning.slide_in_seconds * 0.5)
	t.tween_property(sprite, "modulate", Color.WHITE, tuning.slide_in_seconds * 0.25)
	await t.finished


func _show_info(box: BattleInfoBox, at: Vector2, from_side: int) -> void:
	box.visible = true
	if _fast:
		box.position = at
		return
	box.position = at + Vector2(from_side * 130, 0)
	var t := _tween()
	t.tween_property(box, "position", at, tuning.slide_in_seconds * 0.4)
	await t.finished


func withdraw(side: int) -> void:
	var sprite := _sprite(side)
	_info(side).visible = false
	if not _fast:
		var t := _tween()
		t.tween_property(sprite, "modulate", Color(3, 3, 3, 1), tuning.slide_in_seconds * 0.15)
		t.tween_property(sprite, "scale", Vector2(0.1, 0.1), tuning.slide_in_seconds * 0.3)
		await t.finished
	_clip_of(side).visible = false


func refresh_info(b: Battler) -> void:
	_info(b.side).show_creature(b.creature)


func _sprite(side: int) -> CreatureSprite:
	return _player_sprite if side == Battler.Side.PLAYER else _foe_sprite


func _clip_of(side: int) -> Control:
	return _player_clip if side == Battler.Side.PLAYER else _foe_clip


func _info(side: int) -> BattleInfoBox:
	return _player_info if side == Battler.Side.PLAYER else _foe_info


# --- Field: bars and hits ----------------------------------------------------------------------

## Drains or fills the HP bar smoothly (green, yellow, red as it goes).
func drain_hp(b: Battler, from_hp: int, to_hp: int) -> void:
	var box := _info(b.side)
	if box.creature != b.creature:
		return
	if _fast or from_hp == to_hp:
		box.shown_hp = to_hp
		box.show_creature(b.creature)
		return
	box.shown_hp = from_hp
	var seconds := tuning.hp_drain_full_seconds * absf(to_hp - from_hp) / float(maxi(b.creature.max_hp(), 1))
	var t := create_tween()
	t.tween_property(box, "shown_hp", float(to_hp), maxf(seconds, 0.15))
	await t.finished
	box.show_creature(b.creature)


## Fills the EXP bar from one total to another inside the current level.
func fill_exp(b: Battler, from_exp: int, to_exp: int) -> void:
	var box := _info(b.side)
	var c := b.creature
	var from_ratio := BattleInfoBox.exp_ratio(c, from_exp)
	var to_ratio := 1.0 if to_exp >= Growth.exp_for_level(c.species.growth_rate, c.level + 1) else BattleInfoBox.exp_ratio(c, to_exp)
	if _fast or is_equal_approx(from_ratio, to_ratio):
		box.shown_exp_ratio = to_ratio
		return
	box.shown_exp_ratio = from_ratio
	var t := create_tween()
	t.tween_property(box, "shown_exp_ratio", to_ratio, tuning.exp_fill_full_seconds * (to_ratio - from_ratio))
	await t.finished


## Blink and shake on a hit.
func hit(side: int) -> void:
	if _fast:
		return
	var sprite := _sprite(side)
	var step := tuning.hit_seconds / 8.0
	var px := float(tuning.hit_shake_pixels)
	for i in 4:
		sprite.visible = false
		sprite.position.x = px if i % 2 == 0 else -px
		await _wait(step)
		sprite.visible = true
		await _wait(step)
	sprite.position.x = 0


## A tint pulse for stat changes: cool for a rise, warm for a fall.
func stat_flash(side: int, up: bool) -> void:
	if _fast:
		return
	var sprite := _sprite(side)
	var tint := Color(0.6, 0.8, 1.6, 1) if up else Color(1.6, 0.7, 0.6, 1)
	var t := create_tween()
	t.tween_property(sprite, "modulate", tint, 0.15)
	t.tween_property(sprite, "modulate", Color.WHITE, 0.15)
	t.tween_property(sprite, "modulate", tint, 0.15)
	t.tween_property(sprite, "modulate", Color.WHITE, 0.15)
	await t.finished


## The creature drops out of sight below its platform; its box leaves.
func faint(side: int) -> void:
	var sprite := _sprite(side)
	if not _fast:
		var t := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(sprite, "position:y", sprite.size.y, tuning.faint_seconds)
		await t.finished
	_clip_of(side).visible = false
	_info(side).visible = false


# --- Capsule throw -----------------------------------------------------------------------------

## wobbles: 0..3, or -1 when a trainer blocks the throw.
func throw_ball(item: BattleItem, wobbles: int, caught: bool) -> void:
	Log.info("battle-ui", "capsule %s: %s" % [item.display_name, "blocked" if wobbles < 0 else ("%d wobbles, %s" % [wobbles, "caught" if caught else "breaks free"])])
	_ball.top_color = item.ball_color
	_ball.dim = false
	if _fast:
		if wobbles >= 0:
			_foe_sprite.visible = caught == false
		return
	var start := Vector2(30, 118)
	var target := FOE_SPRITE.position + Vector2(FOE_SPRITE.size.x / 2.0 - 5, 14)
	_ball.position = start
	_ball.rotation = 0
	_ball.visible = true
	var t := create_tween()
	t.tween_method(func(p: float) -> void:
		_ball.position = start.lerp(target, p) + Vector2(0, -40.0 * sin(p * PI))
		_ball.rotation = p * TAU * 2.0, 0.0, 1.0, tuning.ball_throw_seconds)
	await t.finished
	if wobbles < 0:
		var bounce := create_tween()
		bounce.tween_property(_ball, "position", target + Vector2(-30, 60), 0.35)
		await bounce.finished
		_ball.visible = false
		return
	# The creature is drawn into the capsule.
	var suck := create_tween()
	suck.tween_property(_foe_sprite, "modulate", Color(3, 2, 2, 1), 0.12)
	suck.tween_property(_foe_sprite, "scale", Vector2(0.05, 0.05), 0.2)
	await suck.finished
	_foe_sprite.visible = false
	var ground := Vector2(target.x, FOE_SPRITE.end.y - 10)
	var drop := create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	drop.tween_property(_ball, "position", ground, 0.4)
	drop.parallel().tween_property(_ball, "rotation", 0.0, 0.2)
	await drop.finished
	for i in wobbles:
		await _wait(tuning.ball_wobble_seconds * 0.4)
		var w := create_tween()
		w.tween_property(_ball, "rotation", -0.45, tuning.ball_wobble_seconds * 0.2)
		w.tween_property(_ball, "rotation", 0.45, tuning.ball_wobble_seconds * 0.3)
		w.tween_property(_ball, "rotation", 0.0, tuning.ball_wobble_seconds * 0.2)
		await w.finished
	await _wait(tuning.ball_wobble_seconds * 0.5)
	if caught:
		_ball.dim = true
		await _wait(0.4)
		return
	_ball.visible = false
	_foe_sprite.visible = true
	_foe_sprite.scale = Vector2.ONE
	await _pop_out(_foe_sprite)


# --- Small drawn figures -----------------------------------------------------------------------

## A trainer placeholder (or its texture): head, body, legs.
class TrainerFigure:
	extends Control
	var texture: Texture2D
	var back_view: bool = false

	func _draw() -> void:
		if texture != null:
			var s := texture.get_size()
			draw_texture(texture, Vector2((size.x - s.x) / 2.0, size.y - s.y).floor())
			return
		var w := size.x
		var h := size.y
		var coat := Color("d05050") if back_view else Color("505878")
		draw_rect(Rect2(w * 0.32, h * 0.72, w * 0.14, h * 0.28), Color("303040"))
		draw_rect(Rect2(w * 0.54, h * 0.72, w * 0.14, h * 0.28), Color("303040"))
		draw_rect(Rect2(w * 0.24, h * 0.34, w * 0.52, h * 0.42), coat)
		draw_rect(Rect2(w * 0.24, h * 0.34, w * 0.52, 2), coat.lightened(0.3))
		draw_circle(Vector2(w * 0.5, h * 0.22), w * 0.17, Color("f0c8a0") if not back_view else Color("503828"))
		draw_rect(Rect2(w * 0.3, h * 0.04, w * 0.4, h * 0.08), coat.darkened(0.3))


## The foe trainer's team as a row of capsules.
class TeamPips:
	extends Control
	var count: int = 0

	func _draw() -> void:
		draw_rect(Rect2(0, size.y - 2, size.x, 2), Color(0.2, 0.2, 0.2, 0.6))
		for i in 6:
			var c := Vector2(size.x - 8 - i * 14, size.y / 2.0 - 1)
			draw_circle(c, 4.5, Color("303030"))
			draw_circle(c, 3.5, Color("e05050") if i < count else Color("a0a0a0"))
			draw_rect(Rect2(c.x - 3.5, c.y, 7, 3.5), Color("f0f0f0") if i < count else Color("c0c0c0"))


## The thrown capsule.
class BallFigure:
	extends Control
	var top_color: Color = Color("d84848"):
		set(value):
			top_color = value
			queue_redraw()
	var dim: bool = false:
		set(value):
			dim = value
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var shade := 0.4 if dim else 0.0
		draw_circle(c, 5.0, Color("202020"))
		draw_circle(c, 4.0, top_color.darkened(shade))
		draw_rect(Rect2(c.x - 4, c.y, 8, 4), Color("f0f0f0").darkened(shade))
		draw_rect(Rect2(c.x - 5, c.y - 0.5, 10, 1), Color("202020"))
		draw_circle(c, 1.5, Color("f8f8f8").darkened(shade))


## The party screen: one row per creature with level, HP bar and status.
class PartyView:
	extends Control
	var cursor: int = 0
	var active: Creature

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("385868"))
		for y in range(0, int(size.y), 4):
			draw_rect(Rect2(0, y, size.x, 1), Color("406878"))
		var font := get_theme_default_font()
		for i in GameState.party.size():
			var c: Creature = GameState.party[i]
			var row := Rect2(6, 4 + i * 23, size.x - 12, 21)
			var bg := Color("f8f0c8") if i == cursor else (Color("c8d8e8") if c != active else Color("d8f0d0"))
			if c.is_fainted():
				bg = bg.darkened(0.25)
			draw_rect(row, bg)
			draw_rect(row, Color("e0a038") if i == cursor else Color("304050"), false, 1.0)
			draw_string(font, row.position + Vector2(6, 9), c.display_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("303038"))
			draw_string(font, row.position + Vector2(6, 18), "Lv%d" % c.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("303038"))
			var st := BattleRules.status_name(c.status) if not c.is_fainted() else "FNT"
			if st != "OK":
				draw_string(font, row.position + Vector2(40, 18), st, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("b03030"))
			var bar := Rect2(row.position + Vector2(130, 5), Vector2(80, 4))
			draw_rect(bar.grow(1), Color("383838"))
			draw_rect(bar, Color("405048"))
			var ratio := float(c.hp) / float(maxi(c.max_hp(), 1))
			var col := BattleInfoBox.HP_GREEN if ratio > 0.5 else (BattleInfoBox.HP_YELLOW if ratio > 0.2 else BattleInfoBox.HP_RED)
			draw_rect(Rect2(bar.position, Vector2(ceilf(bar.size.x * ratio) if c.hp > 0 else 0.0, bar.size.y)), col)
			draw_string(font, row.position + Vector2(160, 18), "%d/%d" % [c.hp, c.max_hp()], HORIZONTAL_ALIGNMENT_RIGHT, 50, 8, Color("303038"))
