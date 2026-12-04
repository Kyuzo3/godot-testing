class_name StickyBomb
extends Node3D
## A charge stuck to a target. It follows the target, and after its fuse blows up for its damage
## on every enemy in its radius (proc coefficient 0). Keeps the last spot if the target dies first.

## Seconds from sticking to blowing up.
@export_range(0.1, 10.0, 0.05) var fuse: float = 1.5
@export var blast_scene: PackedScene
@export var blast_color: Color = Color(1, 0.45, 0.2)

var inventory: Inventory
var item: ItemDef
var trigger: DamageInfo
var damage: float = 0.0
var radius: float = 4.0
var target: Actor
var _offset: Vector3
## A copy of another player's charge (Net.show_copy): it rides the same target and goes away at the
## fuse. It never explodes: the owner's charge deals the blast, and its Blast look is shown everywhere.
var is_copy: bool = false


## On other machines: the charge stuck on the actor at `target_path`, `offset` from its origin.
func setup_copy(target_path: NodePath, offset: Vector3) -> void:
	target = Net.find(target_path) as Actor
	_offset = offset
	Log.info("item", "showing a sticky charge on %s (copy: no blast of its own)" % (target.display_name if target != null else "a gone target"))
	get_tree().create_timer(fuse, false, true).timeout.connect(queue_free)


func stick(inv: Inventory, def: ItemDef, on: Actor, parent_hit: DamageInfo, amount: float, blast_radius: float) -> void:
	inventory = inv
	item = def
	target = on
	trigger = parent_hit
	damage = amount
	radius = blast_radius
	var hit_point := parent_hit.position if parent_hit.position != Vector3.ZERO else on.center()
	_offset = hit_point - on.global_position
	global_position = hit_point
	get_tree().create_timer(fuse, false, true).timeout.connect(_explode)
	Net.show_copy(scene_file_path, global_transform, &"setup_copy", [on.get_path(), _offset])


func _physics_process(_delta: float) -> void:
	if is_instance_valid(target) and target.alive:
		global_position = target.global_position + _offset


func _explode() -> void:
	if not is_instance_valid(inventory):
		queue_free()
		return
	var hit := Targeting.enemies_near(inventory.owner_actor, global_position, radius)
	Log.info("item", "%s blows up at (%.0f, %.0f, %.0f): %.1f damage to %d enemies" % [item.display_name, global_position.x, global_position.y, global_position.z, damage, hit.size()])
	Blast.spawn(blast_scene, get_parent(), global_position, radius, blast_color)
	for victim in hit:
		var info := inventory.item_hit(item, trigger, damage, 0.0)
		info.position = global_position
		Combat.deal(info, victim)
	queue_free()
