class_name EngiMines
extends EngineerAbility
## Tripwire Mines (secondary). Throws a mine along the crosshair in a short arc; it sticks where it
## lands, arms in two stages and goes off when an enemy comes near (mine.gd). Only max_active mines
## stay out: one more removes the oldest. Numbers are in EngiMineDef (mines.tres).

## Mines out now, oldest first.
var mines: Array[Node] = []


func _extra_refusal() -> String:
	if (def as EngiMineDef).mine_scene == null:
		push_error("[skill] %s has no mine scene" % def.display_name)
		return "no mine scene set"
	return ""


func _activate() -> void:
	var m := def as EngiMineDef
	var hero := user as Hero
	var from := hero.muzzle_position() if hero != null else user.center()
	var aim := hero.crosshair_point() if hero != null else from - user.global_basis.z * 10.0
	var direction := (aim - from).normalized()
	var xform := Transform3D(Basis.IDENTITY, from)
	var throw := direction * m.throw_speed + Vector3.UP * m.throw_lift
	var mine := _spawn_object(m.mine_scene, xform) as EngiMine
	if mine == null:
		return
	mine.setup(user, m, throw)
	# The copy takes the same name, so this mine can tell it when to pop or go.
	_show_copies(m.mine_scene, xform, &"setup_copy", [String(mine.name), user.get_path(), m.resource_path, throw])
	_prune(mines)
	mines.append(mine)
	Log.info("skill", "%s thrown, %d/%d mines out" % [def.display_name, mines.size(), m.max_active])
	_trim(mines, m.max_active, "mine")


## Removes every mine this skill placed (stage end, tests).
func clear_all(reason: String) -> void:
	for mine in mines:
		if is_instance_valid(mine):
			mine.call(&"retire", reason)
	mines.clear()
