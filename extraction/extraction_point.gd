class_name ExtractionPoint
extends Node3D
## A place where loot is hauled out. Press its button to activate it: Haul gives it a goal (a share
## of the quota). Valuables inside the Zone count toward the goal; when they reach it and stay for
## LevelRules.extract_delay seconds, the zone takes them and the point is done.
## Group "extraction_point". The level places these by hand.

enum State { IDLE, ACTIVE, COUNTDOWN, DONE }

signal state_changed(state: State)
signal value_inside_changed(value: int, goal: int)

## Colours of the light for each state.
@export var state_colors: Array[Color] = [Color(0.6, 0.6, 0.6), Color(1.0, 0.75, 0.2), Color(0.3, 1.0, 0.4), Color(0.25, 0.5, 1.0)]

@onready var zone: Area3D = $Zone
@onready var light: OmniLight3D = $Light

var state: State = State.IDLE
var goal: int = 0
var value_inside: int = 0
var _countdown: float = 0.0


func _ready() -> void:
	add_to_group(&"extraction_point")
	zone.collision_layer = Layers.TRIGGER
	zone.collision_mask = Layers.ITEM
	_set_state(State.IDLE)


func interact(_by: Node) -> void:
	match state:
		State.IDLE:
			var g := Haul.request_activation(self)
			if g < 0:
				return
			goal = g
			_set_state(State.ACTIVE)
		State.DONE:
			Log.info("extraction", "%s: already done" % name)
		_:
			Log.info("extraction", "%s: already active (%d/%d)" % [name, value_inside, goal])


func interact_prompt() -> String:
	match state:
		State.IDLE:
			return "Activate extraction"
		State.DONE:
			return "Extraction done"
	return "%d / %d" % [value_inside, goal]


func valuables_inside() -> Array[Valuable]:
	var list: Array[Valuable] = []
	for body in zone.get_overlapping_bodies():
		if body is Valuable and not (body as Valuable).broken:
			list.append(body)
	return list


func _physics_process(delta: float) -> void:
	if state != State.ACTIVE and state != State.COUNTDOWN:
		return
	var total := 0
	for v in valuables_inside():
		total += v.value()
	if total != value_inside:
		value_inside = total
		value_inside_changed.emit(value_inside, goal)
	if state == State.ACTIVE and value_inside >= goal:
		_countdown = Haul.rules.extract_delay
		Log.info("extraction", "%s goal met (%d/%d): extracting in %.1f s" % [name, value_inside, goal, _countdown])
		_set_state(State.COUNTDOWN)
	elif state == State.COUNTDOWN:
		if value_inside < goal:
			Log.info("extraction", "%s countdown stopped: value fell to %d/%d" % [name, value_inside, goal])
			_set_state(State.ACTIVE)
			return
		_countdown -= delta
		if _countdown <= 0.0:
			_extract()


func countdown_left() -> float:
	return _countdown if state == State.COUNTDOWN else 0.0


func _extract() -> void:
	var items := valuables_inside()
	var total := 0
	for v in items:
		total += v.value()
		v.extract()
	Log.info("extraction", "%s took %d items worth %d" % [name, items.size(), total])
	value_inside = 0
	_set_state(State.DONE)
	Haul.complete_extraction(self, total)


func _set_state(s: State) -> void:
	state = s
	light.light_color = state_colors[s]
	state_changed.emit(s)
