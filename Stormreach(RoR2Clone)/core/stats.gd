class_name Stats
extends RefCounted
## Live stats of one actor: base stats grown by level, plus modifiers from items and buffs.
## A modifier is added by source name, so an item can update or remove its own without touching others.
## Final value = (base + growth * (level - 1) + sum of flat) * (1 + sum of percent / 100).

signal changed

const MAX_HEALTH := &"max_health"
const REGEN := &"regen"
const ARMOR := &"armor"
const DAMAGE := &"damage"
const ATTACK_SPEED := &"attack_speed"
const CRIT_CHANCE := &"crit_chance"
const CRIT_MULTIPLIER := &"crit_multiplier"
const MOVE_SPEED := &"move_speed"
const JUMP_COUNT := &"jump_count"
## Multiplies every cooldown. Starts at 1; an item that cuts cooldowns by 25% adds percent -25.
const COOLDOWN_SCALE := &"cooldown_scale"

var base: BaseStats
var level: int = 1:
	set(value):
		level = value
		changed.emit()

## stat -> { source -> Vector2(flat, percent) }
var _mods: Dictionary = {}


func _init(base_stats: BaseStats) -> void:
	base = base_stats if base_stats != null else BaseStats.new()


func value(stat: StringName) -> float:
	var raw := 1.0 if stat == COOLDOWN_SCALE else float(base.get(stat))
	var growth_name := String(stat) + "_per_level"
	if growth_name in base:
		raw += float(base.get(growth_name)) * (level - 1)
	var flat := 0.0
	var percent := 0.0
	for mod: Vector2 in (_mods.get(stat, {}) as Dictionary).values():
		flat += mod.x
		percent += mod.y
	var result := (raw + flat) * (1.0 + percent / 100.0)
	# Armor may go negative (the victim takes more damage); nothing else may.
	return result if stat == ARMOR else maxf(result, 0.0)


## Sets or replaces the modifier `source` puts on `stat`. Zero flat and zero percent removes it.
func set_modifier(source: StringName, stat: StringName, flat: float, percent: float = 0.0) -> void:
	var by_source: Dictionary = _mods.get_or_add(stat, {})
	if is_zero_approx(flat) and is_zero_approx(percent):
		by_source.erase(source)
	else:
		by_source[source] = Vector2(flat, percent)
	changed.emit()


func clear_source(source: StringName) -> void:
	for by_source: Dictionary in _mods.values():
		by_source.erase(source)
	changed.emit()


func describe() -> String:
	return "lvl %d, hp %.0f, dmg %.1f, aspd %.2f, crit %.0f%%, speed %.1f, armor %.0f" % [
		level, value(MAX_HEALTH), value(DAMAGE), value(ATTACK_SPEED), value(CRIT_CHANCE), value(MOVE_SPEED), value(ARMOR)]
