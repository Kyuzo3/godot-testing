class_name Hud
extends CanvasLayer
## The in-game HUD (REFERENCE §8): health and stamina, the haul, the active extraction, the
## crosshair with what it aims at, the held item's value, loss and discovery popups, the objective
## line, the map on Tab and the end screens. It reads the player, Haul and the extraction points;
## it never changes game state except restarting from the end screen. Add it under Main.

@export_group("Popups")
## Damage to an item farther than this from the player (metres) shows no popup, unless it is held.
@export_range(0.0, 50.0, 0.5) var damage_popup_range: float = 8.0
## Seconds a popup stays up while it rises and fades.
@export_range(0.2, 5.0, 0.1) var popup_seconds: float = 1.3
## Pixels a popup rises over its life.
@export_range(0.0, 200.0, 5.0) var popup_rise: float = 60.0
## Colour of value-loss and discovery popups.
@export var loss_color: Color = Color(1, 0.3, 0.25)
@export var discover_color: Color = Color(1, 0.88, 0.35)

@export_group("Bars")
## Health below this share tints the bar red.
@export_range(0.0, 1.0, 0.05) var low_health_share: float = 0.3
@export var health_color: Color = Color(0.35, 0.85, 0.4)
@export var low_health_color: Color = Color(0.95, 0.25, 0.2)

@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var stamina_bar: ProgressBar = %StaminaBar
@onready var stamina_label: Label = %StaminaLabel
@onready var haul_label: Label = %HaulLabel
@onready var extraction_label: Label = %ExtractionLabel
@onready var crosshair: Crosshair = %Crosshair
@onready var prompt_label: Label = %PromptLabel
@onready var held_label: Label = %HeldLabel
@onready var objective_label: Label = %ObjectiveLabel
@onready var popups: Control = %Popups
@onready var map: HaulMap = %Map
@onready var end_screen: EndScreen = %EndScreen

var player: Player
var _objective: String = ""
var _health_fill: StyleBoxFlat


func _ready() -> void:
	add_to_group(&"hud")
	Haul.level_started.connect(_on_level_started)
	Haul.valuable_damaged.connect(_on_valuable_damaged)
	Haul.valuable_discovered.connect(_on_valuable_discovered)
	Haul.valuable_destroyed.connect(_on_valuable_destroyed)
	Haul.extraction_completed.connect(_on_extraction_completed)
	Haul.level_won.connect(_on_level_won)
	Haul.level_lost.connect(_on_level_lost)
	_health_fill = (health_bar.get_theme_stylebox(&"fill") as StyleBoxFlat).duplicate() as StyleBoxFlat
	health_bar.add_theme_stylebox_override(&"fill", _health_fill)
	end_screen.hide()
	map.hide()
	extraction_label.hide()
	Log.info("hud", "ready")


func _find_player() -> Player:
	if player == null or not is_instance_valid(player):
		player = get_tree().get_first_node_in_group(&"player") as Player
	return player


func _process(_delta: float) -> void:
	var p := _find_player()
	if p != null and p.is_inside_tree():
		_update_bars(p)
		_update_aim(p)
	_update_haul()
	_update_objective()


func _update_bars(p: Player) -> void:
	var h := p.health
	health_bar.max_value = h.max_health
	health_bar.value = h.current
	health_label.text = "%d" % ceili(h.current)
	_health_fill.bg_color = low_health_color if h.fraction() <= low_health_share else health_color
	stamina_bar.max_value = p.tuning.stamina_max
	stamina_bar.value = p.stamina
	stamina_label.text = "%d" % floori(p.stamina)


func _update_haul() -> void:
	if Haul.rules == null:
		haul_label.text = ""
		return
	haul_label.text = "Hauled $%s / $%s" % [Money.format(Haul.extracted), Money.format(Haul.rules.quota)]
	var point := Haul.active_point as ExtractionPoint
	if point == null or not is_instance_valid(point):
		extraction_label.hide()
		return
	extraction_label.show()
	var text := "Extraction  $%s / $%s" % [Money.format(point.value_inside), Money.format(point.goal)]
	if point.state == ExtractionPoint.State.COUNTDOWN:
		text += "   extracting in %.1f s" % point.countdown_left()
	extraction_label.text = text


func _update_aim(p: Player) -> void:
	var held := p.beam.held
	if held != null and is_instance_valid(held):
		var cart := held as Cart
		crosshair.set_mode(Crosshair.Mode.DRIVING if cart != null and cart.driving else Crosshair.Mode.HOLDING)
		held_label.text = _describe(held)
		held_label.show()
		prompt_label.hide()
		return
	held_label.hide()
	var target := p.aimed_interactable()
	if target != null and target.has_method(&"interact_prompt"):
		crosshair.set_mode(Crosshair.Mode.INTERACT)
		prompt_label.text = "[E] %s" % target.call(&"interact_prompt")
		prompt_label.show()
		return
	var item := p.beam.aimed_item()
	if item != null:
		crosshair.set_mode(Crosshair.Mode.GRAB)
		prompt_label.text = _describe(item)
		prompt_label.show()
		return
	crosshair.set_mode(Crosshair.Mode.NONE)
	prompt_label.hide()


## "Pocket Watch  $550", "Cart  $2,400 inside".
func _describe(item: Grabbable) -> String:
	if item is Valuable:
		return "%s  $%s" % [item.display_name, Money.format((item as Valuable).value())]
	if item is Cart:
		return "%s  $%s inside" % [item.display_name, Money.format((item as Cart).contents_value())]
	return item.display_name


func objective_text() -> String:
	match Haul.state:
		Haul.State.PLAYING:
			var point := Haul.active_point as ExtractionPoint
			if point != null and is_instance_valid(point):
				return "Fill the extraction ($%s / $%s)" % [Money.format(point.value_inside), Money.format(point.goal)]
			if Haul.points.size() > 1 and Haul.points_done > 0:
				return "Activate an extraction point (%d / %d done)" % [Haul.points_done, Haul.points.size()]
			return "Activate an extraction point"
		Haul.State.ALL_EXTRACTED:
			return "Return to the truck"
	return ""


func _update_objective() -> void:
	var text := objective_text()
	objective_label.text = text
	# Log only when the kind of objective changes, not each value tick.
	var kind := text.get_slice("(", 0).strip_edges()
	if kind != _objective:
		_objective = kind
		if not kind.is_empty():
			Log.info("hud", "objective: %s" % text)


func _on_level_started(_rules: LevelRules) -> void:
	end_screen.hide()
	for c in popups.get_children():
		c.queue_free()
	Log.info("hud", "level started: HUD reset")


func _on_valuable_damaged(v: Valuable, lost: int, _reason: String) -> void:
	if lost <= 0 or not is_instance_valid(v):
		return
	var p := _find_player()
	if p == null:
		return
	var held := p.beam.held == v
	var dist := p.global_position.distance_to(v.global_position)
	if not held and dist > damage_popup_range:
		return
	popup("-$%s" % Money.format(lost), loss_color, v.global_position)


func _on_valuable_discovered(v: Valuable) -> void:
	popup("+ %s  $%s" % [v.display_name, Money.format(v.value())], discover_color, v.global_position)


func _on_valuable_destroyed(v: Valuable, _reason: String) -> void:
	var p := _find_player()
	if p != null and is_instance_valid(v) and p.global_position.distance_to(v.global_position) <= damage_popup_range:
		popup("%s broke" % v.display_name, loss_color, v.global_position)


func _on_extraction_completed(_point: Node, amount: int) -> void:
	popup("+$%s hauled" % Money.format(amount), Color(0.4, 1, 0.5), Vector3.INF)


## A short text that rises and fades: over `world_pos` when it is on screen, else under the crosshair.
func popup(text: String, color: Color, world_pos: Vector3) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override(&"outline_size", 6)
	label.add_theme_font_size_override(&"font_size", 22)
	popups.add_child(label)
	var at := _screen_point(world_pos)
	label.position = at - label.get_combined_minimum_size() / 2.0
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - popup_rise, popup_seconds)
	tween.tween_property(label, "modulate:a", 0.0, popup_seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)
	Log.info("hud", "popup: %s" % text)
	return label


func _screen_point(world_pos: Vector3) -> Vector2:
	var center := popups.size / 2.0 + Vector2(0, 60)
	var cam := get_viewport().get_camera_3d()
	if cam == null or not world_pos.is_finite() or cam.is_position_behind(world_pos):
		return center
	var at := cam.unproject_position(world_pos + Vector3.UP * 0.3)
	if not Rect2(Vector2.ZERO, popups.size).has_point(at):
		return center
	return at


func _on_level_won() -> void:
	var p := _find_player()
	if p != null:
		p.controls_enabled = false
		p.beam.release()
	Log.info("hud", "level won: showing the win screen")
	end_screen.show_result(true, "")


func _on_level_lost(reason: String) -> void:
	Log.info("hud", "level lost: showing the lose screen (%s)" % reason)
	end_screen.show_result(false, reason)
