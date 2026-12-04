@tool
class_name ValuableSpot
extends Marker3D
## A place in a level where the valuable spawner may put a valuable of `size` (or smaller).
## Placed by hand in level scenes; group "valuable_spot".

@export var size: Valuable.Size = Valuable.Size.SMALL


func _ready() -> void:
	add_to_group(&"valuable_spot")
