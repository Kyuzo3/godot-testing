class_name Actor
extends CharacterBody3D
## Anything that has health and a team: the hero, monsters, the test dummy.
## Its BodyShape is also what attacks hit. Damage goes through Combat.deal, never straight to health.
## Regen is ticked by the Combat autoload, so subclasses don't need to call super in their process functions.

signal health_changed(current: float, maximum: float)
signal died(info: DamageInfo)

enum Team { HERO, MONSTER }

@export var team: Team = Team.MONSTER
## Name shown in logs and on the HUD.
@export var display_name: String = "Actor"
@export var base_stats: BaseStats
## Height above the feet that attacks aim at, in meters.
@export_range(0.0, 10.0, 0.05) var aim_height: float = 1.0
## Bosses show on the boss health bar and count for the teleporter event.
@export var is_boss: bool = false

@export_group("Rewards")
## Gold the hero gets for the kill. The director sets this for spawned monsters.
@export var gold_reward: int = 0
## Experience the hero gets for the kill. The director sets this for spawned monsters.
@export var xp_reward: int = 0

var stats: Stats
var health: float = 0.0
var alive: bool = true
var last_hit: DamageInfo
var _last_max_health: float = 0.0


func _enter_tree() -> void:
	if stats == null:
		stats = Stats.new(base_stats)
		health = stats.value(Stats.MAX_HEALTH)
		_last_max_health = health
		stats.changed.connect(_on_stats_changed)
	add_to_group(&"actors")
	if get_node_or_null(^"NetSync") == null:
		var sync := NetSync.new()
		sync.name = "NetSync"
		# At once, not deferred: a snapshot can arrive in the same network poll as the spawn.
		add_child(sync)


func max_health() -> float:
	return stats.value(Stats.MAX_HEALTH)


## Point attacks aim at and projectiles home in on.
func center() -> Vector3:
	return global_position + Vector3.UP * aim_height


func is_enemy_of(other: Actor) -> bool:
	return other != null and other.team != team


## Restores health. Returns the amount actually healed.
func heal(amount: float, reason: String) -> float:
	if not alive or amount <= 0.0:
		return 0.0
	var before := health
	health = minf(health + amount, max_health())
	if health > before:
		health_changed.emit(health, max_health())
	if reason != "regen":
		Log.info("health", "%s healed %.1f (%s), %.0f/%.0f" % [display_name, health - before, reason, health, max_health()])
	return health - before


## Damage this hit would do after armor, without applying it (what an attacker shows for a hit it sent away).
func predict_damage(info: DamageInfo) -> float:
	return info.amount * _armor_factor()


func _armor_factor() -> float:
	var armor := stats.value(Stats.ARMOR)
	return 100.0 / (100.0 + armor) if armor >= 0.0 else 2.0 - 100.0 / (100.0 - armor)


## Extras sent to remote copies a few times a second (aim, facing). Floats are angles in radians.
func net_state() -> Array:
	return [rotation.y]


## Applies net_state() on a remote copy.
func net_apply(state: Array) -> void:
	if state.size() >= 1:
		rotation.y = state[0]


## A remote copy hears that this actor died on the machine that owns it.
func remote_died(info: DamageInfo) -> void:
	if not alive:
		return
	health = 0.0
	alive = false
	last_hit = info
	health_changed.emit(health, max_health())
	_on_death(info)
	died.emit(info)


## Called only by Combat.deal. Returns the damage taken after armor.
func apply_damage(info: DamageInfo) -> float:
	if not alive:
		return 0.0
	var taken := info.amount * _armor_factor()
	health = maxf(health - taken, 0.0)
	last_hit = info
	if info.force != Vector3.ZERO:
		velocity += info.force
	health_changed.emit(health, max_health())
	if health <= 0.0:
		alive = false
		_on_death(info)
		died.emit(info)
	return taken


## Override for death behaviour (animation, drop). The default removes the actor.
func _on_death(_info: DamageInfo) -> void:
	queue_free()


## Called by Combat every physics frame while alive.
func tick_regen(delta: float) -> void:
	if health < max_health():
		heal(stats.value(Stats.REGEN) * delta, "regen")


func _on_stats_changed() -> void:
	# When max health grows (level up, an item), current health grows by the same amount.
	var maximum := max_health()
	if maximum > _last_max_health:
		health += maximum - _last_max_health
	_last_max_health = maximum
	health = minf(health, maximum)
	health_changed.emit(health, maximum)
