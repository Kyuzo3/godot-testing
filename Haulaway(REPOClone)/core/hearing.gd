extends Node
## Autoload `Hearing`: every sound that monsters can hear goes through make().
## Monsters listen to `made` and decide for themselves whether they are inside `radius`.

signal made(position: Vector3, radius: float, source: Node, reason: String)


## `quiet_log` skips the log line for sounds that repeat a lot (footsteps).
func make(position: Vector3, radius: float, source: Node, reason: String, quiet_log: bool = false) -> void:
	if radius <= 0.0:
		return
	if not quiet_log:
		Log.info("noise", "%s at (%.1f, %.1f, %.1f), heard within %.1f m" % [reason, position.x, position.y, position.z, radius])
	made.emit(position, radius, source, reason)
