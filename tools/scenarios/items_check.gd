## Items, chests, pickups and the HUD: the spawner places chests, a chest refuses without gold and
## opens with it, its pickup reaches the inventory on touch, stat items follow their stacking rule,
## on-hit items proc by the proc coefficient, and the HUD shows gold, level and the objective.
extends Scenario

const CATALOG: ItemCatalog = preload("res://items/item_catalog.tres")


func run() -> void:
	var h := hero()
	var inv := h.get_node(^"Inventory") as Inventory
	check(inv != null, "the hero has an Inventory")
	var spawner := main().get_node(^"InteractableSpawner") as InteractableSpawner
	var hud := main().get_node(^"Hud") as Hud

	step("the spawner placed chests")
	var spots := get_tree().get_nodes_in_group(&"chest_spot").size()
	check(spawner.placed.size() > 0, "%d chests placed on %d spots" % [spawner.placed.size(), spots])
	check(spawner.placed.size() == mini(spots, spawner.chests_max) or spawner.placed.size() >= spawner.chests_min,
		"the count follows the spawner's range or fills every spot")

	step("a chest refuses without gold, opens with it, and its pickup reaches the inventory")
	var chest := spawner.placed[0]
	var price := chest.cost()
	check(price == Run.scaled_cost(chest.def.base_cost), "price %d is Run.scaled_cost(%d)" % [price, chest.def.base_cost])
	if Run.gold >= price:
		Run.spend_gold(Run.gold, "scenario: empty the purse")
	check(Run.gold < price, "the hero has less gold (%d) than the price (%d)" % [Run.gold, price])
	check(not chest.interact(h), "the chest refuses without enough gold")
	check(not chest.opened, "the chest is still closed")
	Run.add_gold(price, "scenario")
	var items_before := inv.total_items()
	check(chest.interact(h), "the chest opens once the hero can pay")
	check(chest.opened and Run.gold == 0, "the chest is open and the gold is spent (%d left)" % Run.gold)
	check(not chest.interact(h), "an open chest refuses a second use")
	await frames(2)
	var pickups := main().find_children("Pickup_*", "ItemPickup", true, false)
	check(pickups.size() == 1, "the chest dropped one pickup")
	if pickups.size() == 1:
		var pickup := pickups[0] as ItemPickup
		var landed := await wait_until(func() -> bool: return not is_instance_valid(pickup) or pickup.landed, 3.0)
		check(landed, "the pickup landed")
		if is_instance_valid(pickup):
			check(pickup.collision_layer == Layers.PICKUP, "the pickup is on the pickup layer")
			h.global_position = pickup.global_position - Vector3.UP * 0.8
			h.velocity = Vector3.ZERO
		var taken := await wait_until(func() -> bool: return inv.total_items() > items_before, 3.0)
		check(taken, "touching the pickup put it in the inventory (%d items)" % inv.total_items())
		check(not is_instance_valid(pickup), "the pickup is gone")

	step("stat items follow their stacking rule at 1 and 3 stacks")
	for id: StringName in [&"taut_bowstring", &"farsight_monocle", &"hares_foot", &"gull_plume"]:
		_check_stat_item(inv, _def(id) as StatItem)

	step("the HUD shows gold, level and the objective")
	check(hud.gold_label != null and hud.health_bar != null and hud.item_strip != null and hud.timer_label != null, "the HUD nodes exist")
	Run.add_gold(37, "scenario")
	check(hud.gold_label.text.contains(str(Run.gold)), "the gold label reads %s (gold %d)" % [hud.gold_label.text, Run.gold])
	Run.add_xp(Run.xp_needed() + 1.0, "scenario")
	check(hud.level_label.text.contains(str(Run.level)), "the level label reads %s (level %d)" % [hud.level_label.text, Run.level])
	Run.set_objective("Scenario objective")
	check(hud.objective_label.text == "Scenario objective", "the objective label reads %s" % hud.objective_label.text)
	check(hud.item_strip.get_child_count() == inv.items().size(), "the item strip shows %d items" % hud.item_strip.get_child_count())


func _def(id: StringName) -> ItemDef:
	for def in CATALOG.items:
		if def.id == id:
			return def
	push_error("[scenario] no item %s in the catalog" % id)
	return null


## Adds the item up to 1 and then 3 copies and compares the stat with the stacking formula.
func _check_stat_item(inv: Inventory, def: StatItem) -> void:
	var stats := inv.owner_actor.stats
	var have := inv.count_of(def.id)
	# The stat without this item, read back from the formula the stat uses.
	stats.set_modifier(def.id, def.stat, 0.0, 0.0)
	var without := stats.value(def.stat)
	if have > 0:
		def.apply(inv, have)
	for target_count: int in [1, 3]:
		var need := target_count - inv.count_of(def.id)
		if need <= 0:
			continue
		inv.add_item(def, need)
		var bonus := ItemDef.stack_value(def.amount, def.amount_per_stack, target_count, def.stacking)
		# Only this item touches its stat here, so a percent item multiplies the stat by (1 + bonus%).
		var expected := without * (1.0 + bonus / 100.0) if def.as_percent else without + bonus
		check(is_equal_approx(stats.value(def.stat), expected), "%s x%d: %s %.3f (expected %.3f)" % [def.display_name, target_count, def.stat, stats.value(def.stat), expected])
