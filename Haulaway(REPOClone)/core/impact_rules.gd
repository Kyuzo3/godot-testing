class_name ImpactRules
extends Resource
## How knocks hurt valuables, make noise and hurt what they hit (REFERENCE §3.5, §6.4, §9.2).
## An impact is measured as the sudden change of the body's speed (m/s) while it touches something,
## and falls in a tier: none, light, medium or heavy.
## core/impact_rules.tres is the "Default" durability; core/durability/ holds Weak++, Weak and Strong.

@export_group("Tiers")
## Speed change that counts as a light knock.
@export_range(0.5, 20.0, 0.1) var light_speed: float = 2.5
## Speed change that counts as a medium knock.
@export_range(0.5, 30.0, 0.1) var medium_speed: float = 5.0
## Speed change that counts as a heavy knock.
@export_range(0.5, 40.0, 0.1) var heavy_speed: float = 9.0

@export_group("Value loss")
## Share of the valuable's starting value lost to a light, medium and heavy knock.
@export var loss: Vector3 = Vector3(0.02, 0.07, 0.20)
## Seconds after a knock in which further knocks are ignored (one fall, one loss).
@export_range(0.0, 2.0, 0.05) var knock_cooldown: float = 0.15
## Seconds after spawning in which knocks are ignored, while the item settles.
@export_range(0.0, 5.0, 0.1) var settle_seconds: float = 1.5
## Seconds after the first grab in which knocks cost nothing.
@export_range(0.0, 3.0, 0.05) var first_grab_grace: float = 0.5

@export_group("Noise")
## Radius in metres monsters hear a light, medium and heavy knock.
@export var noise_radius: Vector3 = Vector3(3.0, 8.0, 15.0)
## Radius monsters hear a valuable break.
@export_range(0.0, 60.0, 0.5) var break_noise_radius: float = 20.0

@export_group("Hurting what it hits")
## Damage to what it hits per unit of mass, for a light, medium and heavy knock.
@export var hurt_per_mass: Vector3 = Vector3(6.7, 13.5, 20.0)


## 0 none, 1 light, 2 medium, 3 heavy.
func tier(speed_change: float) -> int:
	if speed_change >= heavy_speed:
		return 3
	if speed_change >= medium_speed:
		return 2
	if speed_change >= light_speed:
		return 1
	return 0


static func tier_name(t: int) -> String:
	return ["none", "light", "medium", "heavy"][t]
