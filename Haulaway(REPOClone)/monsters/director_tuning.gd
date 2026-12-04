class_name MonsterDirectorTuning
extends Resource
## The numbers of the monster director: which monsters a level gets, when they spawn and respawn
## (REFERENCE §4.1, §4.4, §6.1, §6.2). Times in seconds, distances in metres.

@export_group("Roster")
## Kinds for the danger-1 slot; one is picked at random each level (a pack kind spawns its whole pack).
@export var tier_one_pool: Array[PackedScene] = []
## How many danger-1 slots a level has (Level 1: one).
@export_range(0, 6) var tier_one_slots: int = 1
## Kinds for the danger-3 slot; one is picked at random each level.
@export var tier_three_pool: Array[PackedScene] = []
## How many danger-3 slots a level has (Level 1: one).
@export_range(0, 6) var tier_three_slots: int = 1

@export_group("Spawn")
## Seconds after the level starts before the monsters are placed.
@export_range(0.0, 600.0, 0.5) var spawn_delay: float = 2.0
## Monsters idle where they spawn for this long, random between x and y.
## Reference: 240-360 s. The demo uses 60-90 s so a short test meets a monster.
@export var idle_seconds: Vector2 = Vector2(60.0, 90.0)
## Chance that a monster's idle time is cut short.
@export_range(0.0, 1.0, 0.01) var quick_wake_chance: float = 0.2
## A cut idle time is multiplied by this, random between x and y.
@export var quick_wake_factor: Vector2 = Vector2(0.1, 0.25)
## The player this close wakes an idle monster.
@export_range(0.0, 100.0, 0.5) var wake_distance: float = 20.0
## Pack members are placed this far apart around their spot.
@export_range(0.0, 10.0, 0.1) var group_spread: float = 1.2
## Monsters sharing a spot (fewer spots than slots) are placed this far apart.
@export_range(0.0, 20.0, 0.5) var shared_spot_spread: float = 3.0

@export_group("Despawn")
## A monster cannot despawn until it has been alive this long, random between x and y.
@export var despawn_after: Vector2 = Vector2(180.0, 240.0)
## Then it despawns after this long, random between x and y; the timer stops while the player is near.
@export var despawn_timer: Vector2 = Vector2(20.0, 40.0)
## The despawn timer freezes while the player is this close.
@export_range(0.0, 100.0, 0.5) var despawn_freeze_distance: float = 20.0

@export_group("Respawn")
## A despawned monster comes back after this long, random between x and y.
@export var respawn_seconds: Vector2 = Vector2(240.0, 300.0)
## A killed monster takes this many times longer to come back.
@export_range(1.0, 10.0, 0.1) var killed_respawn_factor: float = 3.0
## Respawns land at spots this far from the player, between x and y (else the farthest spot).
@export var respawn_distance: Vector2 = Vector2(18.0, 35.0)
## A valuable breaking cuts every respawn timer by this many seconds.
@export_range(0.0, 60.0, 0.5) var break_respawn_cut: float = 5.0
## During the final extraction respawn timers drop to this.
@export_range(0.0, 60.0, 0.5) var final_respawn_seconds: float = 1.0
## The most orbs one kind drops in a level.
@export_range(0, 20) var max_orbs_per_kind: int = 3
