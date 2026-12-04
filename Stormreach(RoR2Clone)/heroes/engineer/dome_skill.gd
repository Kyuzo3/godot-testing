class_name EngiDomeSkill
extends EngineerAbility
## Ward Dome (utility). Places a dome on the ground under the crosshair (within place_range) that
## stops enemy shots and hits coming in from outside for its duration (dome.gd). Only max_active
## domes stay out. Numbers are in EngiDomeDef (dome.tres).

## Domes out now, oldest first.
var domes: Array[Node] = []


func _extra_refusal() -> String:
	if (def as EngiDomeDef).dome_scene == null:
		push_error("[skill] %s has no dome scene" % def.display_name)
		return "no dome scene set"
	return ""


func _activate() -> void:
	var d := def as EngiDomeDef
	var ground := _ground_target(d.place_range)
	var point: Vector3 = ground.point
	# Every machine gets the dome; it sets itself up from this data (EngiDome.net_setup).
	var data := { "owner": user.get_path(), "def": d.resource_path }
	var dome := _spawn_object(d.dome_scene, _upright_at(point), Reach.SHARED, data) as EngiDome
	if dome == null:
		return
	Log.info("skill", "%s placed %s, %.1f m from %s" % [def.display_name, ground.why, user.global_position.distance_to(point), user.display_name])
	_prune(domes)
	domes.append(dome)
	_trim(domes, d.max_active, "dome")


## Removes every dome this skill placed (tests).
func clear_all(reason: String) -> void:
	for dome in domes:
		if is_instance_valid(dome):
			dome.call(&"retire", reason)
	domes.clear()
