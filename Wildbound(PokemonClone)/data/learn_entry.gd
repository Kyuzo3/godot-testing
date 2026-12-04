class_name LearnEntry
extends Resource
## A move a species learns at a level. Level 1 entries are known from the start.

@export_range(1, 100) var level: int = 1
@export var move: MoveData
