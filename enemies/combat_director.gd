class_name CombatDirector
extends RefCounted
## The running state of one continuous director: its credits, its timer and the wave it is spawning.
## A wave keeps buying the same card until it cannot afford it, the wave is full, or the cap is hit.
## Every spend and every skip is logged with its reason.

var def: CombatDirectorDef
var credits: float = 0.0
var card: SpawnCard
var wave_count: int = 0
var _director: Director
var _timer: float = 0.0


func _init(definition: CombatDirectorDef, director: Director) -> void:
	def = definition
	_director = director
	credits = def.initial_credits


func tick(delta: float) -> void:
	credits += _director.credits_per_second(def.credit_multiplier) * delta
	_timer -= delta
	if _timer > 0.0:
		return
	if _attempt():
		_timer = randf_range(def.wave_interval_min, def.wave_interval_max)
	else:
		_timer = randf_range(def.between_waves_min, def.between_waves_max)
		Log.info("director", "%s: next try in %.1f s" % [def.display_name, _timer])


func _attempt() -> bool:
	var alive := _director.alive_monsters()
	if alive >= _director.tuning.monster_cap:
		_end_wave("monster cap reached (%d/%d)" % [alive, _director.tuning.monster_cap])
		return false
	if card == null:
		card = _director.pick_card(_director.tuning.cards, credits, true)
		wave_count = 0
		if card == null:
			Log.info("director", "%s: skip, nothing affordable (%.1f credits)" % [def.display_name, credits])
			return false
		Log.info("director", "%s: wave of %s starts (%.1f credits, cost %d)" % [def.display_name, Director.card_name(card), credits, card.cost])
	if wave_count >= def.max_spawns_per_wave:
		_end_wave("wave full (%d spawns)" % wave_count)
		return false
	if card.cost > credits:
		_end_wave("cannot afford another %s (cost %d, %.1f credits)" % [Director.card_name(card), card.cost, credits])
		return false
	var point := _director.find_spawn_point(_director.spawn_center(), _director.tuning.spawn_distance_min, _director.tuning.spawn_distance_max, card.flying)
	if not point.is_finite():
		Log.info("director", "%s: skip %s, no spawn point near the hero (nothing spent)" % [def.display_name, Director.card_name(card)])
		return false
	credits -= card.cost
	wave_count += 1
	_director.spawn(card, point, def.reward_multiplier, "%s (spent %d, %.1f credits left, wave %d/%d)" % [
		def.display_name, card.cost, credits, wave_count, def.max_spawns_per_wave])
	return true


func _end_wave(reason: String) -> void:
	if card != null:
		Log.info("director", "%s: wave of %s ends: %s" % [def.display_name, Director.card_name(card), reason])
	else:
		Log.info("director", "%s: skip, %s" % [def.display_name, reason])
	card = null
	wave_count = 0
