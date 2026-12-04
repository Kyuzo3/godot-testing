class_name MonsterOrb
extends Valuable
## The valuable a monster drops when it dies (REFERENCE §6.2). The monster sets base_value from its
## tuning before adding it. Knocks cost nothing for the first seconds, then it is as fragile as loot.

## Seconds after dropping in which knocks cost nothing.
@export_range(0.0, 30.0, 0.5) var invulnerable_seconds: float = 5.0


func _ready() -> void:
	super._ready()
	invulnerable_until = Grabbable.now() + invulnerable_seconds
	Log.info("monster", "%s dropped worth %d, unbreakable for %.0f s" % [display_name, value(), invulnerable_seconds])
