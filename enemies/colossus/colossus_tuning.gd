class_name ColossusTuning
extends MonsterTuning
## Tor Colossus (the stage-1 boss): fist, beam and shard turret (REFERENCE.md §6, the stone-titan role).

@export_group("Fist")
## Fist: a ring on the ground follows the hero during the wind-up, stays put during the active time,
## then a stone fist bursts up inside it (blast_radius). Scene: colossus_fist.tscn.
@export var fist: MonsterAttack

@export_group("Beam")
## Beam: a thin aiming line during the wind-up (the charge), then a beam that ticks `shots` times
## over the active time. Stopped by the world.
@export var beam: MonsterAttack
## Degrees per second the aiming line turns toward the hero while charging.
@export_range(0.0, 360.0, 1.0) var beam_charge_turn_speed: float = 60.0
## Degrees per second the beam turns toward the hero while firing. Lower is easier to outrun.
@export_range(0.0, 360.0, 1.0) var beam_fire_turn_speed: float = 20.0
## Width of the beam while firing, in meters. The aiming line is a tenth of this.
@export_range(0.05, 5.0, 0.05) var beam_width: float = 1.2

@export_group("Shard turret")
## Shard: raises a floating shard that fires `shots` homing bolts, one per shot_interval. The bolt is the
## attack's scene; the shard is shard_scene.
@export var shard: MonsterAttack
## The floating shard.
@export var shard_scene: PackedScene
## Seconds the shard lasts before it crumbles.
@export_range(1.0, 120.0, 0.5) var shard_lifetime: float = 25.0
## Where the shard appears, from the colossus, in its own space (x right, y up, z back).
@export var shard_offset: Vector3 = Vector3(4.0, 9.0, 1.0)
## Degrees per second a shard bolt turns toward the hero.
@export_range(0.0, 720.0, 5.0) var shard_bolt_turn_rate: float = 90.0
