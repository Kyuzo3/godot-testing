class_name StrafeDef
extends AbilityDef
## The hero's main attack: fast seeking arrows at the tracked target, or straight ahead with none.

## Arrow scene; its root is a Projectile.
@export var arrow_scene: PackedScene
## Arrows fired per use.
@export_range(1, 10) var arrows: int = 1
## Seconds between arrows of one use.
@export_range(0.0, 1.0, 0.01) var arrow_interval: float = 0.0
