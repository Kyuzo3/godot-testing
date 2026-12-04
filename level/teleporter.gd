class_name Teleporter
extends Interactable
## The stage's exit. Stage picks one teleporter spot and puts this there.
##   Idle      "Charge teleporter": turns unspent gold into experience, starts the event.
##   Charging  fills over charge_seconds while the hero is inside the ChargeZone; pauses outside.
##   Charged   emits Run.teleporter_charged; usable once the bosses are dead.
##   Cleared   "Leave" was used: emits Run.stage_cleared.
## Bosses come from the director through Run.boss_spawned and Run.bosses_defeated. If no boss is
## reported within boss_grace_seconds of the start, the bosses count as defeated.
## Charge time, radius and the gold rate are in teleporter_tuning.tres.
## Online the host runs it: any living hero in the zone charges it, and each state, the charge and the
## objective are sent to the other machines. Each player turns their own unspent gold into experience.

signal state_changed(state: State)

enum State { IDLE, CHARGING, CHARGED, CLEARED }

const PROMPTS := {
	State.IDLE: "Charge teleporter",
	State.CHARGING: "Charging teleporter",
	State.CHARGED: "Defeat the boss",
	State.CLEARED: "Cleared",
}

@export var tuning: TeleporterTuning

@export_group("Look")
## Core glow colour while idle.
@export var idle_color: Color = Color(0.45, 0.85, 1.0)
## Core glow colour while charging.
@export var charging_color: Color = Color(1.0, 0.42, 0.18)
## Core glow colour once charged.
@export var charged_color: Color = Color(1.0, 0.9, 0.55)
## Pulses per second of the core while charging.
@export_range(0.1, 5.0, 0.1) var pulse_rate: float = 1.2

var state: State = State.IDLE
## Charge from 0 to 1.
var charge: float = 0.0
## Bosses reported for this event that the director has not yet declared defeated.
var bosses: Array[Actor] = []
var bosses_defeated: bool = false

var _boss_reported: bool = false
var _grace_left: float = 0.0
var _hero_inside: bool = false
var _next_milestone: int = 0
var _pulse_time: float = 0.0
var _charge_send_left: float = 0.0

@onready var charge_zone: Area3D = $ChargeZone
@onready var charge_zone_shape: CollisionShape3D = $ChargeZone/ChargeZoneShape
@onready var radius_mesh: MeshInstance3D = $RadiusMesh
@onready var core: MeshInstance3D = $Core
@onready var core_light: OmniLight3D = $CoreLight


func _ready() -> void:
	super._ready()
	if tuning == null:
		push_error("[teleporter] %s has no tuning resource" % name)
		tuning = TeleporterTuning.new()
	_apply_radius()
	radius_mesh.visible = false
	Run.boss_spawned.connect(_on_boss_spawned)
	Run.bosses_defeated.connect(_on_bosses_defeated)
	_set_state(State.IDLE, "placed")


func _apply_radius() -> void:
	var sphere := charge_zone_shape.shape as SphereShape3D
	if sphere == null:
		push_error("[teleporter] ChargeZoneShape is not a sphere")
	else:
		sphere.radius = tuning.radius
	var mesh := radius_mesh.mesh as SphereMesh
	if mesh != null:
		mesh.radius = tuning.radius
		mesh.height = tuning.radius * 2.0


func refusal(_hero: Actor) -> String:
	match state:
		State.CHARGING:
			var reason := "still charging (%d%%)" % _percent()
			if not bosses.is_empty():
				reason += ", boss alive"
			return reason
		State.CHARGED:
			if not bosses_defeated:
				return "boss alive (%d left)" % bosses.size() if _boss_reported else "waiting for the boss (%.1f s of grace left)" % _grace_left
		State.CLEARED:
			return "stage already cleared"
	return ""


func _use(_hero: Actor) -> void:
	match state:
		State.IDLE:
			_start_event()
		State.CHARGED:
			_leave()


func _start_event() -> void:
	_convert_gold()
	charge = 0.0
	_next_milestone = 0
	bosses.clear()
	bosses_defeated = false
	_boss_reported = false
	_grace_left = tuning.boss_grace_seconds
	_hero_inside = _hero_in_zone()
	radius_mesh.visible = true
	_set_state(State.CHARGING, "used by the hero")
	Log.info("teleporter", "event started: %.0f s to charge within %.0f m, hero %s the zone, boss grace %.1f s" % [
		tuning.charge_seconds, tuning.radius, "inside" if _hero_inside else "outside", tuning.boss_grace_seconds])
	Run.teleporter_event_started.emit(self)
	_objective("Charge the teleporter (0%)")


func _convert_gold() -> void:
	var gold := Run.gold
	if gold <= 0:
		Log.info("teleporter", "no unspent gold to turn into experience")
		return
	if Run.spend_gold(gold, "teleporter: unspent gold to experience"):
		var xp := gold * tuning.xp_per_gold
		Log.info("teleporter", "unspent gold %d turned into %.1f experience (%.2f per gold)" % [gold, xp, tuning.xp_per_gold])
		Run.add_xp(xp, "unspent gold at the teleporter")


func _leave() -> void:
	_set_state(State.CLEARED, "the hero used it to leave")
	radius_mesh.visible = false
	_objective("Stage cleared")
	Run.stage_cleared.emit()


func _physics_process(delta: float) -> void:
	if not Net.is_host():
		_tick_look(delta)
		return
	if state == State.CHARGING or state == State.CHARGED:
		_tick_boss_grace(delta)
	if state == State.CHARGING:
		_tick_charge(delta)
	_tick_look(delta)


func _tick_charge(delta: float) -> void:
	var inside := _hero_in_zone()
	if inside != _hero_inside:
		_hero_inside = inside
		if inside:
			Log.info("teleporter", "hero entered the zone: charging resumes at %d%%" % _percent())
			_objective("Charge the teleporter (%d%%)" % _percent())
		else:
			Log.info("teleporter", "hero left the zone: charging paused at %d%%" % _percent())
			_objective("Return to the teleporter (%d%%)" % _percent())
	if not inside:
		return
	charge = minf(charge + delta / maxf(tuning.charge_seconds, 0.01), 1.0)
	if Net.online():
		_charge_send_left -= delta
		if _charge_send_left <= 0.0 or charge >= 1.0:
			_charge_send_left = 0.25
			_sync_charge.rpc(charge)
	while _next_milestone < tuning.milestones.size() and _percent() >= tuning.milestones[_next_milestone]:
		Log.info("teleporter", "charge reached %d%%" % tuning.milestones[_next_milestone])
		_objective("Charge the teleporter (%d%%)" % tuning.milestones[_next_milestone])
		_next_milestone += 1
	if charge >= 1.0:
		_set_state(State.CHARGED, "charge reached 100%")
		Run.teleporter_charged.emit()
		_update_charged_objective()


func _tick_boss_grace(delta: float) -> void:
	if _boss_reported or bosses_defeated:
		return
	_grace_left -= delta
	if _grace_left <= 0.0:
		bosses_defeated = true
		Log.info("teleporter", "no boss reported within %.1f s of the event start: bosses count as defeated" % tuning.boss_grace_seconds)
		if state == State.CHARGED:
			_update_charged_objective()


func _update_charged_objective() -> void:
	if bosses_defeated:
		Log.info("teleporter", "ready to leave: charged and the bosses are dead, prompt \"Leave\"")
		prompt = "Leave"
		_objective("Enter the teleporter")
	else:
		Log.info("teleporter", "charged, waiting for the bosses to die (%d alive)" % bosses.size())
		prompt = PROMPTS[State.CHARGED]
		_objective("Defeat the boss")


func _on_boss_spawned(boss: Actor) -> void:
	if state != State.CHARGING and state != State.CHARGED:
		Log.info("teleporter", "boss %s ignored: no event running (%s)" % [boss.display_name if boss else "null", State.keys()[state]])
		return
	if bosses_defeated:
		push_warning("[teleporter] boss %s reported after the bosses already counted as defeated" % boss.display_name)
		bosses_defeated = false
	_boss_reported = true
	bosses.append(boss)
	Log.info("teleporter", "boss %s joined the event (%d bosses)" % [boss.display_name, bosses.size()])
	if state == State.CHARGED:
		_update_charged_objective()


func _on_bosses_defeated() -> void:
	if state != State.CHARGING and state != State.CHARGED:
		Log.info("teleporter", "bosses defeated ignored: no event running (%s)" % State.keys()[state])
		return
	bosses_defeated = true
	_boss_reported = true
	Log.info("teleporter", "bosses defeated (%d reported this event)" % bosses.size())
	bosses.clear()
	if state == State.CHARGED:
		_update_charged_objective()


func _hero_in_zone() -> bool:
	for hero in Run.living_heroes():
		if charge_zone.overlaps_body(hero):
			return true
	return false


func _percent() -> int:
	return int(floor(charge * 100.0 + 0.001))


func _set_state(new_state: State, reason: String) -> void:
	state = new_state
	prompt = PROMPTS[new_state]
	Log.info("teleporter", "%s: %s (%s), prompt \"%s\"" % [name, State.keys()[new_state], reason, prompt])
	state_changed.emit(new_state)
	if Net.online() and multiplayer.is_server() and is_node_ready():
		_sync_state.rpc(new_state, reason, prompt)


## On the other machines: the host changed state.
@rpc("authority", "reliable")
func _sync_state(new_state: State, reason: String, new_prompt: String) -> void:
	var old := state
	state = new_state
	prompt = new_prompt
	Log.info("teleporter", "%s: %s on the host (%s), prompt \"%s\"" % [name, State.keys()[new_state], reason, prompt])
	radius_mesh.visible = state == State.CHARGING or state == State.CHARGED
	state_changed.emit(new_state)
	if new_state == State.CHARGING and old == State.IDLE:
		charge = 0.0
		_convert_gold()
		Run.teleporter_event_started.emit(self)
	elif new_state == State.CHARGED:
		charge = 1.0
		Run.teleporter_charged.emit()
	elif new_state == State.CLEARED:
		Run.stage_cleared.emit()


@rpc("authority", "unreliable_ordered")
func _sync_charge(value: float) -> void:
	charge = value


## Sets the objective here and, on the host, for everyone.
func _objective(text: String) -> void:
	Run.set_objective(text)
	if Net.online() and multiplayer.is_server():
		_sync_objective.rpc(text, prompt)


@rpc("authority", "reliable")
func _sync_objective(text: String, new_prompt: String) -> void:
	prompt = new_prompt
	Run.set_objective(text)


func _tick_look(delta: float) -> void:
	var color := idle_color
	var energy := 2.0
	match state:
		State.CHARGING:
			_pulse_time += delta
			color = charging_color
			energy = 2.0 + 1.5 * (0.5 + 0.5 * sin(_pulse_time * TAU * pulse_rate)) + charge * 2.0
		State.CHARGED:
			color = charged_color
			energy = 5.0
		State.CLEARED:
			energy = 0.5
	var material := core.material_override as StandardMaterial3D
	if material != null:
		material.emission = color
		material.emission_energy_multiplier = energy
	core_light.light_color = color
	core_light.light_energy = energy * 0.6
