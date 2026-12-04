class_name ItemPickup
extends Area3D
## An item lying in the world. It pops out of a chest in an arc, glows in its rarity color,
## and goes into the hero's Inventory when the hero walks into its PickupShape.

@export var catalog: ItemCatalog

@export_group("Pop")
## Peak height of the arc above the higher end, in meters.
@export_range(0.0, 10.0, 0.1) var pop_height: float = 2.5
## Seconds the arc takes.
@export_range(0.05, 3.0, 0.05) var pop_time: float = 0.6
## Hover height above the ground once landed, in meters.
@export_range(0.0, 3.0, 0.05) var hover_height: float = 0.8

@export_group("Idle")
## Degrees per second it spins while waiting.
@export_range(0, 720) var spin_speed: float = 90.0
## Meters it bobs up and down.
@export_range(0.0, 1.0, 0.01) var bob_height: float = 0.15
## Bobs per second.
@export_range(0.0, 5.0, 0.05) var bob_rate: float = 0.6

var def: ItemDef
var landed: bool = false
var _rest: Vector3
var _age: float = 0.0
## Set by net_setup when the host spawned it: dropped in _ready.
var _spawn_data: Dictionary = {}
## A client asked the host for it and waits for the answer.
var _claimed: bool = false

@onready var model: Node3D = $Model
@onready var gem: MeshInstance3D = $Model/Gem
@onready var gem_bottom: MeshInstance3D = $Model/Gem/GemBottom
@onready var core: MeshInstance3D = $Model/Core
@onready var glow: OmniLight3D = $Glow


func _ready() -> void:
	collision_layer = Layers.PICKUP
	collision_mask = Layers.HERO
	monitoring = false
	body_entered.connect(_on_body_entered)
	if not _spawn_data.is_empty():
		var item := load(_spawn_data.item) as ItemDef
		if item == null:
			push_error("[pickup] no item at %s" % _spawn_data.item)
			return
		drop(item, _spawn_data.from, _spawn_data.to)


## Spawned by a chest through Net.spawn: {"item": ItemDef path, "from", "to"}.
func net_setup(data: Dictionary) -> void:
	_spawn_data = data


## Shows `item` and flies it from `from` to the ground near `to`.
func drop(item: ItemDef, from: Vector3, to: Vector3) -> void:
	def = item
	if _spawn_data.is_empty():
		name = "Pickup_%s" % item.id
	var color := catalog.color_of(item.rarity) if catalog != null else Color.WHITE
	var gem_mat := (gem.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	gem_mat.albedo_color = Color(color, 0.55)
	gem_mat.emission = color
	gem.material_override = gem_mat
	gem_bottom.material_override = gem_mat
	var core_mat := (core.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
	core_mat.albedo_color = item.icon_color
	core_mat.emission = item.icon_color
	core.material_override = core_mat
	glow.light_color = color
	_rest = _ground_below(to) + Vector3.UP * hover_height
	global_position = from
	var peak := maxf(from.y, _rest.y) + pop_height
	var tween := create_tween()
	tween.tween_method(_arc.bind(from, _rest, peak), 0.0, 1.0, pop_time)
	tween.tween_callback(_land)
	Log.info("pickup", "%s (%s) dropped, lands at (%.1f, %.1f, %.1f)" % [item.display_name, ItemDef.rarity_name(item.rarity), _rest.x, _rest.y, _rest.z])


func _arc(t: float, from: Vector3, to: Vector3, peak: float) -> void:
	var flat := from.lerp(to, t)
	# A parabola through from.y, peak and to.y.
	var a := from.y
	var c := to.y
	var b := 4.0 * peak - 3.0 * a - c
	flat.y = a + (b) * t + (2.0 * c + 2.0 * a - 4.0 * peak) * t * t
	global_position = flat


func _land() -> void:
	landed = true
	global_position = _rest
	monitoring = true
	Log.info("pickup", "%s landed, can be picked up" % def.display_name)
	# The hero may already stand on it: body_entered won't fire for a body already inside.
	await get_tree().physics_frame
	await get_tree().physics_frame
	for body in get_overlapping_bodies():
		_on_body_entered(body)


func _process(delta: float) -> void:
	_age += delta
	model.rotation_degrees.y += spin_speed * delta
	if landed:
		model.position.y = sin(_age * TAU * bob_rate) * bob_height


func _on_body_entered(body: Node3D) -> void:
	if def == null or is_queued_for_deletion():
		return
	if not body is Hero:
		return  # only heroes take items (not sentries or other actors with an inventory)
	var inventory := body.get_node_or_null(^"Inventory") as Inventory
	if inventory == null:
		Log.info("pickup", "%s touched by %s, which has no inventory" % [def.display_name, body.name])
		return
	if Net.online():
		if not body.is_multiplayer_authority():
			return  # another player's hero: their machine claims it
		if not multiplayer.is_server():
			if not _claimed:
				_claimed = true
				Log.info("pickup", "%s touched: asking the host for it" % def.display_name)
				_claim.rpc_id(1)
			return
	Log.info("pickup", "%s picked up by %s" % [def.display_name, (body as Actor).display_name if body is Actor else String(body.name)])
	inventory.add_item(def)
	def = null
	Net.despawn(self)


## Host: a client's hero touched it first. It is theirs unless someone was quicker.
@rpc("any_peer", "reliable")
func _claim() -> void:
	var sender := multiplayer.get_remote_sender_id()
	if def == null:
		Log.info("pickup", "claim from peer %d refused: already taken" % sender)
		return
	Log.info("pickup", "%s goes to peer %d" % [def.display_name, sender])
	_grant.rpc_id(sender, def.resource_path)
	def = null
	Net.despawn(self)


@rpc("authority", "reliable")
func _grant(item_path: String) -> void:
	var item := load(item_path) as ItemDef
	var hero := Run.hero
	var inventory := hero.get_node_or_null(^"Inventory") as Inventory if hero != null else null
	if item == null or inventory == null:
		push_warning("[pickup] granted %s but there is no hero inventory here" % item_path)
		return
	Log.info("pickup", "%s picked up by %s (granted by the host)" % [item.display_name, hero.display_name])
	inventory.add_item(item)


func _ground_below(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 3.0, point + Vector3.DOWN * 20.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if not hit.is_empty() else point
