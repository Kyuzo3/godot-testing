class_name RunRules
extends Resource
## Rules of a whole run: difficulty over time, team experience, gold.
## Numbers follow design/REFERENCE.md.

@export_group("Difficulty")
## Difficulty setting value (the middle setting of the game we follow is 2).
@export_range(0.5, 5.0, 0.5) var difficulty_value: float = 2.0
## Difficulty gained per minute per point of difficulty_value.
@export_range(0.0, 0.2, 0.0001) var time_factor_per_minute: float = 0.0506
## Difficulty is multiplied by this for every stage completed.
@export_range(1.0, 2.0, 0.01) var stage_factor: float = 1.15
## Difficulty that adds one monster level.
@export_range(0.05, 1.0, 0.01) var coefficient_per_monster_level: float = 0.33
## Names shown on the HUD as difficulty rises, one per tier.
@export var tier_names: PackedStringArray = ["Easy", "Medium", "Hard", "Very Hard", "Insane", "Impossible", "Watching", "Hunting", "Doom"]
## Difficulty coefficient per HUD tier (about 5 minutes each on the middle setting, sooner after each stage).
@export_range(0.1, 5.0, 0.05) var coefficient_per_tier: float = 0.5

@export_group("Experience")
## Experience needed to reach level 2.
@export_range(1, 1000) var xp_first_level: float = 20.0
## Each level needs this many times the experience of the one before.
@export_range(1.0, 3.0, 0.01) var xp_growth: float = 1.55

@export_group("Gold")
@export_range(0, 10000) var starting_gold: int = 15
## Interactable prices scale with difficulty ^ this.
@export_range(0.5, 2.0, 0.05) var cost_scaling_exponent: float = 1.25
