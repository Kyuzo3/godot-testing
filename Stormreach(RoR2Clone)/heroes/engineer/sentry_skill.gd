class_name EngiSentrySkill
extends EngineerAbility
## Bolt Sentry (special). Places a sentry on the ground under the crosshair (within place_range).
## The sentry (sentry.gd) copies the builder's items at that moment and shoots the nearest enemy.
## Only max_active sentries stay out: a third removes the oldest. Numbers are in EngiSentryDef
## (sentry.tres); the sentry's health and damage are in sentry_stats.tres.

## Sentries out now, oldest first.
var sentries: Array[Node] = []


func _extra_refusal() -> String:
	if (def as EngiSentryDef).sentry_scene == null:
		push_error("[skill] %s has no sentry scene" % def.display_name)
		return "no sentry scene set"
	return ""


func _activate() -> void:
	var s := def as EngiSentryDef
	var ground := _ground_target(s.place_range)
	var point: Vector3 = ground.point
	# Every machine gets the sentry, owned by this player; it sets itself up from this data (EngiSentry.net_setup).
	var data := { "builder": user.get_path(), "def": s.resource_path }
	var sentry := _spawn_object(s.sentry_scene, _upright_at(point), Reach.SHARED, data) as EngiSentry
	if sentry == null:
		return
	Log.info("skill", "%s placed %s, %.1f m from %s" % [def.display_name, ground.why, user.global_position.distance_to(point), user.display_name])
	_prune(sentries)
	sentries.append(sentry)
	_trim(sentries, s.max_active, "sentry")


## Living sentries this skill placed, oldest first.
func active() -> Array[Node]:
	_prune(sentries)
	return sentries


## Removes every sentry this skill placed (tests).
func clear_all(reason: String) -> void:
	for sentry in sentries:
		if is_instance_valid(sentry):
			sentry.call(&"retire", reason)
	sentries.clear()
