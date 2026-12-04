class_name ImpactRules
extends Resource
## How hard knocks hurt valuables, make noise and hurt what they hit.
## An impact is measured as the sudden change of the body's speed (m/s) while it touches something.

@export_group("Value loss")
## Speed change that counts as a light knock.
@export_range(0.5, 20.0, 0.1) var light_speed: float = 2.5
## Speed change that counts as a medium knock.
@export_range(0.5, 30.0, 0.1) var medium_speed: float = 5.0
## Speed change that counts as a heavy knock.
@export_range(0.5, 40.0, 0.1) var heavy_speed: float = 9.0
## Share of the valuable's starting value lost to a light knock.
@export_range(0.0, 1.0, 0.01) var light_loss: float = 0.05
## Share lost to a medium knock.
@export_range(0.0, 1.0, 0.01) var medium_loss: float = 0.15
## Share lost to a heavy knock.
@export_range(0.0, 1.0, 0.01) var heavy_loss: float = 0.35
## Seconds after a knock in which further knocks are ignored (one fall, one loss).
@export_range(0.0, 2.0, 0.05) var knock_cooldown: float = 0.25
## Seconds after spawning in which knocks are ignored, while the item settles.
@export_range(0.0, 5.0, 0.1) var settle_seconds: float = 1.5

@export_group("Noise")
## Radius in metres monsters hear a light, medium and heavy knock.
@export var noise_radius: Vector3 = Vector3(6.0, 12.0, 20.0)
## Radius monsters hear a valuable break.
@export_range(0.0, 60.0, 0.5) var break_noise_radius: float = 25.0

@export_group("Hurting what it hits")
## Below this speed change a thrown item does not hurt what it hits.
@export_range(0.0, 30.0, 0.1) var hurt_min_speed: float = 4.0
## Damage per kilogram per m/s of speed change above hurt_min_speed.
@export_range(0.0, 10.0, 0.01) var hurt_per_kg_speed: float = 0.6
