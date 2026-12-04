class_name Prop
extends Grabbable
## A movable thing with no value (chair, box, door): the beam can hold it, and knocks make noise
## monsters hear. It never registers with Haul.

## Whether a hard knock hurts what it hits (Health), like any thrown thing.
@export var hurts_on_impact: bool = true

@export_group("Knock noise")
## Speed change (m/s) below which a knock is silent.
@export_range(0.5, 20.0, 0.1) var noise_min_speed: float = 2.5
## Speed change at which a knock is as loud as it gets.
@export_range(1.0, 40.0, 0.5) var noise_max_speed: float = 9.0
## Radius in metres monsters hear the quietest and the loudest knock.
@export var noise_radius: Vector2 = Vector2(5.0, 16.0)
## Seconds after a knock in which further knocks are silent (one fall, one sound).
@export_range(0.0, 2.0, 0.05) var noise_cooldown: float = 0.3

var _last_noise: float = -100.0


func _ready() -> void:
	super._ready()
	add_to_group(&"props")


func _on_impact(change: float, other: Node) -> void:
	if hurts_on_impact:
		super._on_impact(change, other)
	knock_noise(change, (other.name as String) if other != null else "something")


## Makes the noise of a knock of `change` m/s against `what`, unless it is too soft or too soon.
func knock_noise(change: float, what: String) -> void:
	if change < noise_min_speed:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_noise < noise_cooldown or age() < 1.0:
		return
	_last_noise = now
	var t := clampf(inverse_lerp(noise_min_speed, noise_max_speed, change), 0.0, 1.0)
	Hearing.make(global_position, lerpf(noise_radius.x, noise_radius.y, t), self, "%s knocked %s at %.1f m/s" % [display_name, what, change])
