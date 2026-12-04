## Items, chests, pickups and the HUD: the spawner places chests, a chest refuses without gold and
## opens with it, its pickup reaches the inventory on touch, stat items follow their stacking rule,
## on-hit items proc by the proc coefficient, and the HUD shows gold, level and the objective.
## Runs on the flat test arena, so item hits land the same way every time:
##   powershell -File .claude/scripts/play.ps1 -Scene res://tools/arena/arena_main.tscn -Scenario res://tools/scenarios/items_check.gd -Seconds 120
extends Scenario

const CATALOG: ItemCatalog = preload("res://items/item_catalog.tres")


func run() -> void:
	var h := hero()
	var inv := h.get_node(^"Inventory") as Inventory
	check(inv != null, "the hero has an Inventory")
	var spawner := main().get_node(^"InteractableSpawner") as InteractableSpawner
	var hud := main().get_node(^"Hud") as Hud
	_quiet_the_stage()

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
	var gold_before := Run.gold
	var items_before := inv.total_items()
	check(chest.interact(h), "the chest opens once the hero can pay")
	check(chest.opened and Run.gold == gold_before - price, "the chest is open and the price is paid (%d left)" % Run.gold)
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

	step("block chance is hyperbolic")
	var button := _def(&"lucky_button") as BlockItem
	for n: int in [1, 3]:
		var expected := 100.0 * (1.0 - 1.0 / (1.0 + button.amount / 100.0 * n))
		check(is_equal_approx(button.block_chance(n), expected), "%s x%d: block %.2f%% (expected %.2f%%)" % [button.display_name, n, button.block_chance(n), expected])

	step("an on-hit item procs by the proc coefficient")
	# The chest dropped a random item: take away any that acts on hits, so the checks below only see the item under test.
	for def in inv.items():
		if not def is StatItem:
			inv.remove_item(def, inv.count_of(def.id))
	Combat.hit_landed.connect(_record_hit)
	var barb := _def(&"thorn_barb") as BleedItem
	# Enough copies for a sure proc at proc coefficient 1.
	var need := ceili(100.0 / barb.amount_per_stack)
	inv.add_item(barb, maxi(need - inv.count_of(barb.id), 0))
	var near := h.global_position + Vector3(0, 0, -6)
	var dummy := spawn_dummy(near, 5000.0)
	await frames(2)
	Combat.deal(DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0), dummy)
	check(dummy.find_children("*", "DamageOverTime", false, false).size() == 1, "a proc coefficient 1 hit made the dummy bleed")
	await seconds(barb.duration + 0.5)
	var bled := _dealt_by(dummy, barb.id)
	var expected_bleed := h.stats.value(Stats.DAMAGE) * barb.total_damage
	check(is_equal_approx(snappedf(bled, 0.01), snappedf(expected_bleed, 0.01)), "the bleed dealt %.2f (hero damage x %.2f = %.2f)" % [bled, barb.total_damage, expected_bleed])
	var dummy_zero := spawn_dummy(near + Vector3(4, 0, 0), 5000.0)
	await frames(2)
	Combat.deal(DamageInfo.from_attacker(h, 1.5, &"scenario_proc0", 0.0), dummy_zero)
	check(dummy_zero.find_children("*", "DamageOverTime", false, false).is_empty(), "a proc coefficient 0 hit never bleeds")
	await seconds(0.5)
	check(_dealt_by(dummy_zero, barb.id) == 0.0, "no bleed damage from the proc 0 hit")

	step("a conditional damage item adds a bonus hit that procs nothing")
	var wedge := _def(&"splitting_wedge") as DamageBonusItem
	inv.add_item(wedge)
	var fresh := spawn_dummy(near + Vector3(-4, 0, 0), 5000.0)
	await frames(2)
	var trigger := DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0)
	Combat.deal(trigger, fresh)
	var bonus := _dealt_by(fresh, wedge.id)
	check(is_equal_approx(bonus, trigger.amount * wedge.amount / 100.0), "a full-health dummy took a %.2f bonus (%.0f%% of %.2f)" % [bonus, wedge.amount, trigger.amount])
	var bleeds_on_fresh := fresh.find_children("*", "DamageOverTime", false, false).size()
	check(bleeds_on_fresh == 1, "only the skill hit bled, not the bonus hit (%d bleeds)" % bleeds_on_fresh)
	Combat.hit_landed.disconnect(_record_hit)
	for d: Actor in [dummy, dummy_zero, fresh]:
		if is_instance_valid(d):
			d.queue_free()

	await _check_every_effect(inv, near)

	step("the boss bar follows a boss")
	var boss := spawn_dummy(near + Vector3(0, 0, -10), 300.0)
	boss.is_boss = true
	boss.display_name = "Scenario Boss"
	Run.boss_spawned.emit(boss)
	check(hud.boss_bar.visible and hud.boss_name.text == "Scenario Boss", "the boss bar shows the boss")
	Combat.deal(DamageInfo.fixed(100.0, &"scenario"), boss)
	check(is_equal_approx(hud.boss_health.value, boss.health), "the boss bar reads %.0f (boss %.0f)" % [hud.boss_health.value, boss.health])
	Combat.deal(DamageInfo.fixed(1000.0, &"scenario"), boss)
	check(not hud.boss_bar.visible, "the boss bar hides when the boss dies")

	step("the run-end screen")
	Run.end_run(false, "scenario")
	await frames(1)
	check(hud.run_end.visible, "the run-end screen shows")
	check(hud.run_end_items.get_child_count() == inv.items().size(), "it lists the %d carried items" % hud.run_end_items.get_child_count())

	step("the restart key reloads the stage and starts a fresh run")
	var old_id := main().get_instance_id()
	var press := InputEventKey.new()
	press.physical_keycode = hud.restart_key
	press.pressed = true
	Input.parse_input_event(press)
	var reloaded := await wait_until(func() -> bool: return get_tree().current_scene != null and get_tree().current_scene.get_instance_id() != old_id and main() != null and main().is_node_ready(), 5.0)
	check(reloaded, "the stage reloaded")
	if reloaded:
		var new_inv := hero().get_node(^"Inventory") as Inventory
		var new_hud := main().get_node(^"Hud") as Hud
		check(Run.running and Run.hero == hero(), "a new run is running with the new hero")
		check(new_inv.total_items() == 0, "the new hero carries nothing")
		check(not new_hud.run_end.visible, "the run-end screen is gone")


## Turns off the monster director and removes monsters, so only this scenario's hits land.
func _quiet_the_stage() -> void:
	var director := main().get_node_or_null(^"Director")
	if director != null:
		director.process_mode = Node.PROCESS_MODE_DISABLED
	for node in get_tree().get_nodes_in_group(&"actors"):
		var actor := node as Actor
		if actor != null and actor.team == Actor.Team.MONSTER:
			actor.queue_free()
	Log.info("scenario", "director off, monsters removed")


## Runs every other effect once, with copies of the defs whose chances are forced to 100%,
## and checks each did its job without proccing itself again.
func _check_every_effect(inv: Inventory, near: Vector3) -> void:
	var h := inv.owner_actor as Hero
	for def in inv.items():
		if not def is StatItem:
			inv.remove_item(def, inv.count_of(def.id))
	_hits.clear()
	Combat.hit_landed.connect(_record_hit)

	step("chain lightning arcs to the others and never procs itself")
	var lyre := _def(&"storm_lyre").duplicate() as ChainLightningItem
	lyre.chance = 100.0
	inv.add_item(lyre)
	var group: Array[TargetDummy] = []
	for i in 4:
		group.append(spawn_dummy(near + Vector3(-12 + i * 2.5, 0, -8), 5000.0))
	await frames(2)
	Combat.deal(DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0), group[0])
	var arcs := _hits.filter(func(hit: Array) -> bool: return hit[0] == lyre.id).size()
	check(arcs == mini(int(lyre.stacked(1)), group.size() - 1), "%d lightning arcs from one hit (%d targets at one copy)" % [arcs, int(lyre.stacked(1))])
	inv.remove_item(lyre)

	step("a seeking missile lands, and its own hit fires no second missile")
	var pod := _def(&"seeker_pod").duplicate() as MissileItem
	pod.chance = 100.0
	inv.add_item(pod)
	_hits.clear()
	# Close in: a fast missile that turns too slowly circles a near target forever.
	h.global_position = group[1].global_position + Vector3(0, 0, 3)
	h.velocity = Vector3.ZERO
	await frames(1)
	Combat.deal(DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0), group[1])
	var landed_missile := await wait_until(func() -> bool: return _hits.any(func(hit: Array) -> bool: return hit[0] == pod.id), 2.0)
	check(landed_missile, "the missile reached a target 3 m away")
	await seconds(1.0)
	var missiles := _hits.filter(func(hit: Array) -> bool: return hit[0] == pod.id).size()
	check(missiles == 1, "one missile hit (%d)" % missiles)
	inv.remove_item(pod)

	step("a sticky charge blows up on the group")
	var charge := _def(&"clinging_charge").duplicate() as StickyBombItem
	charge.amount = 100.0
	inv.add_item(charge)
	_hits.clear()
	Combat.deal(DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0), group[2])
	var bombs := main().find_children("*", "StickyBomb", true, false)
	check(bombs.size() == 1, "a charge stuck to the target")
	await seconds((bombs[0] as StickyBomb).fuse + 0.3 if bombs.size() == 1 else 0.1)
	check(_hits.any(func(hit: Array) -> bool: return hit[0] == charge.id), "the charge blew up (%d blast hits)" % _hits.filter(func(hit: Array) -> bool: return hit[0] == charge.id).size())
	inv.remove_item(charge)

	step("kills burst into fire and drop a healing orb")
	inv.add_item(_def(&"pitch_jar"))
	inv.add_item(_def(&"hunters_trophy"))
	_hits.clear()
	# Set health directly: a carried block item could stop a scripted hurt hit.
	h.health = h.max_health() - 30.0
	var hurt := h.health
	var victim := group[3]
	Combat.deal(DamageInfo.fixed(victim.health + 1.0, &"scenario_kill", h), victim)
	check(_hits.any(func(hit: Array) -> bool: return hit[0] == &"pitch_jar"), "the kill burst hit %d neighbours" % _hits.filter(func(hit: Array) -> bool: return hit[0] == &"pitch_jar").size())
	await frames(2)
	var orbs := main().find_children("*", "HealOrb", true, false)
	check(orbs.size() == 1, "the kill dropped a healing orb")
	if orbs.size() == 1:
		h.global_position = (orbs[0] as Node3D).global_position - Vector3.UP * 1.0
		h.velocity = Vector3.ZERO
		var orb_heal := (_def(&"hunters_trophy") as HealOrbItem).heal_for(inv, 1)
		check(await wait_until(func() -> bool: return h.health >= hurt + orb_heal - 0.01, 3.0), "the orb healed the hero by %.1f (%.1f -> %.1f)" % [orb_heal, hurt, h.health])
	inv.remove_item(_def(&"pitch_jar"))
	inv.remove_item(_def(&"hunters_trophy"))

	step("heal on hit, crit heal and crit frenzy")
	for id: StringName in [&"leech_vine", &"bloodthirst_hook", &"frenzy_totem"]:
		inv.add_item(_def(id))
	Combat.deal(DamageInfo.fixed(30.0, &"scenario_hurt"), h)
	var before_heal := h.health
	var speed_before := h.stats.value(Stats.ATTACK_SPEED)
	var crit_hit := DamageInfo.from_attacker(h, 1.5, &"scenario_hit", 1.0)
	crit_hit.crit = true
	Combat.deal(crit_hit, group[0])
	var heals := _def(&"leech_vine").stacked(1) * crit_hit.proc_coefficient + _def(&"bloodthirst_hook").stacked(1) * crit_hit.proc_coefficient
	check(h.health >= before_heal + heals - 0.01, "hit and crit heal %.1f (%.1f -> %.1f)" % [heals, before_heal, h.health])
	check(h.stats.value(Stats.ATTACK_SPEED) > speed_before, "a crit stacked attack speed (%.2f -> %.2f)" % [speed_before, h.stats.value(Stats.ATTACK_SPEED)])
	var frenzy := _def(&"frenzy_totem") as CritFrenzyItem
	await seconds(frenzy.buff_duration + 0.3)
	check(is_equal_approx(h.stats.value(Stats.ATTACK_SPEED), speed_before), "the frenzy wore off (%.2f)" % h.stats.value(Stats.ATTACK_SPEED))
	for id: StringName in [&"leech_vine", &"bloodthirst_hook", &"frenzy_totem"]:
		inv.remove_item(_def(id))

	step("safe regen and block")
	var moss := _def(&"resting_moss") as SafeRegenItem
	inv.add_item(moss)
	var regen_before := h.stats.value(Stats.REGEN)
	inv.seconds_since_hurt = moss.safe_after + 1.0
	await frames(2)
	check(is_equal_approx(h.stats.value(Stats.REGEN), regen_before + moss.stacked(1)), "regen rose by %s after %s s safe" % [moss.stacked(1), moss.safe_after])
	Combat.deal(DamageInfo.fixed(1.0, &"scenario_hurt"), h)
	await frames(2)
	check(is_equal_approx(h.stats.value(Stats.REGEN), regen_before), "regen dropped back when hurt")
	inv.remove_item(moss)
	var shield := _def(&"lucky_button").duplicate() as BlockItem
	shield.amount = 1000000.0
	inv.add_item(shield)
	var before_block := h.health
	Combat.deal(DamageInfo.fixed(10.0, &"scenario_hurt"), h)
	check(is_equal_approx(h.health, before_block), "a near-sure block healed the hit back (%.1f -> %.1f)" % [before_block, h.health])
	inv.remove_item(shield)

	Combat.hit_landed.disconnect(_record_hit)
	for d in group:
		if is_instance_valid(d):
			d.queue_free()


var _hits: Array = []


func _record_hit(info: DamageInfo, victim: Actor, dealt: float) -> void:
	_hits.append([info.source, victim, dealt])


func _hits_on(victim: Actor) -> Array:
	return _hits.filter(func(hit: Array) -> bool: return hit[1] == victim)


func _dealt_by(victim: Actor, source: StringName) -> float:
	var total := 0.0
	for hit: Array in _hits_on(victim):
		if hit[0] == source:
			total += hit[2]
	return total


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
