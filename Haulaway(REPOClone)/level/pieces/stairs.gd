@tool
class_name Stairs
extends StaticBody3D
## A straight flight of stairs. The origin is the bottom step's front edge (centre) at floor height;
## the flight climbs toward local -Z. The player has no step-up, so what you walk on is BodyShape,
## a smooth ramp from the bottom edge to the top edge; the steps are drawn on top of it.

## Height climbed, in metres.
@export_range(0.5, 10.0, 0.05) var rise: float = 4.0:
	set(value):
		rise = value
		_apply()
## Horizontal length of the flight. Keep rise/run well under 1 (45°) so it stays walkable.
@export_range(0.5, 20.0, 0.05) var run: float = 8.0:
	set(value):
		run = value
		_apply()
## Width of the flight.
@export_range(0.5, 10.0, 0.05) var width: float = 2.0:
	set(value):
		width = value
		_apply()
## Number of drawn steps.
@export_range(1, 60) var steps: int = 16:
	set(value):
		steps = value
		_apply()
## Step material; empty keeps the default.
@export var material: Material:
	set(value):
		material = value
		_apply()

const RAMP_THICKNESS := 0.2
## How far the ramp reaches below the bottom edge, into the floor, so there is no lip.
const RAMP_SINK := 0.4

var _drawn: Array[MeshInstance3D] = []


func _ready() -> void:
	collision_layer = Layers.WORLD
	collision_mask = Layers.WORLD
	_apply()


func _apply() -> void:
	var body := get_node_or_null(^"BodyShape") as CollisionShape3D
	if body == null:
		return
	var slope := atan2(rise, run)
	var length := Vector2(run, rise).length() + RAMP_SINK
	var down_slope := Vector3(0.0, -sin(slope), cos(slope))
	var normal := Vector3(0.0, cos(slope), sin(slope))
	(body.shape as BoxShape3D).size = Vector3(width, RAMP_THICKNESS, length)
	var centre := Vector3(0.0, rise / 2.0, -run / 2.0) + down_slope * (RAMP_SINK / 2.0) - normal * (RAMP_THICKNESS / 2.0)
	body.transform = Transform3D(Basis(Vector3.RIGHT, slope), centre)
	_draw_steps()


## The steps are only a picture of the ramp: drawn as internal children, never saved.
func _draw_steps() -> void:
	for m in _drawn:
		m.queue_free()
	_drawn.clear()
	var h := rise / steps
	var d := run / steps
	for i in steps:
		var box := BoxMesh.new()
		# One tread per step, as thick as a step, so the space under the flight stays open.
		box.size = Vector3(width, h, d)
		var m := MeshInstance3D.new()
		m.mesh = box
		m.material_override = material
		m.position = Vector3(0.0, h * (i + 0.5), -d * (i + 0.5))
		add_child(m, false, Node.INTERNAL_MODE_FRONT)
		_drawn.append(m)
