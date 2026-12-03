class_name Ability
extends Node
## One skill slot of an actor: charges, cooldown, press / hold / release, and the decision log.
## A skill script extends this and fills in _activate(); a skill that lasts (an aim mode, a dash)
## also overrides is_busy() and ends itself.
##
## The owner calls press() and release() from input. Use try_activate() from AI.

signal activated
signal stock_changed(stock: int, max_stock: int)

@export var def: AbilityDef

## The actor using this skill. Set by the owner before the first press.
var user: Actor
var stock: int = 0
## Seconds until the next charge comes back.
var recharge_left: float = 0.0
var held: bool = false


func _ready() -> void:
	if def == null:
		push_error("[skill] %s has no AbilityDef" % get_path())
		return
	stock = def.stocks


func max_stock() -> int:
	return def.stocks


## Seconds for one charge with the user's current stats.
func cooldown_seconds() -> float:
	var seconds := def.cooldown
	if def.cooldown_scales_with_attack_speed:
		seconds /= maxf(user.stats.value(Stats.ATTACK_SPEED), 0.01)
	else:
		seconds *= user.stats.value(Stats.COOLDOWN_SCALE)
	return seconds


func press() -> void:
	held = true
	try_activate("pressed")


func release() -> void:
	held = false
	_on_release()


## Uses the skill if it can, and logs why or why not. Returns true when it fired.
func try_activate(trigger: String) -> bool:
	var refusal := _refusal()
	if not refusal.is_empty():
		# A held button retries every frame: log only real presses, not every held retry.
		if trigger != "held":
			Log.info("skill", "%s refused (%s): %s" % [def.display_name, trigger, refusal])
		return false
	if stock == def.stocks:
		recharge_left = cooldown_seconds()
	stock -= 1
	stock_changed.emit(stock, def.stocks)
	Log.info("skill", "%s used (%s), %d/%d charges left" % [def.display_name, trigger, stock, def.stocks])
	if user.has_method(&"on_skill_used"):
		user.on_skill_used(self)
	_activate()
	activated.emit()
	return true


## Empty when the skill can fire, otherwise the reason it can't.
func _refusal() -> String:
	if user == null or not user.alive:
		return "no living user"
	if stock <= 0:
		return "on cooldown (%.1f s)" % recharge_left
	if is_busy():
		return "already running"
	if not def.usable_while_sprinting and user.has_method(&"is_sprinting") and user.is_sprinting():
		return "not usable while sprinting"
	var extra := _extra_refusal()
	return extra


func _physics_process(delta: float) -> void:
	if def == null or user == null:
		return
	if stock < def.stocks:
		recharge_left -= delta
		if recharge_left <= 0.0:
			stock += 1
			stock_changed.emit(stock, def.stocks)
			recharge_left = cooldown_seconds() if stock < def.stocks else 0.0
	if held and def.fire_while_held and stock > 0 and not is_busy():
		try_activate("held")
	_tick(delta)


## Override: what the skill does when used.
func _activate() -> void:
	pass


## Override: true while the skill is still running (aiming, dashing). Blocks reuse.
func is_busy() -> bool:
	return false


## Override: a skill-specific reason it can't fire now (for example "no target"), or "".
func _extra_refusal() -> String:
	return ""


## Override: called when the button is released.
func _on_release() -> void:
	pass


## Override: per-frame work while the skill exists.
func _tick(_delta: float) -> void:
	pass


## Damage for one hit of this skill from its user.
func make_damage(coefficient_scale: float = 1.0) -> DamageInfo:
	return DamageInfo.from_attacker(user, def.damage_coefficient * coefficient_scale, def.id, def.proc_coefficient)
