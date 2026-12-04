class_name DamageInfo
extends RefCounted
## One hit. Built by the attacker, applied with Combat.deal(info, victim).

var attacker: Actor
## Final damage before the victim's armor.
var amount: float = 0.0
## What dealt it, for logs and for items that care (for example &"strafe").
var source: StringName = &""
## How strongly on-hit item effects trigger from this hit (1 = full, 0 = never).
var proc_coefficient: float = 1.0
var crit: bool = false
var position: Vector3 = Vector3.ZERO
## Knockback in meters per second, added to the victim's velocity.
var force: Vector3 = Vector3.ZERO
## Set by a Combat.before_hit listener to stop the hit (a block).
var canceled: bool = false
var cancel_reason: String = ""


## Damage from `attacker` at `coefficient` times its damage stat (1.5 for a 150% skill). Rolls crit.
static func from_attacker(by: Actor, coefficient: float, source_name: StringName, proc: float = 1.0) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = by
	info.source = source_name
	info.proc_coefficient = proc
	info.amount = by.stats.value(Stats.DAMAGE) * coefficient
	if randf() * 100.0 < by.stats.value(Stats.CRIT_CHANCE):
		info.crit = true
		info.amount *= by.stats.value(Stats.CRIT_MULTIPLIER)
	return info


## Fixed damage with no attacker stats (traps, falls, tests).
static func fixed(amount_value: float, source_name: StringName, by: Actor = null) -> DamageInfo:
	var info := DamageInfo.new()
	info.attacker = by
	info.amount = amount_value
	info.source = source_name
	info.proc_coefficient = 0.0
	return info
