class_name EngiSentryDef
extends AbilityDef
## Bolt Sentry numbers: a turret that copies the builder's items and shoots the nearest enemy.
## damage_coefficient and proc_coefficient are per shot, from the sentry's own damage stat
## (its health and damage are in sentry_stats.tres).

## The sentry scene; its root runs sentry.gd.
@export var sentry_scene: PackedScene
## Farthest flat distance from the user the sentry can be placed, in meters.
@export_range(0.0, 60.0, 0.5) var place_range: float = 12.0
## Sentries out at once; placing one more removes the oldest.
@export_range(1, 10) var max_active: int = 2

@export_group("Gun")
## Farthest enemy it aims at, in meters.
@export_range(5.0, 200.0, 1.0) var target_range: float = 60.0
## Seconds between shots at attack speed 1.
@export_range(0.05, 5.0, 0.01) var shot_interval: float = 0.35
## Farthest a shot reaches, in meters.
@export_range(5.0, 500.0, 1.0) var shot_range: float = 200.0
## Seconds the shot's tracer stays visible.
@export_range(0.0, 1.0, 0.01) var tracer_time: float = 0.06
## The tracer other machines show for each bolt (Net.show_copy); its root runs bolt_tracer.gd.
@export var tracer_copy_scene: PackedScene
