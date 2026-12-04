class_name HealOrb
extends Area3D
## A healing orb dropped by a kill. It drifts to the hero when near and heals on touch.
## Online the orb belongs to the player whose item dropped it: only that player's machine has the real
## orb, and it heals only that player's hero. The other machines see a copy that drifts to the same
## hero and vanishes when it touches it, healing nobody.

## Meters within which the orb flies to the hero.
@export_range(0.0, 50.0, 0.5) var pull_radius: float = 8.0
## Meters per second it flies at.
@export_range(1.0, 60.0, 0.5) var pull_speed: float = 14.0
## Seconds before it fades away untouched.
@export_range(1.0, 60.0, 0.5) var lifetime: float = 12.0

var heal_amount: float = 0.0
var source_name: String = ""
## A copy of another player's orb (Net.show_copy): never heals.
var is_copy: bool = false
## The copy's owner hero (the real orb uses Run.hero, this machine's own hero).
var _copy_owner: Actor
var _age: float = 0.0


func _ready() -> void:
	collision_layer = Layers.PICKUP
	collision_mask = Layers.HERO
	body_entered.connect(_on_body_entered)


## On other machines: the orb dropped by the items of the hero at `owner_path`.
func setup_copy(owner_path: NodePath, from_item: String) -> void:
	_copy_owner = Net.find(owner_path) as Actor
	source_name = from_item
	Log.info("item", "showing %s's %s orb (copy: heals nobody here)" % [_copy_owner.display_name if _copy_owner != null else "a gone hero", source_name])


## The hero this orb flies to and is taken by.
func _taker() -> Actor:
	return _copy_owner if is_copy else Run.hero


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		Log.info("item", "%s orb faded untouched%s" % [source_name, " (copy)" if is_copy else ""])
		queue_free()
		return
	var hero := _taker()
	if is_instance_valid(hero) and hero.alive:
		var to := hero.center() - global_position
		if to.length() <= pull_radius:
			global_position += to.normalized() * minf(pull_speed * delta, to.length())


func _on_body_entered(body: Node3D) -> void:
	var actor := body as Actor
	if actor == null or actor != _taker() or is_queued_for_deletion():
		return
	if is_copy:
		Log.info("item", "%s took their %s orb (copy gone, healed on their machine)" % [actor.display_name, source_name])
	else:
		actor.heal(heal_amount, "%s orb" % source_name)
	queue_free()
