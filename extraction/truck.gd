class_name Truck
extends Node3D
## Where the level starts and ends. The player spawns at PlayerSpawn inside it.
## When every extraction point is done, standing in the Cabin zone and pressing the Lever leaves.

## Final extraction (REFERENCE §4.4): the truck calls out this many times over truck_ping_seconds.
@export_range(0, 20) var truck_pings: int = 4
@export_range(1.0, 60.0, 0.5) var truck_ping_seconds: float = 10.0
## Radius monsters hear each call.
@export_range(0.0, 200.0, 1.0) var truck_ping_radius: float = 60.0
## Health the truck gives back once, the first time the player is inside after the final extraction.
@export_range(0.0, 100.0, 1.0) var final_heal: float = 50.0

@onready var cabin: Area3D = $Cabin

var _healed: bool = false


func _ready() -> void:
	add_to_group(&"truck")
	cabin.collision_layer = Layers.TRIGGER
	cabin.collision_mask = Layers.PLAYER
	cabin.body_entered.connect(_on_cabin_entered)
	Haul.all_extracted.connect(_on_all_extracted)


func player_spawn() -> Marker3D:
	return $PlayerSpawn as Marker3D


func interact(by: Node) -> void:
	var refusal := Haul.leave_refusal()
	if refusal.is_empty() and not cabin.overlaps_body(by):
		refusal = "the player is not inside the truck"
	if not refusal.is_empty():
		Log.info("truck", "can't leave yet: %s" % refusal)
		return
	Log.info("truck", "leaving with %d hauled" % Haul.extracted)
	Haul.win()


func interact_prompt() -> String:
	var refusal := Haul.leave_refusal()
	return "Leave" if refusal.is_empty() else "Can't leave: %s" % refusal


func _on_all_extracted() -> void:
	Log.info("truck", "final extraction: calling out %d times" % truck_pings)
	for i in truck_pings:
		if not is_inside_tree() or Haul.state != Haul.State.ALL_EXTRACTED:
			return
		Hearing.make(global_position, truck_ping_radius, self, "truck call %d/%d" % [i + 1, truck_pings])
		await get_tree().create_timer(truck_ping_seconds / maxf(truck_pings, 1)).timeout


func _on_cabin_entered(body: Node3D) -> void:
	if _healed or Haul.state != Haul.State.ALL_EXTRACTED or not body is Player:
		return
	_healed = true
	Log.info("truck", "heals the returning player by %.0f" % final_heal)
	(body as Player).health.heal(final_heal)
