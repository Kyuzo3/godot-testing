class_name Inventory
extends Node
## The items the hero carries and what they do. A child of the hero (hero/hero.tscn).
## Counts items, calls each item's apply() when its count changes, and passes combat events
## (Combat.hit_landed, Combat.actor_killed) to the items' hooks with their counts.
##
## Proc chains: hits made by items carry the ids of the items in their chain (DamageInfo meta
## `proc_chain`), so an item never procs from a hit its own effect started, and proc coefficient 0
## hits never proc anything (design/REFERENCE.md §7d).

signal items_changed
signal item_added(def: ItemDef, count: int)

const CHAIN_META := &"proc_chain"
const BONUS_META := &"damage_bonus"

## The actor that carries the items (the hero).
var owner_actor: Actor
## Rolls for every chance-based item. Scenarios may seed it.
var rng := RandomNumberGenerator.new()
## Seconds since the owner last took damage. Items that wait for safety read it.
var seconds_since_hurt: float = 0.0
## Per-run item state, keyed by item id (buff stacks, timers). Defs are shared and hold none.
var state: Dictionary = {}
## During on_hit: the victim's health before the hit being handled (core has no pre-hit hook).
var victim_health_before: float = 0.0

var _counts: Dictionary[StringName, int] = {}
var _defs: Dictionary[StringName, ItemDef] = {}
## Item ids in the order they were first picked up (the HUD strip shows them in this order).
var _order: Array[StringName] = []


func _ready() -> void:
	owner_actor = get_parent() as Actor
	if owner_actor == null:
		push_error("[inventory] %s must be a child of an Actor" % get_path())
		return
	rng.randomize()
	Combat.before_hit.connect(_on_before_hit)
	Combat.hit_landed.connect(_on_hit_landed)
	Combat.actor_killed.connect(_on_actor_killed)
	Log.info("inventory", "ready on %s, rng seed %d" % [owner_actor.display_name, rng.seed])


## Adds `amount` copies of `def`, re-applies its effect and logs the new numbers.
func add_item(def: ItemDef, amount: int = 1) -> void:
	if def == null or def.id == &"":
		push_error("[inventory] add_item got an item with no id")
		return
	if not _counts.has(def.id):
		_order.append(def.id)
		_defs[def.id] = def
	_counts[def.id] = _counts.get(def.id, 0) + amount
	var count := _counts[def.id]
	def.apply(self, count)
	var effect := def.effect_text(self, count)
	Log.info("inventory", "item added: %s (%s) x%d%s" % [def.display_name, ItemDef.rarity_name(def.rarity), count, (": " + effect) if not effect.is_empty() else ""])
	item_added.emit(def, count)
	items_changed.emit()
	if is_local() and Net.online():
		_mirror_add.rpc(def.resource_path, amount)


## Takes away up to `amount` copies of `def` and re-applies its effect at the new count.
func remove_item(def: ItemDef, amount: int = 1) -> void:
	var have := count_of(def.id)
	if have <= 0 or amount <= 0:
		Log.info("inventory", "remove refused: no %s carried" % def.display_name)
		return
	var count := maxi(have - amount, 0)
	def.apply(self, count)
	if count == 0:
		_counts.erase(def.id)
		_defs.erase(def.id)
		_order.erase(def.id)
		state.erase(def.id)
	else:
		_counts[def.id] = count
	var effect := def.effect_text(self, count) if count > 0 else "gone"
	Log.info("inventory", "item removed: %s x%d left: %s" % [def.display_name, count, effect])
	items_changed.emit()


func count_of(id: StringName) -> int:
	return _counts.get(id, 0)


## Carried items in pickup order.
func items() -> Array[ItemDef]:
	var list: Array[ItemDef] = []
	for id in _order:
		list.append(_defs[id])
	return list


func total_items() -> int:
	var total := 0
	for count: int in _counts.values():
		total += count
	return total


# --- Helpers for item effects ------------------------------------------------

## Rolls a chance in percent, scaled by the hit's proc coefficient (§7d).
func roll(chance_percent: float, proc: float = 1.0) -> bool:
	return rng.randf() * 100.0 < chance_percent * proc


## Item ids that led to this hit.
func chain_of(info: DamageInfo) -> PackedStringArray:
	return info.get_meta(CHAIN_META, PackedStringArray()) if info.has_meta(CHAIN_META) else PackedStringArray()


## True when `def` may proc from this hit: it has a proc coefficient and `def` did not start it.
func can_proc(def: ItemDef, info: DamageInfo) -> bool:
	return info.proc_coefficient > 0.0 and not chain_of(info).has(String(def.id))


## A hit made by an item: it keeps the trigger's crit (no new roll, §3) and extends the proc chain.
## `parent` may be null for hits with no trigger (on-kill effects).
func item_hit(def: ItemDef, parent: DamageInfo, amount: float, proc: float) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = owner_actor
	info.amount = amount
	info.source = def.id
	info.proc_coefficient = proc
	var chain := PackedStringArray()
	if parent != null:
		info.crit = parent.crit
		chain = chain_of(parent).duplicate()
	chain.append(String(def.id))
	info.set_meta(CHAIN_META, chain)
	return info


## The owner's damage stat, times the crit multiplier if `crit` (for "base damage" effects).
func base_damage(crit: bool = false) -> float:
	var stats := owner_actor.stats
	return stats.value(Stats.DAMAGE) * (stats.value(Stats.CRIT_MULTIPLIER) if crit else 1.0)


## Item effects (procs, ticks, blocks) run only on the machine that owns this hero. Copies only hold
## the items, so stats and the HUD match.
func is_local() -> bool:
	return not Net.online() or (owner_actor != null and owner_actor.is_multiplayer_authority())


## Other machines add the same item to their copy of this hero.
@rpc("any_peer", "reliable")
func _mirror_add(def_path: String, amount: int) -> void:
	var def := load(def_path) as ItemDef
	if def == null:
		push_warning("[inventory] mirror: no item at %s" % def_path)
		return
	add_item(def, amount)


# --- Combat events -------------------------------------------------------------

## Items that change or stop a hit on the owner before it lands (block) define before_owner_hit().
func _on_before_hit(info: DamageInfo, victim: Actor) -> void:
	if not is_instance_valid(owner_actor) or not is_local() or victim != owner_actor:
		return
	for def in items():
		if def.has_method(&"before_owner_hit") and not info.canceled:
			def.call(&"before_owner_hit", self, info, _counts[def.id])


func _on_hit_landed(info: DamageInfo, victim: Actor, dealt: float) -> void:
	if not is_instance_valid(owner_actor) or not is_local():
		return
	if victim == owner_actor:
		seconds_since_hurt = 0.0
		for def in items():
			def.on_owner_hit(self, info, dealt, _counts[def.id])
	elif info.attacker == owner_actor:
		var before := victim.health + dealt
		# A snapshot: item hits inside the loop fire hit_landed again (and overwrite the field).
		for def in items():
			victim_health_before = before
			def.on_hit(self, info, victim, dealt, _counts[def.id])


func _on_actor_killed(info: DamageInfo, victim: Actor) -> void:
	if not is_instance_valid(owner_actor) or not is_local() or info.attacker != owner_actor:
		return
	for def in items():
		def.on_kill(self, info, victim, _counts[def.id])


func _physics_process(delta: float) -> void:
	if owner_actor == null or not owner_actor.alive or not is_local():
		return
	seconds_since_hurt += delta
	for def in items():
		if def.wants_tick():
			def.tick(self, delta, _counts[def.id])
