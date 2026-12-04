class_name WorldMap
extends GameMap
## Every map in world/maps/ uses this. It is a GameMap that also makes sure the world's systems are
## running (encounters, trainers' sight, story zones, the start menu, the partner): see WorldRuntime.


func _ready() -> void:
	super()
	WorldRuntime.ensure(get_tree())
