class_name NetSync
extends Node
## Keeps an Actor's copies in step. Every Actor gets one (added by Actor itself).
## The machine with authority sends its state a few times a second; the others play it back a short
## moment behind, interpolating between snapshots, so remote heroes and monsters move smoothly.
## The actor adds its own extras through net_state() / net_apply(state) (aim, facing, flags).

## Snapshots sent per second.
@export_range(5, 60) var send_rate: float = 20.0
## How far behind remote copies are drawn, in seconds: room to interpolate between snapshots.
@export_range(0.0, 0.5, 0.01) var interpolation_delay: float = 0.1
## A remote copy farther than this from the snapshot snaps instead of gliding (teleports, respawns).
@export_range(1.0, 100.0, 0.5) var snap_distance: float = 8.0

var _send_timer: float = 0.0
## [receive time, position, velocity, extras, health, alive]
var _snapshots: Array = []


func _ready() -> void:
	# Added after the actor got its owner: take the same one.
	if get_parent() != null:
		set_multiplayer_authority(get_parent().get_multiplayer_authority())


func actor() -> Actor:
	return get_parent() as Actor


func _physics_process(delta: float) -> void:
	if not Net.online() or not Net.everyone_in:
		return
	var a := actor()
	if a == null:
		return
	if a.is_multiplayer_authority():
		if not a.alive:
			return  # its death went out with the kill; copies free themselves
		_send_timer -= delta
		if _send_timer <= 0.0:
			_send_timer = 1.0 / send_rate
			_state.rpc(a.global_position, a.velocity, a.net_state(), a.health, a.alive)
	else:
		_play_back(a)


@rpc("authority", "unreliable_ordered")
func _state(pos: Vector3, vel: Vector3, extras: Array, health: float, alive: bool) -> void:
	_snapshots.append([_now(), pos, vel, extras, health, alive])
	if _snapshots.size() > 20:
		_snapshots.pop_front()
	var a := actor()
	if a == null:
		return
	if not is_equal_approx(a.health, health):
		a.health = health
		a.health_changed.emit(a.health, a.max_health())


func _play_back(a: Actor) -> void:
	if _snapshots.is_empty():
		return
	var t := _now() - interpolation_delay
	# Find the two snapshots around t.
	var older: Array = _snapshots[0]
	var newer: Array = _snapshots[0]
	for snap: Array in _snapshots:
		if snap[0] <= t:
			older = snap
		else:
			newer = snap
			break
	var pos: Vector3
	var extras: Array
	if older == newer or newer[0] <= older[0]:
		# No newer snapshot yet: carry on with the last known velocity for a moment.
		var ahead := clampf(t - older[0], 0.0, 0.25)
		pos = older[1] + older[2] * ahead
		extras = older[3]
	else:
		var w := clampf((t - older[0]) / (newer[0] - older[0]), 0.0, 1.0)
		pos = (older[1] as Vector3).lerp(newer[1], w)
		extras = _blend(older[3], newer[3], w)
	if a.global_position.distance_to(pos) > snap_distance:
		Log.info("net", "%s snaps %.1f m to its snapshot" % [a.display_name, a.global_position.distance_to(pos)])
	a.global_position = pos
	a.velocity = newer[2]
	a.net_apply(extras)
	while _snapshots.size() > 2 and _snapshots[1][0] < t:
		_snapshots.pop_front()


## Floats blend; everything else takes the newer value.
static func _blend(a: Array, b: Array, w: float) -> Array:
	if a.size() != b.size():
		return b
	var out := []
	for i in a.size():
		if a[i] is float and b[i] is float:
			out.append(lerp_angle(a[i], b[i], w) if absf(a[i]) <= TAU and absf(b[i]) <= TAU else lerpf(a[i], b[i], w))
		else:
			out.append(b[i] if w >= 0.5 else a[i])
	return out


static func _now() -> float:
	return Time.get_ticks_usec() / 1_000_000.0
