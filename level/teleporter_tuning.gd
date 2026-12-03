class_name TeleporterTuning
extends Resource
## How the teleporter event plays. Numbers follow design/REFERENCE.md §6 and §7a.

@export_group("Charge")
## Seconds of charging with the hero inside the radius to reach 100%.
@export_range(1.0, 600.0, 0.5, "suffix:s") var charge_seconds: float = 90.0
## Radius of the charge zone around the teleporter, in meters. Outside it the charge pauses.
@export_range(5.0, 150.0, 0.5, "suffix:m") var radius: float = 60.0
## Charge percentages at which the objective text updates.
@export var milestones: PackedInt32Array = [25, 50, 75]

@export_group("Bosses")
## Seconds after the event starts to wait for a boss. If none is reported by then,
## the bosses count as defeated (the director may have spawned none).
@export_range(0.0, 60.0, 0.5, "suffix:s") var boss_grace_seconds: float = 5.0

@export_group("Gold")
## Experience given per unspent gold when the event starts (0.5 = 2 gold per experience point).
@export_range(0.0, 5.0, 0.05) var xp_per_gold: float = 0.5
