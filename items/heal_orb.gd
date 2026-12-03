class_name HealOrb
extends Area3D
## A healing orb dropped by a kill. It drifts to the hero when near and heals on touch.

## Meters within which the orb flies to the hero.
@export_range(0.0, 50.0, 0.5) var pull_radius: float = 8.0
## Meters per second it flies at.
@export_range(1.0, 60.0, 0.5) var pull_speed: float = 14.0
## Seconds before it fades away untouched.
@export_range(1.0, 60.0, 0.5) var lifetime: float = 12.0

var heal_amount: float = 0.0
var source_name: String = ""
var _age: float = 0.0


func _ready() -> void:
	collision_layer = Layers.PICKUP
	collision_mask = Layers.HERO
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= lifetime:
		Log.info("item", "%s orb faded untouched" % source_name)
		queue_free()
		return
	var hero := Run.hero
	if is_instance_valid(hero) and hero.alive:
		var to := hero.center() - global_position
		if to.length() <= pull_radius:
			global_position += to.normalized() * minf(pull_speed * delta, to.length())


func _on_body_entered(body: Node3D) -> void:
	var actor := body as Actor
	if actor == null or actor != Run.hero or is_queued_for_deletion():
		return
	actor.heal(heal_amount, "%s orb" % source_name)
	queue_free()
