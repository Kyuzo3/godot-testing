class_name Blackout
extends Node
## The final extraction (REFERENCE §4.4): when Haul.all_extracted fires, the lights go out.
## Every Lamp in group "level_lights" turns off except emergency ones (exit signs); the truck's own
## lamp is not a Lamp and stays lit. The ambient light drops too.

## The level's WorldEnvironment, whose ambient light dims.
@export var environment: WorldEnvironment
## Ambient light energy after the blackout, as a share of what it was.
@export_range(0.0, 1.0, 0.05) var ambient_share: float = 0.4


func _ready() -> void:
	Haul.all_extracted.connect(_on_all_extracted)
	# The Environment is shared by every load of the level scene; dim a copy, so a retry starts lit.
	if environment != null and environment.environment != null:
		environment.environment = environment.environment.duplicate()


func _on_all_extracted() -> void:
	var off := 0
	var kept := 0
	for node in get_tree().get_nodes_in_group(&"level_lights"):
		var lamp := node as Lamp
		if lamp == null:
			continue
		if lamp.black_out():
			off += 1
		else:
			kept += 1
	if environment != null and environment.environment != null:
		environment.environment.ambient_light_energy *= ambient_share
	else:
		push_warning("[blackout] no WorldEnvironment set; ambient light stays")
	Log.info("level", "final extraction: lights out (%d off, %d emergency lights stay)" % [off, kept])
