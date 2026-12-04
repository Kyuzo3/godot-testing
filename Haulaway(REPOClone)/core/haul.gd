extends Node
## Autoload `Haul`: the state of the level being played and the signals between its parts.
## Flow: start_level -> extraction points are activated one at a time, each with a share of the quota
## -> when every point is done the truck lets the player leave -> level_won.
## The player dying ends the level (solo play): level_lost.

enum State { NONE, PLAYING, ALL_EXTRACTED, WON, LOST }

signal level_started(rules: LevelRules)
signal valuable_registered(valuable: Valuable)
signal valuable_discovered(valuable: Valuable)
signal valuable_damaged(valuable: Valuable, lost: int, reason: String)
signal valuable_destroyed(valuable: Valuable, reason: String)
signal extraction_activated(point: Node, goal: int)
signal extraction_completed(point: Node, amount: int)
signal all_extracted
signal level_won
signal level_lost(reason: String)
signal money_changed(total: int)

var state: State = State.NONE
var rules: LevelRules
## Value hauled out so far this level.
var extracted: int = 0
var points: Array[Node] = []
var points_done: int = 0
var active_point: Node = null
var valuables: Array[Valuable] = []
var time_played: float = 0.0


func start_level(level_rules: LevelRules, extraction_points: Array[Node]) -> void:
	rules = level_rules if level_rules != null else LevelRules.new()
	if level_rules == null:
		push_warning("[haul] level has no LevelRules; using defaults")
	points = extraction_points
	points_done = 0
	extracted = 0
	active_point = null
	time_played = 0.0
	state = State.PLAYING
	valuables = valuables.filter(func(v: Valuable) -> bool: return is_instance_valid(v))
	if points.is_empty():
		push_error("[haul] level has no extraction points")
	Log.info("haul", "level started: quota %d over %d extraction points, %d valuables worth %d" % [rules.quota, points.size(), valuables.size(), value_left()])
	level_started.emit(rules)
	money_changed.emit(extracted)


func _process(delta: float) -> void:
	if state == State.PLAYING or state == State.ALL_EXTRACTED:
		time_played += delta


func register_valuable(v: Valuable) -> void:
	valuables.append(v)
	valuable_registered.emit(v)


func forget_valuable(v: Valuable) -> void:
	valuables.erase(v)


## Value of every valuable still in the level.
func value_left() -> int:
	var total := 0
	for v in valuables:
		if is_instance_valid(v):
			total += v.value()
	return total


func quota_left() -> int:
	return maxi(rules.quota - extracted, 0) if rules else 0


## Goal for the next point: what is left of the quota, split over the points still to do.
func next_goal() -> int:
	var left := points.size() - points_done
	if left <= 0:
		return 0
	return ceili(float(quota_left()) / left)


## An extraction point asks to start. Only one runs at a time.
func request_activation(point: Node) -> int:
	if state != State.PLAYING:
		Log.info("haul", "activation of %s refused: level is %s" % [point.name, State.keys()[state]])
		return -1
	if active_point != null and active_point != point:
		Log.info("haul", "activation of %s refused: %s is still active" % [point.name, active_point.name])
		return -1
	active_point = point
	var goal := next_goal()
	Log.info("haul", "%s activated with goal %d (%d of quota left, %d points left)" % [point.name, goal, quota_left(), points.size() - points_done])
	extraction_activated.emit(point, goal)
	return goal


func complete_extraction(point: Node, amount: int) -> void:
	extracted += amount
	points_done += 1
	active_point = null
	Log.info("haul", "%s extracted %d, total %d/%d, points %d/%d" % [point.name, amount, extracted, rules.quota, points_done, points.size()])
	extraction_completed.emit(point, amount)
	money_changed.emit(extracted)
	if points_done >= points.size():
		state = State.ALL_EXTRACTED
		Log.info("haul", "every extraction point done: back to the truck")
		all_extracted.emit()


## The truck asks whether the player may leave.
func leave_refusal() -> String:
	if state == State.ALL_EXTRACTED:
		return ""
	if state == State.PLAYING:
		return "%d of %d extraction points done" % [points_done, points.size()]
	return "level is %s" % State.keys()[state]


func win() -> void:
	if state != State.ALL_EXTRACTED:
		push_warning("[haul] win() while %s" % State.keys()[state])
		return
	state = State.WON
	Log.info("haul", "level won: extracted %d (quota %d) in %.0f s" % [extracted, rules.quota, time_played])
	level_won.emit()


func lose(reason: String) -> void:
	if state == State.WON or state == State.LOST:
		return
	state = State.LOST
	Log.info("haul", "level lost: %s" % reason)
	level_lost.emit(reason)
