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
	locked_ring.visible = true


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
