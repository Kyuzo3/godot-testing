class_name Hud
extends CanvasLayer
## The game's screen overlay. Health, level and gold bottom-left and top-left; timer, difficulty and
## objective top-right; skills bottom-right; items across the top with the boss bar under them;
## crosshair, lock-on marker, interact prompt and damage numbers in the middle; the run-end screen.
## It only listens: Run's signals, the hero's signals, the Inventory and Combat.hit_landed.
## Logs only major events (boss bar shown or hidden, run-end screen, restart).

const SKILL_ICONS := { &"primary": ^"Root/SkillBar/Primary", &"secondary": ^"Root/SkillBar/Secondary",
	&"utility": ^"Root/SkillBar/Utility", &"special": ^"Root/SkillBar/Special" }

@export var tuning: HudTuning
@export var catalog: ItemCatalog
## Key that restarts the run from the run-end screen (the pad's start button also does).
@export var restart_key: Key = KEY_ENTER

var hero: Hero
var inventory: Inventory
var bosses: Array[Actor] = []

@onready var damage_numbers: Control = $Root/DamageNumbers
@onready var crosshair: Crosshair = $Root/Crosshair
@onready var lock_marker: LockMarker = $Root/LockMarker
@onready var interact_prompt: Label = $Root/InteractPrompt
@onready var gold_label: Label = $Root/TopLeft/GoldLabel
@onready var item_strip: HFlowContainer = $Root/ItemStrip
@onready var boss_bar: Control = $Root/BossBar
@onready var boss_name: Label = $Root/BossBar/BossName
@onready var boss_health: ProgressBar = $Root/BossBar/BossHealth
@onready var boss_health_label: Label = $Root/BossBar/BossHealth/BossHealthLabel
@onready var timer_label: Label = $Root/TopRight/TimerLabel
@onready var tier_label: Label = $Root/TopRight/TierLabel
@onready var tier_bar: ProgressBar = $Root/TopRight/TierBar
@onready var objective_label: Label = $Root/TopRight/ObjectiveLabel
@onready var level_label: Label = $Root/BottomLeft/LevelRow/LevelLabel
@onready var xp_bar: ProgressBar = $Root/BottomLeft/LevelRow/XPBar
@onready var health_bar: ProgressBar = $Root/BottomLeft/HealthBar
@onready var health_label: Label = $Root/BottomLeft/HealthBar/HealthLabel
@onready var run_end: Control = $Root/RunEnd
@onready var run_end_title: Label = $Root/RunEnd/Center/Panel/Box/Title
@onready var run_end_summary: Label = $Root/RunEnd/Center/Panel/Box/Summary
@onready var run_end_items: HFlowContainer = $Root/RunEnd/Center/Panel/Box/Items
@onready var run_end_hint: Label = $Root/RunEnd/Center/Panel/Box/Hint

var _health_fill: StyleBoxFlat


func _ready() -> void:
	if tuning == null or catalog == null:
		push_error("[hud] %s is missing its tuning or item catalog" % get_path())
		return
	# A copy, so recoloring the bar never touches the scene's shared style.
	_health_fill = (health_bar.get_theme_stylebox(&"fill") as StyleBoxFlat).duplicate() as StyleBoxFlat
	health_bar.add_theme_stylebox_override(&"fill", _health_fill)
	run_end.visible = false
	boss_bar.visible = false
	interact_prompt.visible = false
	lock_marker.visible = false
	run_end_hint.text = "Press %s to try again" % OS.get_keycode_string(restart_key)
	Run.gold_changed.connect(_on_gold_changed)
	Run.xp_changed.connect(_on_xp_changed)
	Run.difficulty_changed.connect(_on_difficulty_changed)
	Run.objective_changed.connect(_on_objective_changed)
	Run.hero_spawned.connect(_bind_hero)
	Run.boss_spawned.connect(_on_boss_spawned)
	Run.bosses_defeated.connect(_on_bosses_defeated)
	Run.run_ended.connect(_on_run_ended)
	Combat.hit_landed.connect(_on_hit_landed)
	# The run started and the hero registered before this node was ready: read the state now.
	_on_gold_changed(Run.gold)
	_on_xp_changed(Run.xp, Run.xp_needed(), Run.level)
	_on_difficulty_changed(Run.difficulty, Run.tier_name())
	if is_instance_valid(Run.hero):
		_bind_hero(Run.hero)


func _bind_hero(actor: Actor) -> void:
	hero = actor as Hero
	if hero == null:
		return
	hero.health_changed.connect(_on_health_changed)
	hero.target_changed.connect(_on_target_changed)
	hero.focus_changed.connect(_on_focus_changed)
	_on_health_changed(hero.health, hero.max_health())
	for slot: StringName in SKILL_ICONS:
		var icon := get_node(SKILL_ICONS[slot]) as SkillIcon
		icon.ability = hero.skills.get(slot) as Ability
		icon.key_text = _key_name(slot)
	inventory = hero.get_node_or_null(^"Inventory") as Inventory
	if inventory == null:
		push_error("[hud] hero %s has no Inventory" % hero.display_name)
	else:
		inventory.items_changed.connect(_rebuild_items)
		_rebuild_items()


func _process(_delta: float) -> void:
	timer_label.text = _clock(Run.elapsed)
	tier_bar.value = fposmod((Run.difficulty - 1.0) / Run.RULES.coefficient_per_tier, 1.0)
	_place_lock_marker()
	# Every frame while something is in reach: price and refusal (a charging teleporter) change on their own.
	if interact_prompt.visible or (is_instance_valid(hero) and is_instance_valid(hero.focused)):
		_refresh_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if run_end.visible and _is_restart(event):
		get_viewport().set_input_as_handled()
		if Net.online():
			if multiplayer.is_server():
				Log.info("hud", "restart pressed on the run-end screen: the host starts a new run for everyone")
				Net.start_game()
			else:
				Log.info("hud", "restart pressed on a client: only the host can start a new run")
				run_end_hint.text = "Waiting for the host to start a new run"
			return
		Log.info("hud", "restart pressed on the run-end screen: reloading the scene")
		get_tree().reload_current_scene()


## Enter or the pad's start button. Not ui_accept: it holds Space and pad A, which are jump.
func _is_restart(event: InputEvent) -> bool:
	if event is InputEventKey and event.pressed and not event.is_echo():
		var key := (event as InputEventKey).physical_keycode
		return key == restart_key or key == KEY_KP_ENTER
	if event is InputEventJoypadButton and event.pressed:
		return (event as InputEventJoypadButton).button_index == JOY_BUTTON_START
	return false


# --- Run state -----------------------------------------------------------------

func _on_gold_changed(gold: int) -> void:
	gold_label.text = "$%d" % gold


func _on_xp_changed(xp: float, needed: float, level: int) -> void:
	level_label.text = "LV %d" % level
	xp_bar.max_value = maxf(needed, 0.001)
	xp_bar.value = xp


func _on_difficulty_changed(_coefficient: float, tier: String) -> void:
	tier_label.text = tier


func _on_objective_changed(text: String) -> void:
	objective_label.text = text


func _on_health_changed(current: float, maximum: float) -> void:
	health_bar.max_value = maxf(maximum, 1.0)
	health_bar.value = current
	health_label.text = "%d / %d" % [ceili(current), roundi(maximum)]
	var low := current < maximum * tuning.low_health_fraction
	_health_fill.bg_color = tuning.low_health_color if low else tuning.health_color


# --- Aim and interact ----------------------------------------------------------

func _on_target_changed(target: Actor) -> void:
	crosshair.locked = target != null


func _place_lock_marker() -> void:
	var target: Actor = hero.target if is_instance_valid(hero) else null
	var on_screen := is_instance_valid(target) and target.alive and not hero.camera.is_position_behind(target.center())
	lock_marker.visible = on_screen
	if on_screen:
		lock_marker.position = hero.camera.unproject_position(target.center()) - lock_marker.size / 2.0


func _on_focus_changed(_interactable: Interactable) -> void:
	_refresh_prompt()


func _refresh_prompt() -> void:
	var it: Interactable = hero.focused if is_instance_valid(hero) else null
	if not is_instance_valid(it) or not it.refusal(hero).is_empty():
		interact_prompt.visible = false
		return
	interact_prompt.visible = true
	var price := it.cost()
	var color := tuning.affordable_color if Run.gold >= price else tuning.too_expensive_color
	interact_prompt.text = "[%s] %s%s" % [_key_name(&"interact"), it.prompt, ("  $%d" % price) if price > 0 else ""]
	interact_prompt.add_theme_color_override(&"font_color", color if price > 0 else Color.WHITE)


# --- Items ---------------------------------------------------------------------

func _rebuild_items() -> void:
	_fill_items(item_strip, tuning.item_icon_size)


func _fill_items(box: Container, side: float) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if inventory == null:
		return
	for def in inventory.items():
		var icon := ItemIcon.new()
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		icon.setup(def, inventory.count_of(def.id), catalog.color_of(def.rarity), side)
		box.add_child(icon)


# --- Boss bar ------------------------------------------------------------------

func _on_boss_spawned(boss: Actor) -> void:
	if boss == null or bosses.has(boss):
		return
	bosses.append(boss)
	boss.health_changed.connect(_on_boss_health_changed.unbind(2))
	boss.died.connect(_on_boss_died.unbind(1))
	boss_name.text = boss.display_name if bosses.size() == 1 else "%s and %d more" % [bosses[0].display_name, bosses.size() - 1]
	_update_boss_bar()
	if not boss_bar.visible:
		boss_bar.visible = true
		Log.info("hud", "boss bar shown: %s" % boss.display_name)


func _on_boss_health_changed() -> void:
	_update_boss_bar()


func _on_boss_died() -> void:
	_update_boss_bar()


func _update_boss_bar() -> void:
	var total := 0.0
	var maximum := 0.0
	for boss in bosses:
		if is_instance_valid(boss):
			maximum += boss.max_health()
			total += boss.health if boss.alive else 0.0
	boss_health.max_value = maxf(maximum, 1.0)
	boss_health.value = total
	boss_health_label.text = "%d / %d" % [ceili(total), roundi(maximum)]
	if boss_bar.visible and total <= 0.0:
		_hide_boss_bar("all bosses dead")


func _on_bosses_defeated() -> void:
	if boss_bar.visible:
		_hide_boss_bar("bosses defeated")


func _hide_boss_bar(reason: String) -> void:
	boss_bar.visible = false
	bosses.clear()
	Log.info("hud", "boss bar hidden: %s" % reason)


# --- Damage numbers ------------------------------------------------------------

func _on_hit_landed(info: DamageInfo, victim: Actor, dealt: float) -> void:
	if not is_instance_valid(hero) or not is_instance_valid(victim) or dealt <= 0.0:
		return
	var number := DamageNumber.new()
	number.camera = hero.camera
	number.world_position = info.position if info.position != Vector3.ZERO else victim.center()
	number.lifetime = tuning.number_lifetime
	number.rise_speed = tuning.number_rise_speed
	number.offset = Vector2(randf_range(-tuning.number_spread, tuning.number_spread), 0.0)
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_size := tuning.number_size
	var color := tuning.number_color
	if victim == hero:
		color = tuning.hurt_number_color
	elif info.crit:
		font_size = tuning.crit_number_size
		color = tuning.crit_number_color
	elif info.proc_coefficient <= 0.0:
		font_size = tuning.minor_number_size
		color = tuning.minor_number_color
	number.text = ("%d!" if info.crit and victim != hero else "%d") % maxi(roundi(dealt), 1)
	number.add_theme_font_size_override(&"font_size", font_size)
	number.add_theme_color_override(&"font_color", color)
	number.position = Vector2(-1000, -1000)
	damage_numbers.add_child(number)


# --- Run end -------------------------------------------------------------------

func _on_run_ended(won: bool) -> void:
	run_end_title.text = "STAGE CLEARED" if won else "THE RANGER FELL"
	run_end_title.add_theme_color_override(&"font_color", Color(0.5, 1, 0.55) if won else Color(1, 0.4, 0.35))
	var item_total := inventory.total_items() if inventory != null else 0
	run_end_summary.text = "Time %s    Level %d    Items %d" % [_clock(Run.elapsed), Run.level, item_total]
	_fill_items(run_end_items, tuning.item_icon_size)
	run_end.visible = true
	interact_prompt.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Log.info("hud", "run-end screen shown: %s, time %s, level %d, %d items" % ["won" if won else "lost", _clock(Run.elapsed), Run.level, item_total])


# --- Helpers -------------------------------------------------------------------

static func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%02d:%02d" % [floori(s / 60.0), s % 60]


## The first key or button bound to `action`, as a short label.
static func _key_name(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "?"
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			return "M%d" % (event as InputEventMouseButton).button_index
	return "?"
