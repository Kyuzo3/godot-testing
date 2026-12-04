class_name MonsterTuning
extends Resource
## The numbers of one monster kind: health, speeds, senses, attack and the orb it drops.
## Each monster scene points at its own .tres (monsters/<name>.tres). Speeds in m/s, times in seconds.
## Sources: design/REFERENCE.md §6 (counts, HP, damage, detection) and §9 (noise).

@export_group("Identity")
## Name used in the log and for spawned instances ("Grinner", "Grinner2").
@export var display_name: String = "Monster"
## Danger tier: 1 small, 3 big. Decides the director slot and the orb size.
@export_range(1, 3) var tier: int = 1
## How many spawn together in one director slot (a pack).
@export_range(1, 12) var group_size: int = 1

@export_group("Health")
## Health when spawned.
@export_range(1.0, 2000.0, 1.0) var max_health: float = 100.0
## One hit of at least this much damage stuns it. Small monsters: any hit; big ones: heavy hits only.
@export_range(0.0, 500.0, 0.5) var stun_min_damage: float = 1.0
## How long a stun lasts.
@export_range(0.0, 10.0, 0.1) var stun_seconds: float = 2.0
## Hits within this many seconds of the last one are ignored, so one thrown item that bounces
## or gets wedged against it counts once.
@export_range(0.0, 2.0, 0.05) var hit_cooldown: float = 0.3

@export_group("Movement")
## Speed while wandering with nothing to do.
@export_range(0.0, 10.0, 0.1) var wander_speed: float = 2.0
## Speed while walking to a noise or searching.
@export_range(0.0, 10.0, 0.1) var investigate_speed: float = 2.5
## Speed while chasing the player. The player walks 3.0 and sprints 5.5.
@export_range(0.0, 12.0, 0.1) var chase_speed: float = 4.0
## How fast it turns, in degrees per second.
@export_range(30.0, 1440.0, 10.0) var turn_speed: float = 360.0
## Floats instead of walking: no gravity, keeps its height.
@export var floats: bool = false
## Gravity when it walks, in m/s².
@export_range(0.0, 40.0, 0.5) var gravity: float = 12.0
## How far from where it stands it picks wander points.
@export_range(1.0, 50.0, 0.5) var wander_radius: float = 10.0
## Pause at each wander point, random between x and y.
@export var wander_pause: Vector2 = Vector2(1.0, 4.0)
## A target counts as reached within this ground distance.
@export_range(0.2, 3.0, 0.05) var arrive_distance: float = 0.8
## Gives up on a walk target it has not reached after this long (stuck, unreachable).
@export_range(2.0, 60.0, 0.5) var give_up_seconds: float = 12.0

@export_group("Sight")
## Blind monsters never see the player; they hunt by sound only.
@export var blind: bool = false
## How far it sees a standing player.
@export_range(0.0, 50.0, 0.5) var sight_range: float = 15.0
## Full width of the view cone, in degrees.
@export_range(10.0, 360.0, 5.0) var sight_cone_degrees: float = 90.0
## Sight range and cone are multiplied by this when the player crouches.
@export_range(0.1, 1.0, 0.05) var crouch_sight_factor: float = 0.7
## Seconds the player must stay in view (standing) before it is spotted.
@export_range(0.0, 10.0, 0.05) var detect_seconds: float = 1.0
## Seconds the player must stay in view while crouched.
@export_range(0.0, 10.0, 0.05) var detect_seconds_crouched: float = 2.25
## Detection drains at this many seconds per second while the player is out of view.
@export_range(0.0, 10.0, 0.1) var detect_decay: float = 1.0
## Notices a standing player this close whatever way it faces.
@export_range(0.0, 10.0, 0.1) var proximity_radius: float = 2.0
## Notices a crouched player this close.
@export_range(0.0, 10.0, 0.1) var proximity_radius_crouched: float = 1.5
## Seconds between sight checks.
@export_range(0.02, 1.0, 0.01) var sense_interval: float = 0.1

@export_group("Hunting")
## After this long without seeing the player in a chase, it gives up the chase and searches.
@export_range(0.0, 30.0, 0.1) var lose_track_seconds: float = 3.0
## How long it searches around where it last saw the player before wandering again.
@export_range(0.0, 60.0, 0.5) var search_seconds: float = 6.0
## Search points are picked this far around where it last saw the player.
@export_range(0.5, 20.0, 0.5) var search_radius: float = 4.0

@export_group("Hearing")
## Noise radii are multiplied by this (5 for a monster with sharp ears).
@export_range(0.0, 10.0, 0.1) var hearing_factor: float = 1.0
## After reaching a noise it listens there, random between x and y seconds.
@export var investigate_wait: Vector2 = Vector2(2.0, 5.0)
## A new noise this far from the current one retargets the walk (and is logged).
@export_range(0.5, 20.0, 0.5) var retarget_distance: float = 2.0

@export_group("Attack")
## Word used in the log and as the hurt reason ("bite", "pickaxe").
@export var attack_name: String = "hit"
## Starts an attack when the player is this close (ground distance, centre to centre).
@export_range(0.5, 20.0, 0.05) var attack_range: float = 1.4
## Damage per attack.
@export_range(0.0, 200.0, 1.0) var attack_damage: float = 10.0
## Wind-up before the attack lands; the player can step out of range.
@export_range(0.0, 5.0, 0.05) var attack_windup: float = 0.4
## Recovery after an attack before it can act again.
@export_range(0.0, 10.0, 0.05) var attack_cooldown: float = 1.0
## The attack lands if the player is still within attack_range plus this.
@export_range(0.0, 3.0, 0.05) var attack_reach_slack: float = 0.5

@export_group("Death")
## The orb dropped on death. Empty drops nothing.
@export var orb_scene: PackedScene
## Orb value, random between x and y. 0 drops nothing.
@export var orb_value: Vector2i = Vector2i(2000, 3000)
## Seconds the body stays after death before it is removed.
@export_range(0.0, 10.0, 0.1) var corpse_seconds: float = 0.5
