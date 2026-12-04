class_name ColossusFist
extends Node3D
## The colossus's fist on the ground: a warning ring that follows the hero, then locks, then a stone
## fist bursts up inside it. Visual only: the hit is the Colossus calling Monster.blast() with the fist
## attack's blast_radius, which the ring is scaled to. Meshes are authored at radius 1.

## Seconds the fist takes to burst up.
@export_range(0.02, 2.0, 0.01) var rise_time: float = 0.12
## Seconds the fist stays up before it sinks away.
@export_range(0.0, 5.0, 0.05) var linger_time: float = 0.8

@onready var ring: MeshInstance3D = $Ring
@onready var locked_ring: MeshInstance3D = $LockedRing
@onready var spike: Node3D = $Spike

## A copy of the host's fist (Net.show_copy): it follows the same hero until the host locks it, and the
## host's Colossus tells it when to lock and strike. Visual only, like the original.
var is_copy: bool = false
var _follow: Actor
var _caster: Colossus
var _locked: bool = false


## On other machines: the fist of the colossus at `colossus_path`, tracking the hero at `target_path`.
func setup_copy(colossus_path: NodePath, target_path: NodePath, point: Vector3, radius: float) -> void:
	_caster = Net.find(colossus_path) as Colossus
	_follow = Net.find(target_path) as Actor
	setup(point, radius)
	if _caster == null:
		Log.info("monster", "fist copy dropped: no colossus at %s here" % colossus_path)
		queue_free()
		return
	_caster.adopt_fist_copy(self)
	Log.info("monster", "showing %s's fist ring on %s" % [_caster.display_name, _follow.display_name if _follow != null else "nobody"])


func _physics_process(_delta: float) -> void:
	if not is_copy:
		return
	if not is_instance_valid(_caster) or not _caster.alive:
		queue_free()
		return
	if not _locked and is_instance_valid(_follow):
		follow(_follow.global_position)


func setup(point: Vector3, radius: float) -> void:
	ring.scale = Vector3(radius, 1.0, radius)
	locked_ring.scale = Vector3(radius, 1.0, radius)
	locked_ring.visible = false
	spike.visible = false
	follow(point)


## Moves the ring to the ground under `point`.
func follow(point: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 2.0, point + Vector3.DOWN * 30.0, Layers.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	global_position = (hit.position as Vector3) + Vector3.UP * 0.05 if not hit.is_empty() else point


## The ring stops following and turns solid: the fist is coming.
func lock() -> void:
	_locked = true
	locked_ring.visible = true


## A copy locks where the host locked, so the fist rises where the host's blast lands.
func lock_at(point: Vector3) -> void:
	global_position = point
	lock()


func strike() -> void:
	ring.visible = false
	locked_ring.visible = false
	spike.visible = true
	var low := spike.position + Vector3.DOWN * 4.0
	var high := spike.position
	spike.position = low
	var tween := create_tween()
	tween.tween_property(spike, "position", high, rise_time).set_ease(Tween.EASE_OUT)
	tween.tween_interval(linger_time)
	tween.tween_property(spike, "position", low, 0.4)
	tween.tween_callback(queue_free)
