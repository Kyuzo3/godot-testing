class_name BeamVisual
extends MeshInstance3D
## Draws the grab beam: a curved line from the hand to the held point, bending when the item lags.
## Child of the camera; the beam itself is GrabBeam.

@export var beam: GrabBeam
## Where the beam leaves the hand, in camera space.
@export var hand_offset: Vector3 = Vector3(0.25, -0.25, -0.4)
## Segments of the curve.
@export_range(2, 32) var segments: int = 12
## Colour when the item lifts, and when it is too heavy and only drags.
@export var lift_color: Color = Color(0.3, 0.9, 1.0)
@export var drag_color: Color = Color(1.0, 0.55, 0.15)

var _mesh := ImmediateMesh.new()
var _material := StandardMaterial3D.new()


func _ready() -> void:
	mesh = _mesh
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.vertex_color_use_as_albedo = true
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_override = _material
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(_delta: float) -> void:
	_mesh.clear_surfaces()
	global_transform = Transform3D.IDENTITY
	if beam == null or beam.held == null or not is_instance_valid(beam.held):
		return
	var cam := beam.get_parent() as Node3D
	var start := cam.to_global(hand_offset)
	var end := beam.held.held_point()
	var aim := beam.held.hold_target
	var color := lift_color if beam.held.lift_ratio(beam.tuning.lift_capacity) >= 1.0 else drag_color
	_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in segments + 1:
		var t := float(i) / segments
		# Quadratic curve through where the beam aims, so a lagging item bends the beam.
		var p := start.lerp(aim, t).lerp(aim.lerp(end, t), t)
		_mesh.surface_set_color(Color(color, 0.85))
		_mesh.surface_add_vertex(p)
	_mesh.surface_end()
