class_name Interactable
extends Area3D
## Something the hero uses with the interact key: a chest, the teleporter, a shrine.
## The hero's InteractReach area finds these on the interact layer and uses the nearest one it faces.
## Give the scene an InteractShape covering where the hero may stand to use it.
## Override the three functions below.
## Online the world is the host's: a player pays from their own gold, then the host runs _use() for them.
## Every machine places the same interactables with the same names (see Net.layout_rng).

## Text shown on the HUD while the hero can use it ("Open chest").
@export var prompt: String = "Use"


func _ready() -> void:
	collision_layer = Layers.INTERACT
	collision_mask = 0
	monitoring = false
	add_to_group(&"interactables")


## Price in gold right now, 0 for free.
func cost() -> int:
	return 0


## Empty when `hero` may use it, otherwise the reason it can't.
func refusal(_hero: Actor) -> String:
	return ""


## Override: what happens when used. Gold is already paid.
func _use(_hero: Actor) -> void:
	pass


## Called by the hero. Checks, pays and uses, and logs the decision.
func interact(hero: Actor) -> bool:
	var reason := refusal(hero)
	var price := cost()
	if reason.is_empty() and price > 0 and not Run.spend_gold(price, prompt):
		reason = "not enough gold (%d/%d)" % [Run.gold, price]
	if not reason.is_empty():
		Log.info("interact", "%s refused: %s" % [name, reason])
		return false
	Log.info("interact", "%s used by %s (paid %d)" % [name, hero.display_name, price])
	if Net.online() and not multiplayer.is_server():
		_request_use.rpc_id(1, hero.get_path(), price)
	else:
		_use(hero)
	return true


## Host: a player used this on their machine and paid `price` there.
@rpc("any_peer", "reliable")
func _request_use(hero_path: NodePath, price: int) -> void:
	if not multiplayer.is_server():
		return
	var hero := Net.find(hero_path) as Actor
	var sender := multiplayer.get_remote_sender_id()
	var reason := refusal(hero) if hero != null else "the hero is gone"
	if not reason.is_empty():
		Log.info("interact", "%s refused on the host for peer %d: %s (refunding %d)" % [name, sender, reason, price])
		_refund.rpc_id(sender, price)
		return
	Log.info("interact", "%s used by %s for peer %d" % [name, hero.display_name, sender])
	_use(hero)


@rpc("authority", "reliable")
func _refund(price: int) -> void:
	Run.add_gold(price, "refund: %s was already used" % name)
