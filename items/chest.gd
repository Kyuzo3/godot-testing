class_name Chest
extends Interactable
## A chest the hero pays to open. Its price is Run.scaled_cost(def.base_cost); it rolls a rarity by
## the def's odds (design/REFERENCE.md §7a), picks an item of that rarity from the catalog,
## and pops a pickup out in front of itself.

@export var def: ChestDef
@export var catalog: ItemCatalog
@export var pickup_scene: PackedScene

@export_group("Opening")
## Degrees the lid swings back when opened.
@export_range(0, 180) var lid_open_degrees: float = 110.0
## Seconds the lid takes to open.
@export_range(0.05, 3.0, 0.05) var lid_open_time: float = 0.35
## Meters in front of the chest where the item lands.
@export_range(0.5, 10.0, 0.1) var drop_distance: float = 2.5

var opened: bool = false
var rng := RandomNumberGenerator.new()

@onready var lid: Node3D = $Model/Lid


func _ready() -> void:
	super._ready()
	if def == null or catalog == null or pickup_scene == null:
		push_error("[chest] %s is missing its def, catalog or pickup scene" % get_path())
		return
	prompt = "Open %s" % def.display_name
	rng.randomize()


func cost() -> int:
	return 0 if opened or def == null else Run.scaled_cost(def.base_cost)


func refusal(_hero: Actor) -> String:
	return "already open" if opened else ""


func _use(_hero: Actor) -> void:
	opened = true
	# Off the interact layer, so the hero's focus moves on.
	set_deferred(&"collision_layer", 0)
	set_deferred(&"monitorable", false)
	var rarity := def.roll_rarity(rng)
	var item := catalog.pick(rarity, rng)
	Log.info("chest", "%s opened: rolled %s (%s), drops %s" % [name, ItemDef.rarity_name(rarity), def.odds_text(),
		item.display_name if item != null else "nothing"])
	create_tween().tween_property(lid, ^"rotation_degrees:x", lid_open_degrees, lid_open_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if item == null:
		return
	var pickup := pickup_scene.instantiate() as ItemPickup
	get_parent().add_child(pickup)
	var from := global_position + Vector3.UP * 1.0
	var to := global_position - global_basis.z * drop_distance
	pickup.drop(item, from, to)
