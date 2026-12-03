class_name DirectorTuning
extends Resource
## Everything the Director spends and where it spawns. Numbers follow REFERENCE.md §4 and §6.

@export_group("Cards")
## Monsters the stage-start and continuous directors may buy.
@export var cards: Array[SpawnCard] = []
## Bosses the teleporter event may buy.
@export var boss_cards: Array[SpawnCard] = []

@export_group("Continuous directors")
## Fast director: short gaps between waves.
@export var fast_director: CombatDirectorDef
## Slow director: long gaps between waves.
@export var slow_director: CombatDirectorDef
## Runs only during the teleporter event, on top of the other two.
@export var teleporter_director: CombatDirectorDef
## Credits per second = multiplier x (1 + this x difficulty) x (players + 1) / 2.
@export_range(0.0, 2.0, 0.01) var credit_difficulty_factor: float = 0.4
## A card is "too cheap" when credits exceed its cost times this, unless it is the priciest affordable card.
@export_range(1.0, 20.0, 0.5) var too_cheap_multiple: float = 6.0
## Most living monsters at once. The boss ignores it.
@export_range(1, 200) var monster_cap: int = 40

@export_group("Placement")
## Nearest a continuous spawn may be to the hero, in meters.
@export_range(0.0, 200.0, 1.0) var spawn_distance_min: float = 20.0
## Farthest a continuous spawn may be from the hero, in meters.
@export_range(0.0, 300.0, 1.0) var spawn_distance_max: float = 50.0
## Lowest height above the navigation mesh a flying monster spawns at, in meters.
@export_range(0.0, 50.0, 0.5) var flying_height_min: float = 5.0
## Highest height above the navigation mesh a flying monster spawns at, in meters.
@export_range(0.0, 50.0, 0.5) var flying_height_max: float = 10.0
## Random points tried before a spawn is skipped.
@export_range(1, 100) var spawn_attempts: int = 16

@export_group("Stage start")
## Credits spent on monsters when the stage starts, times difficulty.
@export_range(0.0, 2000.0, 5.0) var scene_monster_credits: float = 100.0
## Reward multiplier of stage-start monsters (a third of the continuous directors').
@export_range(0.0, 1.0, 0.0001) var scene_reward_multiplier: float = 0.0667
## Stage-start monsters spawn at least this far from the hero, in meters.
@export_range(0.0, 200.0, 1.0) var scene_min_distance: float = 25.0

@export_group("Boss")
## Boss credits = this x sqrt(difficulty).
@export_range(0.0, 10000.0, 10.0) var boss_credits: float = 600.0
## Most bosses one event spawns.
@export_range(1, 20) var boss_max_spawns: int = 6
## Seconds between the event starting and the boss appearing.
@export_range(0.0, 20.0, 0.1) var boss_spawn_delay: float = 2.5
## Reward multiplier of bosses. The reference value (0.02) is flagged as low: check it in play.
@export_range(0.0, 1.0, 0.001) var boss_reward_multiplier: float = 0.02
## Nearest a boss spawns to the teleporter, in meters.
@export_range(0.0, 100.0, 1.0) var boss_distance_min: float = 10.0
## Farthest a boss spawns from the teleporter, in meters.
@export_range(0.0, 200.0, 1.0) var boss_distance_max: float = 20.0

@export_group("Rewards")
## Gold = this x experience. Experience = difficulty x card cost x reward multiplier.
@export_range(0.0, 10.0, 0.1) var gold_per_xp: float = 2.0
