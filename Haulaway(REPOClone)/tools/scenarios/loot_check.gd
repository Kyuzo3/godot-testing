## The loot and UI check on ui/test_main.tscn: the spawner fills the spots under its rules, a
## valuable shatters into debris at 0, items in the cart ride along when it is pushed by the handle,
## the HUD shows the haul, the goal, the aim prompts and the held item's value, the map opens, the lose
## screen appears when the player dies, Enter reloads and refills the level, and the win screen shows.
##   powershell -File .claude/scripts/play.ps1 -Scene res://ui/test_main.tscn -Scenario res://tools/scenarios/loot_check.gd -Seconds 120
extends Scenario

const DECANTER := preload("res://loot/valuables/crystal_decanter.tscn")
const WATCH := preload("res://loot/valuables/pocket_watch.tscn")
const BUNDLE := preload("res://loot/valuables/banknote_bundle.tscn")
const MUSIC_BOX := preload("res://loot/valuables/brass_music_box.tscn")
const GOBLET := preload("res://loot/valuables/silver_goblet.tscn")


func run() -> void:
	await check_spawner()
	await check_break()
	await check_cart()
	await check_big_scenes()
	await check_hud()
	await check_lose_and_restart()


func spawner() -> ValuableSpawner:
	return get_tree().get_first_node_in_group(&"valuable_spawner") as ValuableSpawner


func hud() -> Hud:
	return get_tree().get_first_node_in_group(&"hud") as Hud


func spawn(scene: PackedScene, at: Vector3) -> Valuable:
	var v := scene.instantiate() as Valuable
	main().add_child(v)
	v.global_position = at
	return v


func check_spawner() -> void:
	step("the spawner filled the spots")
	var s := spawner()
	check(s != null, "a spawner is in the scene")
	if s == null:
		return
	var sizes := {}
	for scene: PackedScene in s._scene_sizes:
		sizes[s._scene_sizes[scene]] = true
	check(sizes.size() == Valuable.Size.size(), "the catalogue has every size class: %d of %d (%d scenes)" % [sizes.size(), Valuable.Size.size(), s._scene_sizes.size()])
	check(s.placed.size() > 0, "it placed %d valuables" % s.placed.size())
	var counts: Array[int] = []
	counts.resize(Valuable.Size.size())
	counts.fill(0)
	var rolled_ok := true
	var biggest := 0
	for v in s.placed:
		counts[v.size] += 1
		biggest = maxi(biggest, v.value())
		var lv := v as LootValuable
		if lv != null and (v.base_value < lv.value_min or v.base_value > lv.value_max or v.base_value % lv.value_step != 0):
			rolled_ok = false
			Log.info("scenario", "%s rolled %d outside %d..%d step %d" % [v.display_name, v.base_value, lv.value_min, lv.value_max, lv.value_step])
	var caps_ok := true
	for i in counts.size():
		if counts[i] > s.size_caps[i]:
			caps_ok = false
	check(caps_ok, "size counts %s stay under the caps %s" % [counts, s.size_caps])
	check(rolled_ok, "every rolled value is in its range and a multiple of its step")
	var total := Haul.value_left()
	var budget := s.max_total_value
	var capped := counts[0] >= s.size_caps[0] and counts[1] >= s.size_caps[1] and counts[2] >= s.size_caps[2]
	check(total >= budget or capped or s.placed.size() >= s.max_count, "it filled up to the budget or the caps: level worth %d, budget %d, caps hit %s" % [total, budget, capped])
	check(total < budget + biggest + 1, "it overshot by at most one item (%d < %d + %d)" % [total, budget, biggest])


func check_break() -> void:
	step("a fragile valuable shatters into debris at 0")
	var v := spawn(DECANTER, Vector3(0, 0.3, 4))
	var item_name := v.display_name
	var destroyed := [false]
	var on_destroyed := func(d: Valuable, _r: String) -> void:
		if d == v:
			destroyed[0] = true
	Haul.valuable_destroyed.connect(on_destroyed)
	await seconds(1.8)
	var drops := 0
	while is_instance_valid(v) and drops < 8:
		drops += 1
		v.global_position = Vector3(0, 6, 4)
		v.linear_velocity = Vector3.ZERO
		await seconds(1.4)
		if is_instance_valid(v):
			Log.info("scenario", "drop %d: %s at %d/%d" % [drops, item_name, v.value(), v.base_value])
	Haul.valuable_destroyed.disconnect(on_destroyed)
	check(not is_instance_valid(v) and destroyed[0], "%s broke after %d drops" % [item_name, drops])
	var debris := get_tree().get_nodes_in_group(&"debris")
	check(debris.size() > 0, "%d debris pieces flew out" % debris.size())
	var grabbable := debris.filter(func(d: Node) -> bool: return d is Grabbable)
	check(grabbable.is_empty(), "debris is not grabbable")
	await seconds(3.5)
	check(get_tree().get_nodes_in_group(&"debris").is_empty(), "the debris is gone a few seconds later")


func check_cart() -> void:
	step("items in the cart ride along when it is pushed by the handle")
	var cart := get_tree().get_first_node_in_group(&"cart") as Cart
	check(cart != null, "a cart is in the scene")
	if cart == null:
		return
	var items: Array[Valuable] = [
		spawn(WATCH, cart.to_global(Vector3(-0.3, 0.7, -0.15))),
		spawn(BUNDLE, cart.to_global(Vector3(0.1, 0.7, 0.15))),
		spawn(MUSIC_BOX, cart.to_global(Vector3(0.35, 0.7, -0.1))),
	]
	await seconds(2.0)
	check(cart.contents().size() == 3, "3 items in the cart, worth %d (display %s)" % [cart.contents_value(), cart.display.text])
	var values: Array[int] = []
	for v in items:
		values.append(v.value())
	var p := player()
	var cart_start := cart.global_position
	var item_start: Array[Vector3] = []
	for v in items:
		item_start.append(v.global_position)
	p.global_position = cart.to_global(Vector3(2.2, 0, 0))
	await frames(5)
	p.look_toward(cart.handle.global_position)
	await frames(2)
	Input.action_press(&"grab")
	await frames(4)
	check(p.beam.held == cart and cart.driving, "the beam holds the cart by its handle (driving %s)" % cart.driving)
	var goal := p.global_position + Vector3(-5, 0, 0)
	await walk_to(goal, 0.5, 12.0)
	await seconds(0.5)
	Input.action_release(&"grab")
	await seconds(1.0)
	var moved := cart.global_position.distance_to(cart_start)
	check(moved > 2.5, "the cart rolled %.1f m" % moved)
	var upright := cart.global_basis.y.dot(Vector3.UP) > 0.99
	check(upright, "the cart stayed upright")
	for i in items.size():
		var v := items[i]
		var ok := is_instance_valid(v) and v in cart.contents()
		var d := v.global_position.distance_to(item_start[i]) if is_instance_valid(v) else 0.0
		check(ok and d > 2.5, "%s rode along %.1f m and is still in the cart" % [v.display_name if is_instance_valid(v) else "item", d])
		if is_instance_valid(v):
			check(v.value() == values[i], "%s kept its value in the padded bed (%d)" % [v.display_name, v.value()])


func check_hud() -> void:
	step("the HUD shows the haul, the goal and the held item's value")
	var h := hud()
	check(h != null, "a HUD is in the scene")
	if h == null:
		return
	var p := player()
	await frames(2)
	var quota := Money.format(Haul.rules.quota)
	check(h.haul_label.text.contains("$%s" % quota) and h.haul_label.text.contains("$%s" % Money.format(Haul.extracted)), "haul label: '%s'" % h.haul_label.text)
	check(h.objective_label.text.begins_with("Activate an extraction point"), "objective before activating: '%s'" % h.objective_label.text)
	var west := level().get_node(^"ExtractionWest") as ExtractionPoint
	var button := west.get_node(^"Button") as Node3D
	p.global_position = west.global_position + Vector3(1.75, 0, 0.2)
	await frames(3)
	p.look_toward(button.global_position)
	await frames(3)
	check(h.crosshair.mode == Crosshair.Mode.INTERACT and h.prompt_label.visible and h.prompt_label.text.contains(west.interact_prompt()), "aiming at the button: crosshair %s, prompt '%s'" % [Crosshair.Mode.keys()[h.crosshair.mode], h.prompt_label.text])
	p.interact()
	await frames(3)
	check(h.extraction_label.visible and h.extraction_label.text.contains("$%s" % Money.format(west.goal)), "extraction label: '%s' (goal %d)" % [h.extraction_label.text, west.goal])
	check(h.objective_label.text.begins_with("Fill the extraction") and h.objective_label.text.contains(Money.format(west.goal)), "objective while active: '%s'" % h.objective_label.text)

	var goblet := spawn(GOBLET, p.global_position + Vector3(0, 0.3, -1.5))
	await seconds(0.6)
	p.look_toward(goblet.global_position)
	await frames(3)
	check(h.crosshair.mode == Crosshair.Mode.GRAB and h.prompt_label.text.contains(goblet.display_name), "aiming at the goblet: crosshair %s, prompt '%s'" % [Crosshair.Mode.keys()[h.crosshair.mode], h.prompt_label.text])
	check(await grab(goblet), "the beam holds the goblet")
	await frames(3)
	var held_text := h.held_label.text
	check(h.held_label.visible and held_text.contains(goblet.display_name) and held_text.contains("$%s" % Money.format(goblet.value())), "held label: '%s' (value %d)" % [held_text, goblet.value()])
	check(h.crosshair.mode == Crosshair.Mode.HOLDING, "crosshair shows holding")
	var popups_before := h.popups.get_child_count()
	Haul.valuable_damaged.emit(goblet, 30, "scenario poke")
	check(h.popups.get_child_count() > popups_before, "a -$ popup shows for the held item")
	await _screenshot("hud")
	await let_go()

	h.map.forced_open = true
	await frames(3)
	check(h.map.visible and h.map._boxes.size() > 0, "the map opens with %d layout boxes, %d valuables found" % [h.map._boxes.size(), h.map.found_count()])
	await _screenshot("map")
	h.map.forced_open = false
	await frames(2)


func check_lose_and_restart() -> void:
	step("the lose screen appears when the player dies; Enter restarts")
	var h := hud()
	player().health.hurt(1000, null, "scenario")
	await frames(3)
	check(Haul.state == Haul.State.LOST, "the level is lost")
	check(h.end_screen.visible and h.end_screen.title_label.text.contains("didn't"), "lose screen: '%s' / '%s' / '%s'" % [h.end_screen.title_label.text, h.end_screen.haul_label.text, h.end_screen.time_label.text])
	await _screenshot("lose")
	var key := InputEventKey.new()
	key.keycode = KEY_ENTER
	key.pressed = true
	Input.parse_input_event(key)
	var restarted := await wait_until(func() -> bool: return Haul.state == Haul.State.PLAYING, 5.0)
	check(restarted, "Enter reloaded the scene and Haul is playing again")
	await frames(5)
	var s := spawner()
	check(s != null and s.placed.size() > 0, "the new spawner filled the level again (%d placed)" % (s.placed.size() if s != null else 0))
	check(hud() != null and not hud().end_screen.visible, "the new HUD has no end screen up")

	step("the win screen appears when the level is won")
	Haul.state = Haul.State.ALL_EXTRACTED
	Haul.win()
	await frames(3)
	var es := hud().end_screen
	check(es.visible and es.title_label.text == "Hauled away!", "win screen: '%s' / '%s' / '%s'" % [es.title_label.text, es.haul_label.text, es.time_label.text])
	check(not player().controls_enabled, "the player's controls are off on the win screen")


func check_big_scenes() -> void:
	step("the big, wide, tall and very tall scenes stand and settle without damage")
	var s := spawner()
	var scenes: Array[PackedScene] = []
	for scene: PackedScene in s._scene_sizes:
		if s._scene_sizes[scene] >= Valuable.Size.BIG:
			scenes.append(scene)
	var items: Array[Valuable] = []
	var x := -6.0
	for scene in scenes:
		var v := scene.instantiate() as Valuable
		main().add_child(v)
		v.global_position = Vector3(x, s._bottom_offset(v) + s.drop_height, -2.5)
		items.append(v)
		x += 2.4
	await seconds(3.0)
	for v in items:
		var ok := is_instance_valid(v) and v.value() == v.base_value and v.global_basis.y.dot(Vector3.UP) > 0.95
		check(ok, "%s (%s, mass %.1f) stands at full value %d" % [v.display_name, Valuable.Size.keys()[v.size], v.mass, v.value()])
		v.queue_free()


## Headless runs use a dummy renderer: this logs whether a frame could be captured.
func _screenshot(tag: String) -> void:
	# Headless runs draw nothing: frame_post_draw never fires and get_image() errors.
	if DisplayServer.get_name() == "headless":
		Log.info("scenario", "screenshot %s skipped: headless display, nothing is drawn" % tag)
		return
	await RenderingServer.frame_post_draw
	var tex := get_viewport().get_texture()
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		Log.info("scenario", "screenshot %s: no image (renderer %s, display %s)" % [tag, RenderingServer.get_current_rendering_driver_name(), DisplayServer.get_name()])
		return
	var path := "user://hud_%s.png" % tag
	img.save_png(path)
	Log.info("scenario", "screenshot %s saved to %s (%dx%d)" % [tag, ProjectSettings.globalize_path(path), img.get_width(), img.get_height()])
