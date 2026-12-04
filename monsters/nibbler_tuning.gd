class_name NibblerTuning
extends MonsterTuning
## Extra numbers of the Nibbler (after the reference's Gnome, REFERENCE §6.5): a pack that chips loot.

@export_group("Pack")
## Pack mates within this distance join the chase when one of them spots the player.
@export_range(0.0, 50.0, 0.5) var pack_alert_radius: float = 12.0

@export_group("Loot")
## While roaming it goes for unheld valuables this close (it prefers loot to players).
@export_range(0.0, 30.0, 0.5) var loot_sense_range: float = 6.0
## Seconds between looks for loot.
@export_range(0.1, 5.0, 0.1) var loot_look_interval: float = 0.5
## It swings at an item from this close (ground distance, centre to centre).
@export_range(0.3, 3.0, 0.05) var swing_reach: float = 0.9
## Speed a pick swing knocks into the item (m/s): 2.5+ is a light knock, 5+ medium, 9+ heavy.
@export_range(0.0, 20.0, 0.5) var swing_speed: float = 5.5
## Seconds between swings at an item.
@export_range(0.2, 10.0, 0.1) var swing_interval: float = 1.5
