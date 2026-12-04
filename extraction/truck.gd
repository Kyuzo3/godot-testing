class_name Truck
extends Node3D
## Where the level starts and ends. The player spawns at PlayerSpawn inside it.
## When every extraction point is done, standing in the Cabin zone and pressing the Lever leaves.

@onready var cabin: Area3D = $Cabin


func _ready() -> void:
	add_to_group(&"truck")
	cabin.collision_layer = Layers.TRIGGER
	cabin.collision_mask = Layers.PLAYER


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
